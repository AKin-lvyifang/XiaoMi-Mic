import Combine
import Foundation

/// One durable snapshot; AppSettings is only a projection of the committed value.
final class PersonalConfigurationStore {
    let url: URL
    init(url: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("PersonalRemote/settings.json")) { self.url = url }
    func load() throws -> PersonalConfiguration {
        guard FileManager.default.fileExists(atPath: url.path) else { return .defaults }
        let value = try JSONDecoder().decode(PersonalConfiguration.self, from: Data(contentsOf: url))
        try value.validate()
        return value
    }
    func save(_ value: PersonalConfiguration) throws {
        try value.validate()
        let data = try JSONEncoder().encode(value)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}

@MainActor
final class PersonalSettingsSession: ObservableObject {
    @Published var draft: PersonalConfiguration {
        didSet { if draft != oldValue { message = "" } }
    }
    @Published private(set) var saved: PersonalConfiguration
    @Published var message = ""
    @Published var confirmClose = false
    private let persist: (PersonalConfiguration) throws -> Void
    private let apply: (PersonalConfiguration, Bool) -> Void
    private let updateLogin: (Bool) throws -> Void
    private var operation = 0

    var isDirty: Bool { draft != saved }
    init(configuration: PersonalConfiguration,
         persist: @escaping (PersonalConfiguration) throws -> Void,
         updateLogin: @escaping (Bool) throws -> Void = { _ in },
         apply: @escaping (PersonalConfiguration, Bool) -> Void) {
        saved = configuration
        draft = configuration
        self.persist = persist
        self.updateLogin = updateLogin
        self.apply = apply
    }
    func discard() { draft = saved; message = "已放弃更改" }
    func restoreDefaults() {
        let login = draft.launchAtLogin
        draft = .defaults
        draft.launchAtLogin = login
        message = "默认配置已载入草稿，保存后生效"
    }

    @discardableResult
    func save(startIfStopped: Bool) -> Bool {
        operation += 1
        AppLogger.shared.write("PERSONAL SAVE operation=\(operation) phase=requested")
        do {
            try draft.validate()
            // Persist before touching running services. Roll back login if writing fails.
            let loginChanged = draft.launchAtLogin != saved.launchAtLogin
            if loginChanged { try updateLogin(draft.launchAtLogin) }
            do { try persist(draft) }
            catch {
                if loginChanged { try? updateLogin(saved.launchAtLogin) }
                throw error
            }
            saved = draft
            apply(saved, startIfStopped)
            message = "配置已保存；连接、权限和音频状态请见连接页"
            AppLogger.shared.write("PERSONAL SAVE operation=\(operation) phase=completed result=saved target_response=unknown")
            return true
        } catch {
            message = (error as? PersonalSettingsError)?.errorDescription ?? "配置未保存，草稿已保留。请检查存储位置是否可写。"
            AppLogger.shared.write("PERSONAL SAVE operation=\(operation) phase=failed reason=commit_failed " + AppLogger.errorFields(error))
            return false
        }
    }
}
