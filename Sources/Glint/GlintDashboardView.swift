import AppKit
import SwiftUI
import GlintCore

/**
 * 展示图标列表、两态筛选和操作说明，保留已确认的网格与卡片布局。
 * 扫描和移动状态仍由模型拥有，搜索框显示状态交给根视图跨页面保留。
 */
struct GlintDashboardView: View {
    @EnvironmentObject private var model: AppModel
    @Binding var searching: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            layoutSummary
            HStack(alignment: .firstTextBaseline) {
                Text(model.filter?.title ?? "所有图标").font(GlintTypography.section)
                Spacer()
                if searching { NativeSearchField(text: $model.query).frame(width: 180, height: 23) }
                Button {
                    searching.toggle()
                    if !searching { model.query = "" }
                } label: { Image(systemName: searching ? "xmark" : "magnifyingglass").font(.system(size: 12)) }
                    .buttonStyle(.plain).foregroundColor(GlintAppearance.accent).frame(width: 24, height: 24)
                    .keyboardShortcut("f", modifiers: .command).accessibilityLabel(searching ? "关闭搜索" : "搜索图标")
            }.padding(.top, 24).padding(.bottom, 14)
            HStack(alignment: .top, spacing: 18) {
                iconPanel
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        shortcutCard
                        visibilityCard
                    }
                }.frame(width: 180)
            }.frame(maxHeight: .infinity)
        }
    }

    private var layoutSummary: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "rectangle.3.group").font(.system(size: 18)).foregroundColor(GlintAppearance.accent)
                Text("图标设置").font(.system(size: 13, weight: .medium))
                Text("\(model.items.count) 个图标").font(GlintTypography.detail).foregroundColor(.secondary)
                Spacer()
                Circle().fill(GlintAppearance.accent).frame(width: 5, height: 5)
                Text(model.enabled ? (model.expanded ? "当前全部显示" : "按开关设置显示") : "已暂停")
                    .font(GlintTypography.caption).foregroundColor(.secondary)
                if model.enabled {
                    Button("暂停管理") { model.pause() }.buttonStyle(.plain)
                        .font(GlintTypography.caption).foregroundColor(GlintAppearance.accent).padding(.leading, 10)
                        .disabled(model.movingID != nil)
                }
            }
            Rectangle().fill(GlintAppearance.line).frame(height: 1).padding(.vertical, 14)
            HStack(spacing: 12) {
                ForEach(ItemVisibility.allCases) { visibility in
                    Button { model.filter = model.filter == visibility ? nil : visibility } label: {
                        HStack(spacing: 8) {
                            Image(systemName: visibility.symbol).font(.system(size: 14)).foregroundColor(GlintAppearance.accent)
                            Text(visibility.title).font(.system(size: 12, weight: .medium))
                            Spacer(minLength: 4)
                            Text("\(model.items.filter { $0.visibility == visibility }.count) 个").font(GlintTypography.caption).foregroundColor(.secondary)
                        }.padding(.horizontal, 12).frame(height: 36)
                            .background(model.filter == visibility ? GlintAppearance.accent.opacity(0.07) : GlintAppearance.card,
                                in: RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(GlintAppearance.line, lineWidth: 1))
                    }.buttonStyle(.plain).accessibilityAddTraits(model.filter == visibility ? [.isSelected] : [])
                }
            }
        }.padding(20).background(GlintAppearance.card, in: RoundedRectangle(cornerRadius: 11))
            .shadow(color: .black.opacity(0.065), radius: 16, y: 9)
    }

    private var iconPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("按菜单栏顺序").font(GlintTypography.caption).foregroundColor(.secondary)
                Spacer()
                if model.refreshing { ProgressView().controlSize(.mini) }
                Text("\(model.filteredItems.count) 个图标").font(GlintTypography.caption).foregroundColor(.secondary)
            }.padding(.bottom, 14)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
                    ForEach(model.filteredItems) { item in
                        GlintIconTile(
                            item: item,
                            isTrusted: model.trusted,
                            isBusy: model.movingID != nil,
                            isMoving: model.movingID == item.id,
                            onVisibilityChange: { model.setVisibility(item.id, to: $0) }
                        )
                    }
                }.padding(1)
                if model.filteredItems.isEmpty && !model.refreshing {
                    Text(model.query.isEmpty ? "没有符合此显示设置的图标。" : "没有找到匹配的应用。")
                        .font(.system(size: 12)).foregroundColor(.secondary).padding(.vertical, 45)
                }
            }.frame(maxHeight: .infinity)
            if !model.trusted {
                HStack(spacing: 5) {
                    Image(systemName: "info.circle").foregroundColor(GlintAppearance.accent)
                    Text("更改显示开关需要辅助功能权限").foregroundColor(.secondary)
                    Spacer(minLength: 4)
                    Button("允许控制…") { model.openAccessibilitySettings() }.buttonStyle(.plain).foregroundColor(GlintAppearance.accent)
                }.font(GlintTypography.caption).padding(.top, 14)
            }
        }.padding(18).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(GlintAppearance.card, in: RoundedRectangle(cornerRadius: 10))
            .shadow(color: .black.opacity(0.055), radius: 14, y: 8)
    }

    private var shortcutCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "command").font(.system(size: 18)).foregroundColor(GlintAppearance.accent)
            Text("快捷切换").font(GlintTypography.subsection)
            Text(!model.enabled ? "启用后可用快捷键显示或隐藏已关闭开关的图标。" : (model.shortcutAvailable
                ? "按快捷键，统一显示或隐藏已关闭开关的图标。" : "当前快捷键不可用，请点击窗口或菜单栏箭头。"))
                .font(GlintTypography.detail).foregroundColor(.secondary).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            Text("⌃  ⌥  空格").font(.system(size: 13, weight: .medium))
                .foregroundColor(GlintAppearance.accent).padding(.horizontal, 11).padding(.vertical, 9)
                .background(GlintAppearance.card.opacity(0.68), in: RoundedRectangle(cornerRadius: 5))
        }.frame(maxWidth: .infinity, alignment: .leading).padding(18)
            .background(tintedSurface(GlintAppearance.greenCard)).clipShape(RoundedRectangle(cornerRadius: 10))
    }

    /**
     * 说明两态开关的用途和实际权限条件。
     * 授权入口只打开系统设置，是否允许由用户决定。
     */
    private var visibilityCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "switch.2").font(.system(size: 17)).foregroundColor(GlintAppearance.accent)
            Text("显示开关").font(GlintTypography.subsection)
            Text(model.trusted ? "开启为显示，关闭为隐藏。直接使用每个图标下方的开关。" : "允许辅助功能权限后，就能直接用开关选择显示或隐藏。")
                .font(GlintTypography.detail).foregroundColor(.secondary).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            if !model.trusted {
                Button("前往设置…") { model.openAccessibilitySettings() }
                    .buttonStyle(GlintButtonStyle()).accessibilityIdentifier("glint.permission")
            }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(18)
            .background(tintedSurface(GlintAppearance.blueCard)).clipShape(RoundedRectangle(cornerRadius: 10))
    }

    /**
     * 用浅色渐变和斜向亮面还原示例的辅助卡片表面。
     * 背景装饰不可交互，不影响文字阅读或卡片命中范围。
     */
    private func tintedSurface(_ color: Color) -> some View {
        GeometryReader { geometry in
            LinearGradient(colors: [GlintAppearance.card, color], startPoint: .topLeading, endPoint: .bottomTrailing)
            Rectangle().fill(color.opacity(0.35)).frame(width: geometry.size.width * 1.1, height: geometry.size.height)
                .rotationEffect(.degrees(35)).offset(x: geometry.size.width * 0.45, y: geometry.size.height * 0.42)
        }.allowsHitTesting(false).accessibilityHidden(true)
    }

}
