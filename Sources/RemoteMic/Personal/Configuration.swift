import AppKit

enum PersonalVoiceUse: String, Codable, CaseIterable {
    // Keep the stored "speech" value compatible; it now means a direct key mapping.
    case speech, codex

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = try container.decode(String.self)
        if value == "shortcut" { self = .speech; return }
        guard let use = Self(rawValue: value) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown microphone use")
        }
        self = use
    }
}

enum PersonalVerticalPreset: String, CaseIterable {
    case arrows = "方向选择", scroll = "上下滚动", pages = "上下翻页"
}

struct PersonalConfiguration: Codable, Equatable {
    var version = 1
    var bindings: [RemoteButton: [ButtonTrigger: ConfiguredButtonAction]] = [:]
    var applications: [CustomApplicationProfile] = []
    var voiceUse: PersonalVoiceUse = .speech
    var voiceMode: VoiceKeyMode = .function
    var voiceAction: ConfiguredButtonAction = .disabled
    var launchAtLogin = false

    static var defaults: Self {
        var value = Self()
        let actions: [RemoteButton: ButtonAction] = [
            .up: .arrowUp, .down: .arrowDown, .left: .arrowLeft, .right: .arrowRight,
            .ok: .returnKey, .back: .escape, .home: .showDesktop,
            .volumeUp: .volumeUp, .volumeDown: .volumeDown, .menu: .appSwitcher, .tv: .disabled,
        ]
        for (button, action) in actions {
            value.bindings[button] = [.singleClick: .init(action: action, shortcut: nil)]
        }
        return value
    }

    func binding(_ button: RemoteButton, _ trigger: ButtonTrigger) -> ConfiguredButtonAction {
        guard button != .power else { return .disabled }
        return bindings[button]?[trigger] ?? .disabled
    }

    mutating func set(_ action: ConfiguredButtonAction, button: RemoteButton, trigger: ButtonTrigger) {
        guard button != .power else { return }
        bindings[button, default: [:]][trigger] = action
    }

    mutating func apply(_ preset: PersonalVerticalPreset) {
        for button in [RemoteButton.up, .down] {
            let action: ConfiguredButtonAction
            switch preset {
            case .arrows: action = .init(action: button == .up ? .arrowUp : .arrowDown, shortcut: nil)
            case .scroll: action = .init(action: button == .up ? .scrollUp : .scrollDown, shortcut: nil)
            case .pages:
                action = .init(action: .customShortcut, shortcut: .init(
                    keyCode: button == .up ? 116 : 121, modifierFlags: [],
                    keyLabel: button == .up ? "Page Up" : "Page Down"))
            }
            bindings[button] = [.singleClick: action]
        }
    }

    func validate() throws {
        guard version == 1, bindings[.power] == nil else { throw PersonalSettingsError.invalidConfiguration }
        let allowed = Set(RemoteButton.xiaomiCases.filter { $0 != .power })
        guard Set(bindings.keys).isSubset(of: allowed) else { throw PersonalSettingsError.invalidConfiguration }
        let allActions = bindings.values.flatMap { $0.values }
        for binding in allActions {
            if binding.action == .customShortcut, binding.shortcut == nil {
                throw PersonalSettingsError.missingShortcut
            }
            if binding.action == .openCustomApplication,
               !applications.contains(where: { $0.id == binding.applicationProfileID }) {
                throw PersonalSettingsError.missingApplication
            }
        }
    }

    func apply(to settings: AppSettings) {
        settings.customMappingEnabled = true
        settings.selectedAudioDeviceUID = "MiRemoteV2ch_UID"
        settings.voiceKeyMode = voiceMode
        settings.voiceFnTapModeEnabled = false
        settings.localTranscriptHistoryEnabled = false
        settings.localOriginalAudioRecordingEnabled = false
        settings.setExperimentalContinuousRecordingEnabled(false)
        for profile in applications {
            if settings.customApplicationProfile(id: profile.id) == nil {
                settings.addCustomApplicationProfile(profile)
            } else { settings.updateCustomApplicationProfile(profile) }
        }
        for button in RemoteButton.xiaomiCases {
            for trigger in ButtonTrigger.allCases {
                let value = binding(button, trigger)
                settings.setAction(value.action, for: button, trigger: trigger)
                settings.setShortcut(value.shortcut, for: button, trigger: trigger)
                settings.setApplicationProfileID(value.applicationProfileID, for: button, trigger: trigger)
            }
            settings.setAllowsRapidPress(true, for: button)
        }
    }
}

enum PersonalSettingsError: LocalizedError {
    case invalidConfiguration, missingShortcut, missingApplication, loginUpdate
    var errorDescription: String? {
        switch self {
        case .invalidConfiguration: return "配置格式不受支持，未应用更改。"
        case .missingShortcut: return "请先录入所选动作的快捷键。"
        case .missingApplication: return "请先选择要打开的应用。"
        case .loginUpdate: return "登录启动未能更新；草稿已保留，请检查系统登录项。"
        }
    }
}
