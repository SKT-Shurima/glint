import AppKit
import Combine
import GlintCore

/**
 * 表示设置窗口的导航目标。
 * 导航只改变本应用界面，不直接改变系统菜单栏布局。
 */
enum GlintPage: String, CaseIterable, Identifiable {
    case items
    case preferences
    case help

    var id: String { rawValue }

    var title: String {
        switch self {
        case .items: return "图标"
        case .preferences: return "通用"
        case .help: return "帮助"
        }
    }

    var symbol: String {
        switch self {
        case .items: return "menubar.rectangle"
        case .preferences: return "gearshape"
        case .help: return "questionmark.circle"
        }
    }
}

/**
 * 拥有应用运行状态、用户偏好与图标操作事务。
 * 控制器通过明确回调协作，不接收整个窗口、组件实例或可写状态容器。
 */
final class AppModel: ObservableObject {
    let compatibility: MacOSCompatibility
    @Published var page: GlintPage = .items
    @Published var query = ""
    @Published var filter: ItemVisibility?
    @Published private(set) var items: [MenuItemSnapshot] = []
    @Published private(set) var enabled = false
    @Published private(set) var expanded = false
    @Published private(set) var trusted = false
    @Published private(set) var refreshing = false
    @Published private(set) var movingID: String?
    @Published private(set) var shortcutAvailable = false
    @Published var notice: String?
    /**
     * 保存最近一次系统登录项状态，待批准与已启用分别呈现。
     */
    @Published private(set) var loginItemState = LoginItemState.notRegistered
    /**
     * 仅当运行副本位于实际应用程序目录时允许新增登录启动。
     */
    @Published private(set) var installedInApplications = false
    /**
     * 在登录启动开关附近显示本次设置失败，不覆盖菜单栏操作提示。
     */
    @Published private(set) var startupError: String?
    @Published var preferences = GlintPreferences() {
        didSet {
            guard !isRestoringPreferences else { return }
            savePreferences()
            applyPreferences()
        }
    }
    var showWindow: (() -> Void)?
    private let bar: MenuBarController
    private let accessibility: AccessibilityAccess
    private let preferenceStore: GlintPreferenceStore
    private let loginItems = LoginItemController()
    private var activationObserver: NSObjectProtocol?
    private var pendingMove: Task<Void, Never>?
    private var layoutVersion: UInt64 = 0
    private var settlingUntil = Date.distantPast
    private var scheduledRefresh: DispatchWorkItem?
    private var hideAfterInitialRefresh = false
    private var isShuttingDown = false
    /**
     * 隔离配置恢复与用户修改，避免属性包装器在初始化赋值时触发磁盘保存。
     * 恢复结束后才启用正常保存，读取失败时仍由存储层保护原文件。
     */
    private var isRestoringPreferences = true

    /**
     * 组合明确注入的存储与系统适配器，载入偏好并连接运行事件。
     * 载入期间不保存偏好；未安装副本先显示安装设置，已有配置只在受支持系统恢复管理。
     */
    init(
        preferenceStore: GlintPreferenceStore,
        accessibility: AccessibilityAccess,
        bar: MenuBarController,
        compatibility: MacOSCompatibility = MacOSCompatibility(
            majorVersion: ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        )
    ) {
        self.preferenceStore = preferenceStore
        self.accessibility = accessibility
        self.bar = bar
        self.compatibility = compatibility
        trusted = accessibility.isTrusted

        do {
            preferences = try preferenceStore.load()
        } catch {
            notice = error.localizedDescription
        }
        isRestoringPreferences = false
        connectController()
        accessibility.observeChanges { [weak self] allowed in
            self?.authorizationDidChange(allowed)
        }
        activationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshStartupSettings()
            self?.refresh()
        }
        refreshStartupSettings()
        if !installedInApplications { page = .preferences }
        applyPreferences()
        refresh()
        if preferences.enabledOnLaunch && compatibility.canManageMenuBar {
            DispatchQueue.main.async { [weak self] in self?.enable() }
        }
    }

    /**
     * 将菜单栏交互转换为模型更新，控制器不持有可写模型。
     * 尺寸变化只安排一次稳定后的扫描，窗口命令由应用生命周期入口执行。
     */
    private func connectController() {
        bar.onChange = { [weak self] value in
            guard let self = self else { return }
            self.expanded = value
            self.layoutVersion &+= 1
            self.settlingUntil = Date().addingTimeInterval(0.35)
            self.scheduleRefresh()
        }
        bar.onSettings = { [weak self] in self?.showWindow?() }
        bar.onPause = { [weak self] in self?.pause() }
        bar.onQuit = { NSApp.terminate(nil) }
        bar.onShortcutChange = { [weak self] value in self?.shortcutAvailable = value }
    }

    /**
     * 在用户修改系统授权后更新可用操作，并重新识别实际菜单栏位置。
     * 原先隐藏的布局先临时显示，等真实快照确认后再应用隐藏设置。
     */
    private func authorizationDidChange(_ allowed: Bool) {
        trusted = allowed
        if enabled && !expanded {
            hideAfterInitialRefresh = true
            bar.setExpanded(true)
        } else {
            refresh()
        }
    }

    var filteredItems: [MenuItemSnapshot] {
        items.filter { item in
            (filter == nil || filter == item.visibility)
                && (query.isEmpty || (item.appName + " " + item.title).localizedCaseInsensitiveContains(query))
        }
    }

    /**
     * 在支持的系统上启用折叠管理，只创建本应用的控制项。
     * 系统不兼容时保持暂停，不覆盖用户原有启用偏好，也不运行失效的隐藏机制。
     */
    func enable() {
        guard compatibility.canManageMenuBar else {
            notice = compatibility.unavailableReason
            return
        }
        guard !enabled else { return }
        enabled = true
        hideAfterInitialRefresh = preferences.startCollapsed && trusted
        bar.start(collapsed: false)
        preferences.enabledOnLaunch = true
    }

    /**
     * 暂停本应用的菜单栏管理并显露其他图标。
     * 不清除显示偏好，重新启用时仍能识别之前保存的显示设置。
     */
    func pause() {
        guard movingID == nil else { return }
        layoutVersion &+= 1
        hideAfterInitialRefresh = false
        bar.stop()
        enabled = false
        expanded = false
        preferences.enabledOnLaunch = false
        refresh()
    }

    /**
     * 从设置窗口切换隐藏图标的实际可见性。
     * 尚未启用时先完成启用，避免按钮看似可点却没有响应。
     */
    func toggleExpansion() {
        if !enabled {
            enable()
            return
        }
        hideAfterInitialRefresh = false
        bar.toggle()
    }

    /**
     * 刷新图标快照，只在已授权且全部显示时按实际位置重新识别设置。
     * 隐藏时保留已确认的隐藏项；不支持的系统不扫描或推断图标管理状态。
     */
    func refresh() {
        guard compatibility.canManageMenuBar else { return }
        guard !isShuttingDown, !refreshing, movingID == nil else { return }
        if Date() < settlingUntil {
            scheduleRefresh()
            return
        }
        refreshing = true
        let version = layoutVersion
        let readPositions = enabled && expanded && trusted
        let boundary = readPositions ? bar.boundary() : nil
        let screen = bar.screenBounds()
        let previous = items
        let known = Dictionary(uniqueKeysWithValues: previous.map { ($0.id, $0.visibility) })
        let assignments = preferences.assignments.merging(known) { _, observed in observed }
        let retainHidden = enabled && !readPositions
        Task { @MainActor [weak self] in
            let result = await Task.detached { MenuCatalog.scan(boundary: boundary, assignments: assignments, screenBounds: screen) }.value
            guard let self = self else { return }
            self.refreshing = false
            guard !self.isShuttingDown else { return }
            guard version == self.layoutVersion else {
                self.scheduleRefresh()
                return
            }
            let found = Set(result.map(\.id))
            let retained = retainHidden ? previous.filter { item in
                item.visibility == .hidden && !found.contains(item.id)
                    && NSRunningApplication(processIdentifier: item.processID)?.isTerminated == false
            } : []
            self.items = (result + retained).sorted { $0.frame.midX > $1.frame.midX }
            if self.hideAfterInitialRefresh && self.enabled && self.movingID == nil {
                self.hideAfterInitialRefresh = false
                self.bar.setExpanded(false)
            }
        }
    }

    /**
     * 合并菜单栏尺寸变化引起的刷新请求。
     * 延迟只用于等待 AppKit 重排，不延迟展开、收起按钮本身的响应。
     */
    private func scheduleRefresh() {
        guard !isShuttingDown else { return }
        scheduledRefresh?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.refresh() }
        scheduledRefresh = work
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0.05, settlingUntil.timeIntervalSinceNow), execute: work)
    }

    /**
     * 将一个图标切换为显示或隐藏，并验证真实菜单栏位置。
     * 需要受支持的系统与辅助功能权限；验证成功才保存，结束后恢复统一隐藏状态。
     */
    func setVisibility(_ id: String, to visibility: ItemVisibility) {
        guard compatibility.canManageMenuBar else {
            notice = compatibility.unavailableReason
            return
        }
        guard trusted else {
            notice = "请先允许辅助功能权限，才能使用显示开关。"
            return
        }
        guard movingID == nil, let original = items.first(where: { $0.id == id }), original.isMovable else { return }
        guard original.visibility != visibility else { return }
        if !enabled { enable() }
        hideAfterInitialRefresh = false
        movingID = id
        pendingMove = Task { @MainActor [weak self] in
            guard let self = self else { return }
            var restoreExpanded = self.bar.beginEditing()
            defer {
                self.bar.endEditing(restoreExpanded: restoreExpanded)
                self.movingID = nil
                self.pendingMove = nil
                self.scheduleRefresh()
            }
            do {
                try await Task.sleep(nanoseconds: 350_000_000)
                guard let target = self.bar.destination(for: visibility) else {
                    throw ItemMoveError.unavailable
                }
                let verified = try await MenuItemPlacement.apply(
                    itemID: original.id,
                    visibility: visibility,
                    destination: target,
                    screenBounds: self.bar.screenBounds(),
                    readBoundary: { [bar = self.bar] in bar.boundary() }
                )
                self.preferences.assignments[original.id] = visibility
                self.items = verified
                restoreExpanded = false
            } catch is CancellationError {
                // 正常退出取消当前事务，保持已保存设置，不弹出操作失败提示。
            } catch {
                self.notice = error.localizedDescription
            }
        }
    }

    /**
     * 打开辅助功能设置，由用户决定是否授权。
     * 不自动勾选权限，也不请求屏幕录制、摄像头或麦克风。
     */
    func openAccessibilitySettings() {
        accessibility.openSettings()
    }

    /**
     * 从系统重新读取安装位置和登录项状态，启动及切回窗口时触发。
     * 系统状态改变时清理过期的设置错误，不自动恢复被用户关闭的登录项。
     */
    func refreshStartupSettings() {
        installedInApplications = InstallationLocation.isInstalled(
            applicationURL: Bundle.main.bundleURL,
            applicationDirectories: FileManager.default.urls(for: .applicationDirectory, in: [.localDomainMask, .userDomainMask])
        )
        let state = loginItems.state
        if state != loginItemState { startupError = nil }
        loginItemState = state
    }

    /**
     * 根据明确的开关操作注册或移除登录启动，失败后仍重新核对真实状态。
     * 先要求将应用放入应用程序目录，避免注册下载目录或只读安装镜像中的副本。
     */
    func setLaunchAtLogin(_ value: Bool) {
        refreshStartupSettings()
        startupError = nil
        guard !value || installedInApplications else {
            startupError = "请先将 Glint 拖入“应用程序”，从那里重新打开后再开启登录启动。"
            return
        }
        defer { refreshStartupSettings() }
        do {
            try loginItems.setEnabled(value)
        } catch {
            startupError = "登录启动设置未完成：\(error.localizedDescription)"
        }
    }

    /**
     * 打开系统登录项页面，让用户批准等待中的请求或查看实际登记。
     * 返回 Glint 时由激活事件刷新状态，不轮询或覆盖系统选择。
     */
    func openLoginItemsSettings() {
        loginItems.openSettings()
    }

    /**
     * 在访达选中当前运行的 Glint，帮助从安装镜像或下载目录完成拖放安装。
     * 只显示文件，不复制、覆盖或删除任何已有应用。
     */
    func revealApplication() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }

    /**
     * 打开系统应用程序目录，作为安装和重新打开 Glint 的明确入口。
     * 不启动安装镜像中的副本，也不改变用户已有的应用文件。
     */
    func openApplicationsFolder() {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications", isDirectory: true))
    }

    /**
     * 在正常退出前取消移动并释放菜单栏资源。
     * 清理期间先恢复其他图标的可见空间，不删除用户偏好。
     */
    func shutdown() {
        isShuttingDown = true
        layoutVersion &+= 1
        pendingMove?.cancel()
        scheduledRefresh?.cancel()
        accessibility.stopObserving()
        if let observer = activationObserver { NotificationCenter.default.removeObserver(observer) }
        bar.stop()
    }

    /**
     * 把显示偏好同步给运行控制器。
     * 外观只作用于本应用窗口，不修改系统或其他应用的主题。
     */
    private func applyPreferences() {
        bar.autoHideDelay = preferences.autoHideDelay
        bar.revealOnHover = preferences.revealOnHover
        switch preferences.appearance {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        default: NSApp.appearance = nil
        }
    }

    /**
     * 原子保存本机偏好。
     * 无法读取的旧文件不会被自动覆盖；保存失败会在界面中明确提示。
     */
    private func savePreferences() {
        do {
            try preferenceStore.save(preferences)
        } catch {
            notice = "偏好尚未保存：\(error.localizedDescription)"
        }
    }

}
