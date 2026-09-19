import AppKit
import SwiftUI

@MainActor
struct PersonalSettingsView: View {
    @ObservedObject var runtime: PersonalRuntime
    @ObservedObject var session: PersonalSettingsSession
    let close: () -> Void
    @State private var page = 0
    @State private var restoreRequested = false
    private let pages = [("按键映射", "button.programmable"), ("麦克风键用途", "mic"), ("连接与后台", "antenna.radiowaves.left.and.right")]

    private var missingPermissions: [String] {
        var names: [String] = []
        if !runtime.permissions.inputMonitoringGranted { names.append("输入监控") }
        if !runtime.permissions.accessibilityGranted { names.append("辅助功能") }
        return names
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 22) {
                Label("遥控设置", systemImage: "appletvremote.gen4").font(.system(size: 16, weight: .semibold)).padding(.top, 12)
                VStack(spacing: 6) {
                    ForEach(0..<3) { index in
                        Button { page = index } label: {
                            Label(pages[index].0, systemImage: pages[index].1)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(10)
                                .background(page == index ? Color.primary.opacity(0.09) : .clear, in: RoundedRectangle(cornerRadius: 6))
                        }.buttonStyle(.plain)
                    }
                }
                Spacer()
                Divider()
                Text("小米蓝牙遥控器 2 Pro").fontWeight(.medium)
                Text(runtime.isRunning ? "后台运行 · 连接后自动接管" : "已暂停 · 设置仍可编辑").font(.system(size: 12)).foregroundStyle(.secondary)
            }.padding(16).frame(width: 185).frame(maxHeight: .infinity).background(.regularMaterial)
            Divider()
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 7) {
                                Text(pages[page].0).font(.system(size: 24, weight: .semibold))
                                Text(["先编辑，再保存。选择按键不会执行动作。", "选择映射按键或 Codex 语音，保存后生效。", "分别核对连接、权限与声音通道。"][page]).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if page == 0 { Button("恢复默认") { restoreRequested.toggle() } }
                        }
                        if restoreRequested {
                            PersonalSection(title: "恢复默认配置") {
                                Text("重置全部按键与麦克风键用途；登录启动不变。仅改草稿，保存后生效。")
                                HStack {
                                    Button("确认恢复") { session.restoreDefaults(); restoreRequested = false }
                                    Button("取消") { restoreRequested = false }
                                }
                            }
                        }
                        switch page {
                        case 0: PersonalMappingView(session: session)
                        case 1: PersonalVoiceView(session: session)
                        default: PersonalConnectionView(runtime: runtime, session: session)
                        }
                    }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
                }
                Divider()
                if session.confirmClose {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("有尚未保存的更改").fontWeight(.semibold)
                        Text("保存并关闭会保留当前的运行或暂停状态。").foregroundStyle(.secondary)
                        HStack {
                            Button("保存并关闭") { if session.save(startIfStopped: false) { close() } }
                            Button("不保存关闭") { session.discard(); close() }
                            Button("继续编辑") { session.confirmClose = false }
                        }
                    }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
                }
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(session.isDirty ? "有未保存的更改" : runtime.isRunning
                            ? (missingPermissions.isEmpty ? "当前设置已应用" : "配置已保存 · 普通按键权限未生效")
                            : "使用最后保存的配置")
                        if runtime.isRunning && !missingPermissions.isEmpty {
                            Text("尚未生效：" + missingPermissions.joined(separator: "、"))
                                .font(.system(size: 12)).foregroundStyle(.secondary)
                        }
                        if !session.message.isEmpty { Text(session.message).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                    }
                    Spacer(minLength: 8)
                    if !missingPermissions.isEmpty {
                        Button("去授权…") {
                            let permission: PersonalPermission = runtime.permissions.inputMonitoringGranted ? .accessibility : .inputMonitoring
                            (NSApp.delegate as? PersonalAppDelegate)?.showPermissionGuide(permission)
                        }
                    }
                    Button("放弃更改") { session.discard() }.disabled(!session.isDirty)
                    Button(runtime.isRunning ? "保存并应用" : "保存并启动") { session.save(startIfStopped: true) }
                        .disabled(runtime.isRunning && !session.isDirty).keyboardShortcut("s", modifiers: .command)
                }.padding(18).frame(minHeight: 72).background(.bar)
            }
        }.font(.system(size: 13)).tint(.primary)
    }
}

struct PersonalSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.system(size: 16, weight: .semibold))
            content
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background(.background, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(.primary.opacity(0.13)))
    }
}
