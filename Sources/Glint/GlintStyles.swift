import SwiftUI
import AppKit
import GlintCore

/**
 * 定义示例中的薄荷绿外框、白色面板和低饱和辅助表面。
 * 深色外观保持同一布局，颜色随应用窗口切换，不修改系统主题。
 */
enum GlintAppearance {
    static let accent = adaptive(light: NSColor(red: 0.25, green: 0.48, blue: 0.33, alpha: 1),
        dark: NSColor(red: 0.61, green: 0.80, blue: 0.66, alpha: 1))
    static let outerTop = adaptive(light: NSColor(red: 0.85, green: 0.94, blue: 0.87, alpha: 1),
        dark: NSColor(red: 0.15, green: 0.23, blue: 0.19, alpha: 1))
    static let outerBottom = adaptive(light: NSColor(red: 0.95, green: 0.98, blue: 0.90, alpha: 1),
        dark: NSColor(red: 0.12, green: 0.17, blue: 0.14, alpha: 1))
    static let panel = adaptive(light: NSColor(red: 0.99, green: 1, blue: 0.99, alpha: 1),
        dark: NSColor(red: 0.12, green: 0.15, blue: 0.13, alpha: 1))
    static let card = adaptive(light: .white, dark: NSColor(red: 0.16, green: 0.19, blue: 0.17, alpha: 1))
    static let tile = adaptive(light: NSColor(red: 0.97, green: 0.975, blue: 0.97, alpha: 1),
        dark: NSColor(red: 0.19, green: 0.22, blue: 0.20, alpha: 1))
    static let greenCard = adaptive(light: NSColor(red: 0.87, green: 0.96, blue: 0.84, alpha: 1),
        dark: NSColor(red: 0.20, green: 0.31, blue: 0.23, alpha: 1))
    static let blueCard = adaptive(light: NSColor(red: 0.85, green: 0.90, blue: 0.99, alpha: 1),
        dark: NSColor(red: 0.20, green: 0.24, blue: 0.33, alpha: 1))
    static let buttonTop = Color(red: 0.25, green: 0.49, blue: 0.33)
    static let buttonBottom = Color(red: 0.22, green: 0.46, blue: 0.30)
    static let line = Color.primary.opacity(0.06)

    /**
     * 为窗口表面提供对应的浅色和深色值。
     * 避免固定白色在深色模式中形成刺眼的面板。
     */
    private static func adaptive(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        })
    }
}

/**
 * 统一窗口的字号层级，减少大标题与细小说明之间的跳变。
 * 正文使用系统常规字重，较粗字重只用于少量标题和当前选中项。
 */
enum GlintTypography {
    static let title = Font.system(size: 22, weight: .medium)
    static let section = Font.system(size: 15, weight: .medium)
    static let subsection = Font.system(size: 14, weight: .medium)
    static let body = Font.system(size: 13)
    static let detail = Font.system(size: 12)
    static let caption = Font.system(size: 11)
}

/**
 * 提供示例中的绿色胶囊主按钮和轻量白色辅助按钮。
 * 悬停、按下只改变表面和阴影，点击范围及文字位置始终保持稳定。
 */
struct GlintButtonStyle: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false

    /**
     * 根据操作层级生成按钮外观。
     * 禁用状态降低强调，不通过缩放和位移制造按下效果。
     */
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 12, weight: .medium))
            .foregroundColor(primary ? .white : GlintAppearance.accent)
            .padding(.horizontal, primary ? 15 : 11).frame(height: primary ? 34 : 30)
            .background(LinearGradient(colors: primary
                ? [GlintAppearance.buttonTop, GlintAppearance.buttonBottom]
                : [GlintAppearance.card, GlintAppearance.card], startPoint: .top, endPoint: .bottom),
                in: RoundedRectangle(cornerRadius: primary ? 17 : 7))
            .overlay(RoundedRectangle(cornerRadius: primary ? 17 : 7)
                .strokeBorder(primary ? .white.opacity(0.12) : GlintAppearance.line, lineWidth: 1))
            .overlay(RoundedRectangle(cornerRadius: primary ? 17 : 7)
                .fill(Color.primary.opacity(configuration.isPressed ? 0.10 : (hovered ? 0.025 : 0))))
            .shadow(color: GlintAppearance.accent.opacity(primary ? 0.15 : 0.04), radius: primary ? 8 : 4, y: primary ? 4 : 2)
            .opacity(enabled ? 1 : 0.4).onHover { hovered = $0 }
    }
}

/**
 * 以示例中的白色高亮标识侧栏选中项。
 * 保留系统焦点和选择语义，悬停不会改变导航行的尺寸。
 */
struct GlintNavigationStyle: ButtonStyle {
    let selected: Bool
    @State private var hovered = false

    /**
     * 生成紧凑的侧栏导航行。
     * 选中项用白色表面和字重区分，不把整块侧栏变成强调色。
     */
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.padding(.horizontal, 11).frame(height: 34)
            .background(GlintAppearance.card.opacity(selected ? 0.76 : (hovered ? 0.30 : 0)),
                in: RoundedRectangle(cornerRadius: 6))
            .shadow(color: .black.opacity(selected ? 0.025 : 0), radius: 8, y: 4)
            .opacity(configuration.isPressed ? 0.72 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 6)).onHover { hovered = $0 }
    }
}
