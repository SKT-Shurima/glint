import AppKit
import GlintCore

/**
 * 保存 WindowServer 返回的单个菜单栏窗口，不把 AppKit 的离屏副本当作当前显示位置。
 * 窗口编号只用于本次匹配，持久身份仍由应用和辅助功能标识决定。
 */
struct MenuBarWindow {
    let number: Int
    let processID: pid_t
    let frame: CGRect
    let isOnScreen: Bool

    /**
     * 核对窗口是否真实显示在指定屏幕的菜单栏区域。
     * 同时检查系统可见标记和坐标，避免外接屏的离屏副本通过宽松纵坐标判断。
     */
    func isVisible(on screen: CGRect) -> Bool {
        MenuBarGeometry.isVisibleFrame(frame, on: screen, isOnScreen: isOnScreen)
    }
}

/**
 * 只读获取菜单栏窗口元数据，供控制项定位和外部图标扫描使用同一坐标来源。
 * 不读取窗口图片或内容，不请求屏幕录制权限。
 */
enum MenuBarWindows {
    /**
     * 获取状态栏层的有效窗口快照，同时保留离屏记录用于识别所属进程。
     * 真正的交互目标必须再通过 isVisible 核对，不能只凭窗口存在就发送鼠标事件。
     */
    static func snapshot() -> [MenuBarWindow] {
        let entries = CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as? [[String: Any]] ?? []
        return entries.compactMap { entry in
            guard entry[kCGWindowLayer as String] as? Int == Int(NSWindow.Level.statusBar.rawValue),
                  let processID = entry[kCGWindowOwnerPID as String] as? Int,
                  let number = entry[kCGWindowNumber as String] as? Int,
                  let bounds = entry[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds),
                  frame.height >= 14, frame.height <= 64, frame.width >= 6 else { return nil }
            return MenuBarWindow(number: number, processID: pid_t(processID), frame: frame,
                isOnScreen: entry[kCGWindowIsOnscreen as String] as? Bool ?? false)
        }
    }

    /**
     * 为本应用的控制项查找真实可见的窗口副本，优先使用主屏，缺少时才选其他可见屏幕。
     * 以原窗口编号优先匹配，同屏副本再按宽度识别；不会使用不可见的原始 NSWindow。
     */
    static func visibleControl(
        number: Int,
        width: CGFloat,
        windows: [MenuBarWindow],
        screens: [CGRect]
    ) -> (window: MenuBarWindow, screen: CGRect)? {
        for screen in screens {
            let matches = windows.filter { $0.isVisible(on: screen) && abs($0.frame.width - width) < 2 }
            if let original = matches.first(where: { $0.number == number }) {
                return (original, screen)
            }
            if matches.count == 1, let replica = matches.first {
                return (replica, screen)
            }
        }
        return nil
    }
}
