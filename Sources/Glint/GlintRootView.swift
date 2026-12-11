import AppKit
import SwiftUI
import GlintCore

/**
 * 按用户给定示例组织薄荷色侧栏、内嵌白面板和两态图标网格。
 * 摘要与显示状态均来自真实菜单栏快照，所有操作仍交给原有模型。
 */
struct GlintRootView: View {
    @EnvironmentObject private var model: AppModel
    @State private var searching = false

    var body: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: 188)
            VStack(alignment: .leading, spacing: 0) {
                header
                if let notice = model.notice { noticeView(notice) }
                switch model.page {
                case .items:
                    if model.compatibility.canManageMenuBar {
                        GlintDashboardView(searching: $searching)
                    } else {
                        compatibilityPanel
                    }
                case .preferences:
                    GlintSettingsView(
                        preferences: $model.preferences,
                        installedInApplications: model.installedInApplications,
                        loginItemState: model.loginItemState,
                        startupError: model.startupError,
                        onLaunchAtLoginChange: model.setLaunchAtLogin,
                        onOpenLoginItems: model.openLoginItemsSettings,
                        onRevealApplication: model.revealApplication,
                        onOpenApplications: model.openApplicationsFolder
                    )
                case .help: GlintHelpView()
                }
            }
            .padding(.horizontal, 32).padding(.top, 28).padding(.bottom, 22)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(GlintAppearance.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.40), lineWidth: 1))
            .padding(.trailing, 12).padding(.top, 7).padding(.bottom, 12)
        }
        .background(LinearGradient(colors: [GlintAppearance.outerTop, GlintAppearance.outerBottom],
            startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea())
        .tint(GlintAppearance.accent).frame(minWidth: 1000, minHeight: 700)
    }

    /**
     * 将彩色标志、Glint 品牌文字和页面导航集中在侧栏。
     * 品牌文字使用正式名称，导航选择仍由模型中的当前页面和筛选状态决定。
     */
    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(nsImage: BrandAssets.interfaceMark).resizable().interpolation(.high)
                    .aspectRatio(contentMode: .fit).frame(width: 29, height: 22).accessibilityHidden(true)
                Text("Glint").font(.system(size: 16, weight: .semibold))
            }.padding(.horizontal, 13).padding(.top, 22).padding(.bottom, 30)
            Text("我的菜单栏").font(GlintTypography.caption).padding(.leading, 13).padding(.bottom, 10)
            VStack(spacing: 5) {
                navigationRow("所有图标", symbol: "square.grid.2x2", visibility: nil)
                ForEach(ItemVisibility.allCases) { visibility in navigationRow(visibility.title, symbol: visibility.symbol, visibility: visibility) }
            }
            Rectangle().fill(GlintAppearance.accent.opacity(0.08)).frame(height: 1).padding(.vertical, 18)
            VStack(spacing: 5) {
                pageNavigation("设置", symbol: "gearshape", page: .preferences)
                pageNavigation("使用帮助", symbol: "questionmark.circle", page: .help)
            }
            Spacer()
            HStack(spacing: 10) {
                Image(systemName: model.enabled ? "checkmark" : "pause")
                    .font(.system(size: 11, weight: .semibold)).foregroundColor(.white)
                    .frame(width: 30, height: 30)
                    .background(GlintAppearance.buttonTop, in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.compatibility.canManageMenuBar
                        ? (model.enabled ? "Glint 已启用" : "Glint 已暂停") : "当前系统暂不支持")
                        .font(.system(size: 12, weight: .medium))
                    Text(model.compatibility.canManageMenuBar
                        ? "本机 · \(model.items.count) 个图标" : "macOS \(model.compatibility.majorVersion)")
                        .font(GlintTypography.caption).foregroundColor(.secondary)
                }
                Spacer(minLength: 0)
            }.padding(11).background(GlintAppearance.card.opacity(0.48), in: RoundedRectangle(cornerRadius: 8))
                .padding(.bottom, 17)
        }.padding(.horizontal, 12).foregroundColor(.primary.opacity(0.85))
    }

    /**
     * 提供对已选择隐藏的图标进行统一显示或隐藏的入口。
     * 系统不受支持或没有隐藏项时禁用按钮，避免显示虚假的操作结果。
     */
    private var header: some View {
        HStack(spacing: 14) {
            Text(model.page == .items ? "我的菜单栏" : (model.page == .preferences ? "设置" : "使用帮助"))
                .font(GlintTypography.title)
            Spacer()
            if model.page == .items {
                Button { model.toggleExpansion() } label: {
                    Label(model.compatibility.canManageMenuBar
                        ? (model.enabled ? (model.expanded ? "隐藏" : "显示") : "启用") : "暂不支持",
                        systemImage: model.expanded ? "eye.slash" : "eye")
                }.buttonStyle(GlintButtonStyle(primary: true))
                    .disabled(!model.compatibility.canManageMenuBar || model.movingID != nil
                        || (model.enabled && !model.items.contains { $0.visibility == .hidden }))
                    .help(model.compatibility.unavailableReason ?? "关闭图标下方的显示开关后，可在这里统一显示或隐藏。")
                    .accessibilityIdentifier("glint.primary-toggle")
                Button { model.refresh() } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(GlintButtonStyle()).help("刷新图标列表").accessibilityLabel("刷新图标列表")
            }
        }.padding(.bottom, 24)
    }

    /**
     * 在不支持的系统上保留窗口入口并说明真实兼容范围。
     * 不展示辅助功能授权引导或可操作图标，避免把系统版本问题误导成权限问题。
     */
    private var compatibilityPanel: some View {
        VStack {
            GlintSettingsPanel("系统兼容性") {
                Text(model.compatibility.unavailableReason ?? "当前系统暂不支持图标管理。")
                    .font(GlintTypography.body).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("本版本支持 macOS 15–26，安装包同时适用于 Intel 和 Apple 芯片 Mac。")
                    .font(GlintTypography.detail).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
    }

    /**
     * 生成显示与隐藏两个筛选入口。
     * 数量来自完整快照，切换筛选保留当前搜索条件，不改变图标本身的显示设置。
     */
    private func navigationRow(_ title: String, symbol: String, visibility: ItemVisibility?) -> some View {
        let selected = model.page == .items && model.filter == visibility
        let count = visibility.map { value in model.items.filter { $0.visibility == value }.count } ?? model.items.count
        return Button {
            model.page = .items
            model.filter = visibility
        } label: {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.system(size: 15, weight: .regular)).foregroundColor(GlintAppearance.accent.opacity(0.75)).frame(width: 18)
                Text(title).font(.system(size: 13, weight: selected ? .medium : .regular))
                Spacer(minLength: 3)
                if count > 0 { Text(String(count)).font(GlintTypography.caption).foregroundColor(.secondary) }
            }
        }.buttonStyle(GlintNavigationStyle(selected: selected)).accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    /**
     * 将通用设置和帮助入口固定在侧栏分隔线下方。
     * 这里只切换窗口内容，不改变菜单栏运行状态。
     */
    private func pageNavigation(_ title: String, symbol: String, page: GlintPage) -> some View {
        Button { model.page = page } label: {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.system(size: 15)).foregroundColor(GlintAppearance.accent.opacity(0.65)).frame(width: 18)
                Text(title).font(GlintTypography.body)
                Spacer()
            }
        }.buttonStyle(GlintNavigationStyle(selected: model.page == page))
            .accessibilityIdentifier(page == .preferences ? "glint.settings" : "glint.help")
            .accessibilityAddTraits(model.page == page ? [.isSelected] : [])
    }

    /**
     * 在主面板内显示真实运行提示。
     * 用户可以关闭提示，提示不会浮在网格或主操作按钮上方。
     */
    private func noticeView(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(text).font(.system(size: 11)).foregroundColor(.secondary)
            Spacer()
            Button { model.notice = nil } label: { Image(systemName: "xmark").font(.system(size: 9)) }
                .buttonStyle(.plain).accessibilityLabel("关闭提示")
        }.padding(12).background(GlintAppearance.accent.opacity(0.05), in: RoundedRectangle(cornerRadius: 6)).padding(.bottom, 16)
    }
}
