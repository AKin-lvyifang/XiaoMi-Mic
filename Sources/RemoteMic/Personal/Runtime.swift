import AppKit
import Combine

@MainActor
final class PersonalRuntime: ObservableObject {
    static let bundleIdentifier = "com.akin.PersonalRemote"
    let bridge: BridgeAppModel
    let store: PersonalConfigurationStore
    let localization: LocalizationStore
    @Published private(set) var configuration: PersonalConfiguration
    @Published private(set) var isRunning = false
    @Published private(set) var permissions = HIDPermissionSnapshot.current
    @Published var loadError = ""
    private var resumeAfterWake = false
    private var workspaceObservers: [NSObjectProtocol] = []
    private var observers: [NSObjectProtocol] = []

    init() {
        store = PersonalConfigurationStore()
        let initial: PersonalConfiguration
        do { initial = try store.load() }
        catch { initial = .defaults; loadError = "已保存配置无法读取；显示默认草稿，保存前不会覆盖原文件。" }
        configuration = initial
        // The app bundle owns this domain; a suite with the same ID is rejected by Foundation.
        let settings = AppSettings(defaults: .standard)
        settings.applicationLanguage = .simplifiedChinese
        initial.apply(to: settings)
        localization = LocalizationStore(settings: settings)
        bridge = BridgeAppModel(settings: settings, personalMode: true)
        bridge.personalConfiguration = initial
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification,
            object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.refresh() }
            })
        workspaceObservers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    self.resumeAfterWake = self.isRunning
                    if self.isRunning { self.pause() }
                }
            })
        workspaceObservers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    if self.resumeAfterWake { self.resumeAfterWake = false; self.resume() }
                }
            })
    }

    func makeSession() -> PersonalSettingsSession {
        let session = PersonalSettingsSession(configuration: configuration, persist: store.save,
            updateLogin: { [weak self] enabled in
                guard let self else { return }
                self.bridge.loginItemService.setEnabled(enabled)
                if self.bridge.loginItemService.didFailToUpdate { throw PersonalSettingsError.loginUpdate }
            }, apply: { [weak self] config, start in self?.apply(config, startIfStopped: start) })
        session.message = loadError
        return session
    }

    func apply(_ config: PersonalConfiguration, startIfStopped: Bool) {
        let shouldRun = isRunning || startIfStopped
        if isRunning { bridge.stop() }
        configuration = config
        config.apply(to: bridge.settings)
        bridge.personalConfiguration = config
        isRunning = false
        if shouldRun { resume() }
    }

    func resume() {
        guard !isRunning else { return }
        isRunning = true
        bridge.startIfNeeded()
        refresh()
        AppLogger.shared.write("PERSONAL SERVICE phase=started result=waiting_for_device")
    }
    func pause() {
        bridge.stop()
        isRunning = false
        AppLogger.shared.write("PERSONAL SERVICE phase=cancelled reason=user_pause")
    }
    func refresh() {
        permissions = .current
        bridge.loginItemService.refresh()
        bridge.refreshAudioDevices()
        if isRunning { bridge.refreshHIDAfterPermissionChange() }
    }
}
