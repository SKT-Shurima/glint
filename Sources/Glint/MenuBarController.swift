import AppKit
import GlintCore

/**
 * 管理本应用的控制按钮和唯一的显示边界。
 * 折叠只改变本应用占用的菜单栏宽度，退出时释放全部项目，使其他图标重新显露。
 */
final class MenuBarController: NSObject {
    var onChange: ((Bool) -> Void)?
    var onSettings: (() -> Void)?
    var onPause: (() -> Void)?
    var onQuit: (() -> Void)?
    var onShortcutChange: ((Bool) -> Void)?
    private var control: NSStatusItem?
    private var fold: NSStatusItem?
    private let shortcut = MenuBarShortcut()
    private var timer: Timer?
    private var hoverWork: DispatchWorkItem?
    private var lastActivity = Date()
    private(set) var isExpanded = false
    private(set) var isEditing = false
    var autoHideDelay: Double = 0
    var revealOnHover = false

    /**
     * 创建状态项并注册固定的系统快捷键。
     * 不支持的系统不创建状态项或注册快捷键；重复启用也不会重复注册监听。
     */
    func start(collapsed: Bool) {
        let compatibility = MacOSCompatibility(majorVersion: ProcessInfo.processInfo.operatingSystemVersion.majorVersion)
        guard compatibility.canManageMenuBar else { return }
        guard control == nil else { return }
        control = makeItem(name: "Glint.Control", length: 30, action: #selector(controlClicked))
        control?.button?.image = BrandAssets.menuBar
        control?.button?.imagePosition = .imageOnly
        fold = makeItem(name: "Glint.FoldBoundary", length: 14, action: #selector(separatorClicked))
        fold?.button?.title = "│"
        fold?.button?.setAccessibilityLabel("Glint 显示与隐藏分隔线")
        setExpanded(!collapsed)
        let registered = shortcut.start { [weak self] in
            self?.toggle()
        }
        onShortcutChange?(registered)
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if self.revealOnHover && !self.isExpanded { self.observePointer() }
            self.checkAutoHide()
        }
    }

    /**
     * 退出或暂停接管，恢复其他图标的可见空间。
     * 同步注销快捷键、本地键盘监听和定时器，不改变任何其他应用的配置。
     */
    func stop() {
        hoverWork?.cancel()
        timer?.invalidate()
        timer = nil
        shortcut.stop()
        onShortcutChange?(false)
        for item in [fold, control].compactMap({ $0 }) {
            item.length = 0
            NSStatusBar.system.removeStatusItem(item)
        }
        control = nil
        fold = nil
        isEditing = false
        isExpanded = false
    }

    /**
     * 按用户操作切换隐藏图标。
     * 整理图标期间不允许收起，以免拖动目标在操作中消失。
     */
    func toggle() {
        guard !isEditing else { return }
        setExpanded(!isExpanded)
    }

    /**
     * 统一显示或隐藏用户选择的图标。
     * 状态变化通过回调同步到设置窗口，菜单栏始终显示同一个模板标志。
     */
    func setExpanded(_ expanded: Bool) {
        guard control != nil else { return }
        isExpanded = expanded
        let length = CGFloat(MenuBarSizing.foldedLength(screenWidth: Double(NSScreen.screens.map(\.frame.width).max() ?? 2048)))
        fold?.length = expanded || isEditing ? 14 : length
        control?.button?.toolTip = "Glint · 点击显示或隐藏，右键打开菜单 · ⌃⌥空格"
        control?.button?.setAccessibilityLabel(expanded ? "Glint：隐藏图标" : "Glint：显示图标")
        lastActivity = Date()
        onChange?(expanded)
    }

    /**
     * 在一次明确的图标操作前显示全部图标。
     * 返回之前的展开状态，供操作完成或失败时恢复。
     */
    func beginEditing() -> Bool {
        let previous = isExpanded
        isEditing = true
        setExpanded(true)
        return previous
    }

    /**
     * 结束布局操作并恢复用户原先的展开状态。
     * 成功和失败路径都应调用，避免操作结束后遗留临时显示状态。
     */
    func endEditing(restoreExpanded: Bool) {
        isEditing = false
        setExpanded(restoreExpanded)
    }

    /**
     * 读取显示与隐藏之间的唯一边界。
     * 窗口尚未布局或位置无效时返回空值，调用方必须停止移动。
     */
    func boundary() -> VisibilityBoundary? {
        guard let layout = visibleLayout() else { return nil }
        return VisibilityBoundary(position: layout.fold.maxX)
    }

    /**
     * 返回当前控制按钮所在显示器的 Quartz 坐标范围。
     * 从实际可见窗口确定显示器，不能相信可能指向离屏副本的 NSWindow.screen。
     */
    func screenBounds() -> CGRect {
        visibleControl()?.screen ?? CGDisplayBounds(CGMainDisplayID())
    }

    /**
     * 为图标归属计算拖放落点。
     * 全部坐标来自同一显示器上的可见窗口，纵向直接使用真实控制按钮中心。
     */
    func destination(for visibility: ItemVisibility) -> CGPoint? {
        guard let layout = visibleLayout() else { return nil }
        let x = visibility == .visible ? layout.control.maxX + 4 : layout.fold.minX - 4
        return CGPoint(x: x, y: layout.control.midY)
    }

    /**
     * 根据窗口编号和宽度识别控制按钮的可见副本，不把原始窗口的坐标直接交给拖动。
     * 优先主屏是为了稳定同一次列表刷新与移动的目标屏幕，多屏变化后重新读取快照。
     */
    private func visibleControl() -> (window: MenuBarWindow, screen: CGRect)? {
        guard let window = control?.button?.window else { return nil }
        let windows = MenuBarWindows.snapshot().filter { $0.processID == ProcessInfo.processInfo.processIdentifier }
        let main = CGDisplayBounds(CGMainDisplayID())
        let others = NSScreen.screens.compactMap { screen -> CGRect? in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
            let bounds = CGDisplayBounds(CGDirectDisplayID(number.uint32Value))
            return bounds == main ? nil : bounds
        }
        return MenuBarWindows.visibleControl(number: window.windowNumber, width: window.frame.width,
            windows: windows, screens: [main] + others)
    }

    /**
     * 在同一真实显示器上定位控制按钮与分隔线，供边界分类和拖放共用。
     * 正在收起或窗口尚未重排时返回空值，调用方等待展开完成后再读取。
     */
    private func visibleLayout() -> (control: CGRect, fold: CGRect)? {
        guard let control = visibleControl(), let window = fold?.button?.window else { return nil }
        let windows = MenuBarWindows.snapshot().filter { $0.processID == ProcessInfo.processInfo.processIdentifier }
        guard let fold = MenuBarWindows.visibleControl(number: window.windowNumber, width: window.frame.width,
            windows: windows, screens: [control.screen]) else { return nil }
        return (control.window.frame, fold.window.frame)
    }

    /**
     * 将状态栏按钮放入系统菜单栏。
     * 为每个项目指定独立的自动保存名称，重启后保留用户拖动的位置。
     */
    private func makeItem(name: String, length: CGFloat, action: Selector) -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: length)
        item.autosaveName = name
        item.button?.target = self
        item.button?.action = action
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        return item
    }

    /**
     * 响应菜单栏按钮的左右键。
     * 左键只切换折叠，右键提供设置、暂停和退出的明确入口。
     */
    @objc private func controlClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            let menu = NSMenu()
            menu.addItem(withTitle: "打开 Glint…", action: #selector(openSettings), keyEquivalent: ",").target = self
            menu.addItem(withTitle: isExpanded ? "隐藏图标" : "显示图标", action: #selector(toggleFromMenu), keyEquivalent: "").target = self
            menu.addItem(.separator())
            menu.addItem(withTitle: "暂停 Glint", action: #selector(pauseFromMenu), keyEquivalent: "").target = self
            menu.addItem(withTitle: "退出 Glint", action: #selector(quitFromMenu), keyEquivalent: "q").target = self
            control?.menu = menu
            control?.button?.performClick(nil)
            control?.menu = nil
        } else { toggle() }
    }

    /**
     * 点击分界线时打开整理界面。
     * 分界线仍支持系统原有的按住 Command 拖动操作。
     */
    @objc private func separatorClicked() {
        onSettings?()
    }

    /**
     * 从右键菜单打开窗口并保留当前折叠状态。
     * 窗口激活由应用层完成。
     */
    @objc private func openSettings() {
        onSettings?()
    }

    /**
     * 将菜单命令转发到同一折叠逻辑。
     * 整理中的防重入约束与左键一致。
     */
    @objc private func toggleFromMenu() {
        toggle()
    }

    /**
     * 请求拥有运行状态的应用模型暂停管理。
     * 不在菜单回调内直接销毁正在显示的菜单。
     */
    @objc private func pauseFromMenu() {
        DispatchQueue.main.async { [weak self] in self?.onPause?() }
    }

    /**
     * 请求应用正常退出。
     * 应用退出回调会先恢复其他图标，再结束进程。
     */
    @objc private func quitFromMenu() {
        onQuit?()
    }

    /**
     * 观察鼠标是否进入控制按钮和菜单栏。
     * 仅保留活动时间，不记录鼠标轨迹；悬停展开需用户主动开启。
     */
    private func observePointer() {
        let mouse = NSEvent.mouseLocation
        if pointerInBar(mouse) { lastActivity = Date() }
        guard revealOnHover, !isExpanded, let frame = control?.button?.window?.frame,
              frame.contains(mouse) else {
            hoverWork?.cancel()
            return
        }
        guard hoverWork == nil || hoverWork!.isCancelled else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, let rect = self.control?.button?.window?.frame,
                  rect.contains(NSEvent.mouseLocation) else { return }
            self.setExpanded(true)
            self.hoverWork = nil
        }
        hoverWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    /**
     * 判断鼠标是否仍位于任意显示器的菜单栏区域。
     * 兼容显示器纵向排列，避免只按主屏高度判断导致提前收起。
     */
    private func pointerInBar(_ point: CGPoint) -> Bool {
        NSScreen.screens.contains { screen in
            point.x >= screen.frame.minX && point.x <= screen.frame.maxX
                && point.y >= screen.frame.maxY - 40 && point.y <= screen.frame.maxY
        }
    }

    /**
     * 定时检查是否可自动收起。
     * 系统仍有弹出菜单时等待，防止用户正操作某个图标菜单时被隐藏。
     */
    private func checkAutoHide() {
        guard isExpanded, autoHideDelay > 0 else { return }
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
        let menuOpen = windows.contains { entry in
            guard let layer = entry[kCGWindowLayer as String] as? Int,
                  let bounds = entry[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds) else { return false }
            return layer == Int(NSWindow.Level.popUpMenu.rawValue) && rect.height > 30
        }
        let pointerInside = pointerInBar(NSEvent.mouseLocation)
        if pointerInside || menuOpen { lastActivity = Date() }
        if AutoHidePolicy.shouldCollapse(delay: autoHideDelay, idle: Date().timeIntervalSince(lastActivity),
            pointerInMenuBar: pointerInside, menuOpen: menuOpen, editing: isEditing) { setExpanded(false) }
    }

}
