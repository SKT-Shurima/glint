import AppKit
import SwiftUI
import GlintCore

/**
 * 在每个真实图标下提供显示或隐藏开关。
 * 绑定值来自已验证快照，不在系统移动成功前乐观修改状态；系统保留图标不可操作。
 */
struct GlintIconTile: View {
    let item: MenuItemSnapshot
    let isTrusted: Bool
    let isBusy: Bool
    let isMoving: Bool
    let onVisibilityChange: (ItemVisibility) -> Void

    /**
     * 用用户熟悉的名称展示输入法辅助进程。
     * 不改变持久身份或系统移动目标。
     */
    private var displayName: String {
        item.appName == "TextInputMenuAgent" ? "输入法" : item.appName
    }

    var body: some View {
        VStack(spacing: 8) {
            if let icon = NSRunningApplication(processIdentifier: item.processID)?.icon {
                Image(nsImage: icon).resizable().frame(width: 24, height: 24).accessibilityHidden(true)
            } else {
                Image(systemName: "app").font(.system(size: 23)).frame(width: 24, height: 24)
            }
            Text(displayName).font(GlintTypography.detail).lineLimit(1).truncationMode(.tail)
                .frame(maxWidth: .infinity)
            HStack(spacing: 6) {
                Text(item.visibility.title).font(GlintTypography.caption).foregroundColor(.secondary)
                Toggle("显示图标", isOn: Binding(get: { item.visibility == .visible }, set: {
                    onVisibilityChange($0 ? .visible : .hidden)
                })).labelsHidden().toggleStyle(.switch).controlSize(.mini)
                    .disabled(!isTrusted || !item.isMovable || isBusy)
                    .accessibilityLabel(displayName).accessibilityValue(item.visibility.title)
                    .accessibilityIdentifier("glint.visibility." + item.id)
                    .help(!isTrusted ? "请先允许 Glint 使用辅助功能权限。" : (!item.isMovable
                        ? (item.bundleID.hasPrefix("com.apple.") ? "系统图标请在 macOS 系统设置中管理。" : "此应用未提供可控制的菜单栏图标。")
                        : "开启为显示，关闭为隐藏。"))
            }
        }.padding(.horizontal, 7).frame(maxWidth: .infinity).frame(height: 100)
            .background(item.visibility == .hidden ? GlintAppearance.accent.opacity(0.06) : GlintAppearance.tile,
                in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(GlintAppearance.line, lineWidth: 1))
            .overlay {
                if isMoving {
                    ProgressView().controlSize(.small).padding(8).background(GlintAppearance.card, in: Circle())
                }
            }
    }
}
