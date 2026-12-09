import SwiftUI

/**
 * 为通用设置与使用帮助提供同一套白色分区表面。
 * 只组合标题与内容，不读取应用状态，也不改变内部控件的行为。
 */
struct GlintSettingsPanel<Content: View>: View {
    let title: String
    let content: Content

    /**
     * 在所属页面构建时接收当前分区内容，不保存可写模型或系统服务。
     */
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title).font(GlintTypography.subsection)
            Divider().opacity(0.5)
            content
        }.font(GlintTypography.body).padding(24).frame(maxWidth: .infinity, alignment: .leading)
            .background(GlintAppearance.card, in: RoundedRectangle(cornerRadius: 10))
            .shadow(color: .black.opacity(0.04), radius: 12, y: 6)
    }
}
