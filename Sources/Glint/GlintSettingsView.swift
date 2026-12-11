import AppKit
import SwiftUI
import GlintCore

/**
 * 编辑本应用的显示偏好和登录项，界面只获得需要的绑定与更新动作。
 * 系统登录项的实际状态由调用方回传，不在视图里持有系统服务或完整模型。
 */
struct GlintSettingsView: View {
    @Binding var preferences: GlintPreferences
    let installedInApplications: Bool
    let loginItemState: LoginItemState
    let startupError: String?
    let onLaunchAtLoginChange: (Bool) -> Void
    let onOpenLoginItems: () -> Void
    let onRevealApplication: () -> Void
    let onOpenApplications: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                GlintSettingsPanel("安装与启动") {
                    settingsRow("安装位置") {
                        Label(installedInApplications ? "已安装到应用程序" : "尚未安装到应用程序",
                              systemImage: installedInApplications ? "checkmark.circle" : "folder")
                            .foregroundColor(installedInApplications ? GlintAppearance.accent : .secondary)
                    }
                    if !installedInApplications {
                        Text("请将 Glint 拖入“应用程序”，从那里重新打开，再设置登录启动。")
                            .foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 8) {
                            Button("在访达中显示 Glint", action: onRevealApplication)
                            Button("打开应用程序", action: onOpenApplications)
                        }.buttonStyle(GlintButtonStyle())
                    }
                    Divider().opacity(0.5)
                    settingsRow("登录时打开 Glint") {
                        Toggle("登录时打开 Glint", isOn: Binding(
                            get: { installedInApplications && loginItemState.isRegistered }, set: onLaunchAtLoginChange
                        )).labelsHidden().toggleStyle(.switch).controlSize(.small)
                            .disabled(!installedInApplications)
                    }
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(installedInApplications ? loginItemState.title : "安装后可设置")
                                .font(.system(size: 12, weight: .medium))
                            Text(installedInApplications ? loginItemState.detail : "请先完成拖放安装，再从“应用程序”中的 Glint 开启登录启动。")
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 12)
                        Button(loginItemState == .requiresApproval ? "前往允许" : "系统登录项", action: onOpenLoginItems)
                            .buttonStyle(GlintButtonStyle())
                    }
                    if let error = startupError {
                        Text(error).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("glint.startup-error")
                    }
                }
                GlintSettingsPanel("显示与隐藏") {
                    settingsRow("自动隐藏") {
                        Picker("自动隐藏", selection: $preferences.autoHideDelay) {
                            Text("关闭").tag(0.0)
                            Text("离开后 3 秒").tag(3.0)
                            Text("离开后 6 秒").tag(6.0)
                            Text("离开后 10 秒").tag(10.0)
                            Text("离开后 20 秒").tag(20.0)
                        }.labelsHidden().frame(width: 145)
                    }
                    settingsToggle("鼠标悬停时显示", isOn: $preferences.revealOnHover)
                    settingsToggle("启动时应用隐藏设置", isOn: $preferences.startCollapsed)
                    settingsRow("切换快捷键") { Text("⌃ ⌥ 空格").foregroundColor(.secondary) }
                }
                GlintSettingsPanel("通用") {
                    settingsRow("窗口外观") {
                        Picker("窗口外观", selection: $preferences.appearance) {
                            Text("跟随系统").tag("system")
                            Text("浅色").tag("light")
                            Text("深色").tag("dark")
                        }.labelsHidden().frame(width: 145)
                    }
                }
            }.padding(.horizontal, 1).padding(.bottom, 20)
        }
    }

    /**
     * 保持设置标题和控件两列对齐。
     * 弹性间隔优先保留控件宽度，避免窄窗口中遮挡开关。
     */
    private func settingsRow<Control: View>(_ title: String, @ViewBuilder control: () -> Control) -> some View {
        HStack {
            Text(title)
            Spacer(minLength: 20)
            control()
        }.frame(minHeight: 28)
    }

    /**
     * 将布尔偏好绑定到原生开关。
     * 可见行标题和开关辅助功能名称保持一致。
     */
    private func settingsToggle(_ title: String, isOn: Binding<Bool>) -> some View {
        settingsRow(title) { Toggle(title, isOn: isOn).labelsHidden().toggleStyle(.switch).controlSize(.small) }
    }

}
