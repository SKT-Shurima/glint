import AppKit
import SwiftUI
import GlintCore

/**
 * 管理原生窗口与应用生命周期。
 * 从访达再次打开应用时总能找回设置窗口，关闭窗口不会退出菜单栏服务。
 */
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var model: AppModel!
    private var window: NSWindow!

    /**
     * 在系统完成启动后创建设置窗口。
     * 显示管理入口，并由模型恢复用户上次保存的启用状态；不会自动申请权限。
     */
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let preferencesURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Glint/preferences.json")
        model = AppModel(
            preferenceStore: GlintPreferenceStore(fileURL: preferencesURL),
            accessibility: AccessibilityAccess(),
            bar: MenuBarController()
        )
        model.showWindow = { [weak self] in self?.showWindow() }
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1120, height: 800),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = "Glint"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.minSize = NSSize(width: 1000, height: 700)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = NSHostingView(rootView: GlintRootView().environmentObject(model))
        window.setFrameAutosaveName("Glint.MintWorkspaceWindow")
        window.center()
        buildMenu()
        showWindow()
    }

    /**
     * 把设置窗口置前并激活应用。
     * 菜单栏工具默认不占用程序坞，仍可通过访达重新打开此窗口。
     */
    private func showWindow() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        model.refresh()
    }

    /**
     * 响应访达或启动器再次打开应用。
     * 即使窗口已关闭，也不会启动第二套菜单栏控制器。
     */
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return true
    }

    /**
     * 在正常退出前恢复菜单栏空间。
     * 移除事件监听和快捷键，避免退出后留下不可见分界线。
     */
    func applicationWillTerminate(_ notification: Notification) { model?.shutdown() }

    /**
     * 保持关闭窗口后的后台服务。
     * 用户可通过菜单栏的“退出 Glint”明确结束应用。
     */
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /**
     * 提供符合 macOS 习惯的应用菜单和编辑快捷键。
     * 搜索框可正常使用复制、粘贴与全选，不拦截其他应用的键盘输入。
     */
    private func buildMenu() {
        let menu = NSMenu()
        let applicationItem = NSMenuItem()
        let applicationMenu = NSMenu(title: "Glint")
        applicationMenu.addItem(withTitle: "打开 Glint…", action: #selector(reopenWindow), keyEquivalent: ",").target = self
        applicationMenu.addItem(.separator())
        applicationMenu.addItem(withTitle: "退出 Glint", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        applicationItem.submenu = applicationMenu
        menu.addItem(applicationItem)
        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "编辑")
        for (title, action, key) in [("撤销", "undo:", "z"), ("剪切", "cut:", "x"), ("拷贝", "copy:", "c"), ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a")] {
            editMenu.addItem(withTitle: title, action: Selector(action), keyEquivalent: key)
        }
        editItem.submenu = editMenu
        menu.addItem(editItem)
        NSApp.mainMenu = menu
    }

    /**
     * 将原生应用菜单的设置命令转给窗口入口。
     * 目标方法显式暴露给 AppKit 的选择器分发。
     */
    @objc private func reopenWindow() { showWindow() }

}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.run()
