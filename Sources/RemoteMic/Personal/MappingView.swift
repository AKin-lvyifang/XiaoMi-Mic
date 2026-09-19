import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct PersonalMappingView: View {
    @ObservedObject var session: PersonalSettingsSession
    @EnvironmentObject private var localization: LocalizationStore
    @State private var selected: RemoteButton? = .up
    @State private var trigger: ButtonTrigger = .singleClick
    @State private var preset: PersonalVerticalPreset?

    private var action: Binding<ConfiguredButtonAction> {
        Binding(get: {
            if let selected { return session.draft.binding(selected, trigger) }
            return .disabled
        }, set: { value in
            if let selected { session.draft.set(value, button: selected, trigger: trigger) }
        })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top, spacing: 24) {
                VStack(spacing: 16) {
                    Text("点击按键进行设置").foregroundStyle(.secondary)
                    remote
                    Text("方向圈为五个独立按键\n电源键保留原始行为").font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }.padding(16).frame(width: 220).background(.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 18) {
                    Text(selected?.displayName(using: localization) ?? "麦克风键").font(.system(size: 21, weight: .semibold))
                    Divider()
                    if selected == .power {
                        Text("电源键不参与映射").font(.system(size: 16, weight: .medium))
                        Text("不拦截、不发送替代按键，保留遥控器电源键的原始行为。实际效果需用遥控器验证。").foregroundStyle(.secondary)
                    } else if selected == nil {
                        PersonalMicrophoneUsePicker(use: $session.draft.voiceUse, mode: $session.draft.voiceMode)
                    } else {
                        Picker("手势", selection: $trigger) {
                            Text("单击").tag(ButtonTrigger.singleClick)
                            Text("双击").tag(ButtonTrigger.doubleClick)
                            Text("长按").tag(ButtonTrigger.longPress)
                        }.pickerStyle(.segmented)
                        PersonalActionEditor(action: action, applications: $session.draft.applications)
                        Text("配置双击或长按后，单击需等待手势判断；上下预设会清除它们以启用及时连发。").font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            PersonalSection(title: "上下键预设") {
                HStack {
                    ForEach(PersonalVerticalPreset.allCases, id: \.self) { item in
                        Button(item.rawValue) { preset = item }
                    }
                }
                if let preset {
                    Text("将上、下键改为「\(preset.rawValue)」，并清空这两个键的双击和长按动作。其他键不变。")
                    HStack {
                        Button("应用到草稿") { session.draft.apply(preset); self.preset = nil; selected = .up; trigger = .singleClick }
                        Button("取消") { self.preset = nil }
                    }
                } else {
                    Text("只修改上下键；连续按住时重复方向、滚动或翻页。").foregroundStyle(.secondary)
                }
            }
        }
    }

    private var remote: some View {
        VStack(spacing: 20) {
            HStack { key(.power, "power"); Spacer(); key(nil, "mic") }
            ZStack {
                Circle().fill(.primary.opacity(0.07)).frame(width: 142, height: 142)
                key(.up, "chevron.up").offset(y: -49)
                key(.down, "chevron.down").offset(y: 49)
                key(.left, "chevron.left").offset(x: -49)
                key(.right, "chevron.right").offset(x: 49)
                key(.ok, "circle")
            }.frame(height: 144)
            HStack { key(.back, "arrow.uturn.backward"); Spacer(); key(.volumeUp, "plus") }
            HStack { key(.home, "house"); Spacer(); key(.volumeDown, "minus") }
            HStack { key(.menu, "line.3.horizontal"); Spacer(); key(.tv, "tv") }
        }.padding(18).frame(width: 178)
            .background(.background, in: RoundedRectangle(cornerRadius: 26))
            .overlay(RoundedRectangle(cornerRadius: 26).stroke(.primary.opacity(0.3)))
    }
    private func key(_ button: RemoteButton?, _ symbol: String) -> some View {
        Button { selected = button; trigger = .singleClick } label: {
            Image(systemName: symbol).font(.system(size: 17))
                .frame(width: 40, height: 40)
                .foregroundStyle(selected == button ? Color(nsColor: .windowBackgroundColor) : .primary)
                .background(selected == button ? Color.primary : Color.primary.opacity(0.06), in: Circle())
                .overlay(Circle().stroke(.primary.opacity(0.2)))
        }.buttonStyle(.plain).accessibilityLabel(button?.displayName(using: localization) ?? "麦克风键")
    }
}

@MainActor
struct PersonalActionEditor: View {
    @Binding var action: ConfiguredButtonAction
    @Binding var applications: [CustomApplicationProfile]
    @EnvironmentObject private var localization: LocalizationStore
    @State private var recording = false
    private var category: String {
        if action.action == .disabled { return "停用" }
        if action.action == .openCustomApplication { return "打开应用" }
        if action.action == .customShortcut && !isSpotlightSelected { return "快捷键" }
        return "系统功能"
    }
    private let systemActions: [ButtonAction] = [.appSwitcher, .showDesktop, .missionControl, .scrollUp, .scrollDown, .volumeUp, .volumeDown, .volumeMute, .playPause, .arrowUp, .arrowDown, .arrowLeft, .arrowRight, .returnKey, .escape]
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("执行动作").fontWeight(.semibold)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(["打开应用", "快捷键", "系统功能", "停用"], id: \.self) { name in
                    Button {
                        guard category != name else { return }
                        recording = false
                        switch name {
                        case "打开应用": action = .init(action: .openCustomApplication, shortcut: nil)
                        case "快捷键": action = .init(action: .customShortcut, shortcut: nil)
                        case "系统功能": action = .init(action: .showDesktop, shortcut: nil)
                        default: action = .disabled
                        }
                    } label: { Text(name).frame(maxWidth: .infinity).padding(7).background(category == name ? Color.primary.opacity(0.1) : .clear, in: RoundedRectangle(cornerRadius: 5)) }
                }
            }
            switch category {
            case "打开应用":
                Text(applications.first(where: { $0.id == action.applicationProfileID })?.displayName ?? "尚未选择应用").fontWeight(.medium)
                Button("选择应用…", action: chooseApplication)
                Text("使用系统文件选择器选择 .app；只打开应用，不读取其内容。").font(.system(size: 12)).foregroundStyle(.secondary)
            case "快捷键":
                HStack {
                    Text(action.shortcut?.visualDisplayName(using: localization) ?? "尚未录入").font(.system(size: 16, weight: .medium))
                    Spacer()
                    Button(recording ? "取消录入" : "录入快捷键") { recording.toggle() }
                }
                if recording {
                    Text("请按快捷键；Escape 取消。").foregroundStyle(.secondary)
                    PersonalShortcutRecorder { shortcut in
                        if let shortcut { action = .init(action: .customShortcut, shortcut: shortcut) }
                        recording = false
                    }.frame(height: 30)
                }
                KeyboardShortcutPicker(shortcut: action.shortcut) { shortcut in
                    action = .init(action: .customShortcut, shortcut: shortcut)
                }
            case "系统功能":
                Text("已选：\(isSpotlightSelected ? "Spotlight" : action.action.displayName(using: localization))")
                    .fontWeight(.medium)
                systemActionButton("Spotlight · ⌘ Space", selected: isSpotlightSelected) {
                    action = .init(action: .customShortcut, shortcut: .init(keyCode: 49, modifierFlags: .command, keyLabel: "Space"))
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150))], alignment: .leading, spacing: 8) {
                    ForEach(systemActions) { value in
                        systemActionButton(value.displayName(using: localization), selected: action.action == value) {
                            action = .init(action: value, shortcut: nil)
                        }
                    }
                }
                Text("macOS 26 可用 Spotlight 搜索应用，不提供旧版启动台入口。").font(.system(size: 12)).foregroundStyle(.secondary)
            default: Text("此手势不执行操作。").foregroundStyle(.secondary)
            }
        }
    }
    private var isSpotlightSelected: Bool {
        action.action == .customShortcut && action.shortcut?.keyCode == 49 &&
            action.shortcut?.modifierFlags == .command
    }

    private func systemActionButton(_ title: String, selected: Bool, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            HStack(spacing: 6) {
                Text(title).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "checkmark").opacity(selected ? 1 : 0)
            }
            .fontWeight(selected ? .semibold : .regular)
            .padding(.horizontal, 10).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 34)
            .background(Color.primary.opacity(selected ? 0.1 : 0.025), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(selected ? 0.7 : 0.15)))
            .contentShape(RoundedRectangle(cornerRadius: 6))
        }.buttonStyle(.plain).accessibilityValue(selected ? "已选择" : "未选择")
    }

    private func chooseApplication() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle]
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.begin { result in
            guard result == .OK, let url = panel.url else { return }
            let profile = CustomApplicationProfile(displayName: url.deletingPathExtension().lastPathComponent,
                bundleIdentifier: Bundle(url: url)?.bundleIdentifier ?? "",
                applicationPath: url.path)
            applications.append(profile)
            action = .init(action: .openCustomApplication, shortcut: nil, applicationProfileID: profile.id)
        }
    }
}

struct PersonalShortcutRecorder: NSViewRepresentable {
    let captured: (CustomKeyboardShortcut?) -> Void
    func makeNSView(context: Context) -> Recorder {
        let view = Recorder(); view.captured = captured
        DispatchQueue.main.async { view.window?.makeFirstResponder(view) }
        return view
    }
    func updateNSView(_ nsView: Recorder, context: Context) { nsView.captured = captured }
    final class Recorder: NSView {
        var captured: ((CustomKeyboardShortcut?) -> Void)?
        override var acceptsFirstResponder: Bool { true }
        override func keyDown(with event: NSEvent) { captured?(event.keyCode == 53 ? nil : CustomKeyboardShortcut(event: event)) }
        override func performKeyEquivalent(with event: NSEvent) -> Bool { keyDown(with: event); return true }
    }
}

struct PersonalMicrophoneUsePicker: View {
    @Binding var use: PersonalVoiceUse
    @Binding var mode: VoiceKeyMode

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("麦克风键用途", selection: $use) {
                Text("映射按键").tag(PersonalVoiceUse.speech)
                Text("Codex 语音").tag(PersonalVoiceUse.codex)
            }.pickerStyle(.segmented)
            if use == .speech {
                PersonalVoiceModePicker(selection: $mode)
                Text("按下即按下，松开即松开；短按、长按跟随遥控器。")
                    .foregroundStyle(.secondary)
            } else {
                Text("按住麦克风键在 Codex 听写，松开结束。")
                    .foregroundStyle(.secondary)
                Text("需要输入监控和辅助功能权限。")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
    }
}

private struct PersonalVoiceModePicker: View {
    @Binding var selection: VoiceKeyMode
    var body: some View {
        Picker("映射为", selection: $selection) {
            Text("Fn").tag(VoiceKeyMode.function)
            Text("左 ⌘").tag(VoiceKeyMode.leftCommand)
            Text("右 ⌘").tag(VoiceKeyMode.rightCommand)
            Text("右 ⌥").tag(VoiceKeyMode.rightOption)
        }.pickerStyle(.segmented)
    }
}
