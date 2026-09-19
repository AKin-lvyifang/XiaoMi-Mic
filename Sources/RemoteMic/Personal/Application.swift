import AppKit
import SwiftUI

@MainActor
enum PersonalApplication {
    static func run() {
        let app = NSApplication.shared
        let delegate = PersonalAppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class PersonalAppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var runtime: PersonalRuntime!
    private var statusItem: NSStatusItem!
    private(set) var settingsWindow: PersonalWindowController?
    private var permissionGuide: PersonalPermissionGuide?
    private var pauseItem: NSMenuItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        runtime = PersonalRuntime()
        let main = NSMenu()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "退出遥控设置", action: #selector(quit), keyEquivalent: "q").target = self
        let item = NSMenuItem(); item.submenu = appMenu; main.addItem(item)
        let edit = NSMenu(title: "编辑")
        for (title, selector, key) in [("复制", "copy:", "c"), ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a")] {
            edit.addItem(withTitle: title, action: Selector(selector), keyEquivalent: key)
        }
        let editItem = NSMenuItem(title: "编辑", action: nil, keyEquivalent: ""); editItem.submenu = edit; main.addItem(editItem)
        NSApp.mainMenu = main
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "appletvremote.gen4", accessibilityDescription: "遥控设置")
        let menu = NSMenu(); menu.delegate = self
        menu.addItem(withTitle: "打开设置", action: #selector(openSettings), keyEquivalent: "").target = self
        pauseItem = menu.addItem(withTitle: "暂停", action: #selector(toggleRunning), keyEquivalent: "")
        pauseItem.target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "退出", action: #selector(quit), keyEquivalent: "").target = self
        statusItem.menu = menu
        runtime.resume()
        openSettings()
    }

    func menuWillOpen(_ menu: NSMenu) { pauseItem.title = runtime.isRunning ? "暂停" : "恢复" }
    @objc func toggleRunning() { runtime.isRunning ? runtime.pause() : runtime.resume() }
    func showPermissionGuide(_ permission: PersonalPermission) {
        permissionGuide?.close()
        let guide = PersonalPermissionGuide(permission: permission, runtime: runtime) { [weak self] in
            self?.permissionGuide = nil
        }
        permissionGuide = guide
        guide.present(on: settingsWindow?.window?.screen ?? NSScreen.main)
    }
    @objc func openSettings() {
        if settingsWindow == nil {
            settingsWindow = PersonalWindowController(runtime: runtime) { [weak self] in
                self?.settingsWindow = nil
                NSApp.setActivationPolicy(.accessory)
                AppLogger.shared.write("PERSONAL WINDOW phase=closed ui_released=true")
            }
        }
        runtime.refresh()
        NSApp.setActivationPolicy(.regular)
        settingsWindow?.showWindow(nil)
        settingsWindow?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    @objc func quit() { runtime.pause(); NSApp.terminate(nil) }
    func applicationWillTerminate(_ notification: Notification) { runtime.pause() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings(); return true
    }
}

@MainActor
final class PersonalWindowController: NSWindowController, NSWindowDelegate {
    let session: PersonalSettingsSession
    private let onClosed: () -> Void
    init(runtime: PersonalRuntime, onClosed: @escaping () -> Void) {
        session = runtime.makeSession()
        self.onClosed = onClosed
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1168, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        super.init(window: window)
        window.title = "遥控设置"
        window.setContentSize(NSSize(width: 1168, height: 760))
        window.contentMinSize = NSSize(width: 920, height: 706)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = NSHostingView(rootView: PersonalSettingsView(runtime: runtime, session: session,
            close: { [weak self] in self?.window?.close() }).environmentObject(runtime.localization))
        window.center()
        AppLogger.shared.write("PERSONAL WINDOW phase=opened")
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is unsupported") }
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard session.isDirty else { return true }
        session.confirmClose = true
        return false
    }
    func windowWillClose(_ notification: Notification) {
        window?.contentView = nil
        window?.delegate = nil
        DispatchQueue.main.async { [weak self] in self?.onClosed() }
    }
}
