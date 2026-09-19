import AppKit
import SwiftUI

enum PersonalPermission {
    case inputMonitoring, accessibility

    var title: String { self == .inputMonitoring ? "输入监控" : "辅助功能" }
    var settingsURL: URL {
        let section = self == .inputMonitoring ? "Privacy_ListenEvent" : "Privacy_Accessibility"
        return URL(string: "x-apple.systempreferences:com.apple.preference.security?" + section)!
    }
    func isGranted(in snapshot: HIDPermissionSnapshot) -> Bool {
        self == .inputMonitoring ? snapshot.inputMonitoringGranted : snapshot.accessibilityGranted
    }
}

/// A temporary panel stays beside System Settings; its drag uses the running app's file URL.
@MainActor
final class PersonalPermissionGuide: NSWindowController, NSWindowDelegate {
    private let permission: PersonalPermission
    private let onClosed: () -> Void

    init(permission: PersonalPermission, runtime: PersonalRuntime, onClosed: @escaping () -> Void) {
        self.permission = permission
        self.onClosed = onClosed
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 360, height: 425),
            styleMask: [.titled, .closable, .utilityWindow, .nonactivatingPanel],
            backing: .buffered, defer: false)
        super.init(window: panel)
        panel.title = "开启" + permission.title
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.delegate = self
        panel.contentView = NSHostingView(rootView: PersonalPermissionCard(
            permission: permission, runtime: runtime, appURL: Bundle.main.bundleURL,
            close: { [weak self] in self?.close() }))
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is unsupported") }

    func present(on screen: NSScreen?) {
        if let frame = screen?.visibleFrame, let window {
            window.setFrameOrigin(NSPoint(x: frame.minX + 24,
                y: max(frame.minY, frame.midY - window.frame.height / 2)))
        }
        window?.makeKeyAndOrderFront(nil)
        NSWorkspace.shared.open(permission.settingsURL)
        window?.orderFrontRegardless()
    }

    func windowWillClose(_ notification: Notification) {
        window?.contentView = nil
        window?.delegate = nil
        onClosed()
    }
}

@MainActor
private struct PersonalPermissionCard: View {
    let permission: PersonalPermission
    @ObservedObject var runtime: PersonalRuntime
    let appURL: URL
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("拖入「\(permission.title)」列表").font(.system(size: 18, weight: .semibold))
                Text("将下面的卡片拖到系统设置的列表中，随后打开应用开关。")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            PersonalApplicationDragCard(appURL: appURL).frame(height: 86)
            Button("在访达中显示此应用") {
                NSWorkspace.shared.activateFileViewerSelecting([appURL])
            }.buttonStyle(.link)
            Label(permission.isGranted(in: runtime.permissions) ? "权限已生效" : "当前应用的权限尚未生效",
                systemImage: permission.isGranted(in: runtime.permissions) ? "checkmark.circle.fill" : "lock")
            if !permission.isGranted(in: runtime.permissions) {
                Text("系统里已经开启？请选中列表中的旧「遥控设置」，点减号移除，再拖入上方卡片并开启。旧版本的授权可能无法用于当前应用，反复切换开关不一定能修复。")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("系统可能要求验证密码或重新打开应用。拖入后，请点「重新检测」确认。")
                .font(.system(size: 12)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("系统设置") { NSWorkspace.shared.open(permission.settingsURL) }
                Spacer()
                Button("重新检测") { runtime.refresh() }
                Button("完成", action: close).keyboardShortcut(.cancelAction)
            }
        }.font(.system(size: 13)).padding(20).frame(width: 360)
    }
}

private struct PersonalApplicationDragCard: NSViewRepresentable {
    let appURL: URL
    func makeNSView(context: Context) -> ApplicationFileDragView { ApplicationFileDragView(appURL: appURL) }
    func updateNSView(_ nsView: ApplicationFileDragView, context: Context) {}
}

/// NSURL supplies Finder-compatible file pasteboard types; a copy drag never moves the app.
final class ApplicationFileDragView: NSView, NSDraggingSource {
    private let appURL: URL
    private let icon: NSImage

    init(appURL: URL) {
        self.appURL = appURL
        icon = NSWorkspace.shared.icon(forFile: appURL.path)
        super.init(frame: .zero)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("遥控设置应用卡片，可拖入系统权限列表")
        toolTip = "拖动到系统设置的应用列表"
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is unsupported") }
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    override func draw(_ dirtyRect: NSRect) {
        let border = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 10, yRadius: 10)
        NSColor.controlBackgroundColor.setFill(); border.fill()
        NSColor.separatorColor.setStroke(); border.stroke()
        icon.draw(in: NSRect(x: 16, y: 17, width: 52, height: 52), from: .zero,
            operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        ("遥控设置" as NSString).draw(at: NSPoint(x: 82, y: 24), withAttributes: [
            .font: NSFont.systemFont(ofSize: 15, weight: .semibold), .foregroundColor: NSColor.labelColor])
        ("拖动这张卡片 →" as NSString).draw(at: NSPoint(x: 82, y: 48), withAttributes: [
            .font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.secondaryLabelColor])
    }
    override func mouseDown(with event: NSEvent) {}
    override func mouseDragged(with event: NSEvent) {
        let item = NSDraggingItem(pasteboardWriter: appURL as NSURL)
        let point = convert(event.locationInWindow, from: nil)
        item.setDraggingFrame(NSRect(x: point.x - 26, y: point.y - 26, width: 52, height: 52), contents: icon)
        beginDraggingSession(with: [item], event: event, source: self)
    }
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }
    func ignoreModifierKeys(for session: NSDraggingSession) -> Bool { true }
}
