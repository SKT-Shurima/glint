import AppKit
import SwiftUI
import GlintCore

/**
 * 说明当前两态交互、权限条件与退出行为，不持有可写应用状态。
 * 文案保持与完整版本的真实能力一致，不混入商店实验或其他产品提示。
 */
struct GlintHelpView: View {
    var body: some View {
        ScrollView {
            GlintSettingsPanel("使用 Glint") {
                helpSection("安装与登录启动", text: "打开 DMG 后，将 Glint 拖到 Applications（应用程序），再从应用程序中打开。进入“设置 → 安装与启动”可开启登录时打开；若显示等待系统允许，点击“前往允许”，返回后会自动刷新状态。Glint 不显示程序坞图标，可在访达的应用程序中找到。")
                helpSection("支持范围", text: "本版本支持 macOS 15–26，适用于 Intel 和 Apple 芯片 Mac。macOS 27 及更新版本尚未完成菜单栏适配，不会启用图标管理。")
                helpSection("两种状态", text: "每个图标只有显示和隐藏。开启图标下方的开关表示显示，关闭表示隐藏。设置实际生效后才会保存。")
                helpSection("允许控制", text: "修改其他应用的菜单栏图标需要辅助功能权限。点击“前往设置”，在辅助功能中允许 Glint，然后回到窗口使用开关。")
                helpSection("菜单栏按钮", text: "已经设置隐藏的图标，可通过 Glint 菜单栏按钮或 ⌃⌥空格统一显示或隐藏。没有隐藏项时，窗口中的切换按钮保持禁用。")
                helpSection("系统图标", text: "系统保留的图标开关不可更改，请在 macOS 系统设置中管理。暂停或退出 Glint 会恢复菜单栏空间。")
            }.padding(.horizontal, 1).padding(.bottom, 20)
        }
    }

    /**
     * 用短标题和正文说明一次实际操作。
     * 正文允许换行，宽窗口中也不强制压成一行。
     */
    private func helpSection(_ title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.system(size: 13, weight: .medium))
            Text(text).font(GlintTypography.body).foregroundColor(.secondary).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        }
    }

}
