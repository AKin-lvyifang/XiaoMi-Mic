import AppKit
import SwiftUI

@MainActor
struct PersonalVoiceView: View {
    @ObservedObject var session: PersonalSettingsSession
    var body: some View {
        PersonalSection(title: "麦克风键用途") {
            PersonalMicrophoneUsePicker(use: $session.draft.voiceUse, mode: $session.draft.voiceMode)
        }
    }
}

@MainActor
struct PersonalAudioStatus: View {
    @ObservedObject var bridge: BridgeAppModel
    var body: some View {
        let present = bridge.audioDevices.contains { $0.name == "MiRemoteV 2ch" }
        Text(present ? (bridge.isAudioOutputReady ? "MiRemoteV 2ch 音频输出已准备。" : "已检测到 MiRemoteV 2ch，音频输出尚未准备。") : "未检测到 MiRemoteV 2ch；缺少驱动不影响按键映射。")
            .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
}

@MainActor
struct PersonalConnectionView: View {
    @ObservedObject var runtime: PersonalRuntime
    @ObservedObject var session: PersonalSettingsSession
    var body: some View {
        VStack(spacing: 20) {
            PersonalConnectionStatus(bridge: runtime.bridge, running: runtime.isRunning)
            PersonalSection(title: "按键权限") {
                permissionRow(.inputMonitoring, granted: runtime.permissions.inputMonitoringGranted)
                Divider()
                permissionRow(.accessibility, granted: runtime.permissions.accessibilityGranted)
                Text("点击授权后，将应用卡片拖入系统列表并打开开关。缺少权限时仍可编辑和保存。").font(.system(size: 12)).foregroundStyle(.secondary)
            }
            PersonalSection(title: "声音通道") {
                PersonalAudioStatus(bridge: runtime.bridge)
                Text("遥控器麦克风 → 蓝牙 → MiRemoteV 2ch。声音传输与按键映射独立。").foregroundStyle(.secondary)
            }
            PersonalSection(title: "菜单栏与后台") {
                HStack {
                    Text(runtime.isRunning ? "后台正在运行" : "后台已暂停")
                    Spacer()
                    Button(runtime.isRunning ? "暂停" : "恢复") { runtime.isRunning ? runtime.pause() : runtime.resume() }
                }
                Toggle("登录 Mac 后启动", isOn: $session.draft.launchAtLogin)
                LoginStatus(service: runtime.bridge.loginItemService)
                Text("关闭设置窗口会保留当前后台状态。退出菜单栏应用后，映射与语音桥接停止。").foregroundStyle(.secondary)
            }
            HStack { Button("重新检测") { runtime.refresh() }; Spacer() }
        }
    }
    private func permissionRow(_ permission: PersonalPermission, granted: Bool) -> some View {
        HStack {
            Text(permission.title); Spacer(); Text(granted ? "已生效" : "尚未生效").foregroundStyle(.secondary)
            Button(granted ? "查看授权" : "去授权…") {
                (NSApp.delegate as? PersonalAppDelegate)?.showPermissionGuide(permission)
            }
        }
    }
}

@MainActor
private struct PersonalConnectionStatus: View {
    @ObservedObject var bridge: BridgeAppModel
    @EnvironmentObject var localization: LocalizationStore
    let running: Bool
    var body: some View {
        PersonalSection(title: "蓝牙连接") {
            HStack { Text("小米蓝牙遥控器 2 Pro"); Spacer(); Text(running && bridge.isConnected ? "已连接" : "未连接").fontWeight(.medium) }
            Text(running ? bridge.connectionStatus.text(using: localization) : "服务已暂停").foregroundStyle(.secondary)
            Text("先在 macOS 蓝牙设置中配对，后台运行后自动连接；断开后待机。连接不代表声音已就绪。").font(.system(size: 12)).foregroundStyle(.secondary)
            Button("打开蓝牙设置") { openSystemSettings("Bluetooth") }
        }
    }
}

@MainActor
private struct LoginStatus: View {
    @ObservedObject var service: LoginItemService
    var body: some View {
        HStack {
            Text(service.requiresApproval ? "系统登录项需要批准" : service.isEnabled ? "系统状态：已注册" : "系统状态：未注册")
                .font(.system(size: 12)).foregroundStyle(.secondary)
            if service.requiresApproval { Button("打开登录项") { service.openLoginItemsSettings() } }
        }
    }
}

extension VoiceKeyMode {
    var personalLabel: String {
        switch self { case .function: return "Fn"; case .leftCommand: return "左 Command"; case .rightCommand: return "右 Command"; case .rightOption: return "右 Option" }
    }
}

@MainActor
private func openSystemSettings(_ section: String) {
    let target: String
    switch section {
    case "Bluetooth": target = "x-apple.systempreferences:com.apple.BluetoothSettings"
    case "Keyboard": target = "x-apple.systempreferences:com.apple.Keyboard-Settings.extension"
    default: target = "x-apple.systempreferences:com.apple.preference.security?" + section.replacingOccurrences(of: "Privacy&", with: "")
    }
    if let url = URL(string: target) { NSWorkspace.shared.open(url) }
}
