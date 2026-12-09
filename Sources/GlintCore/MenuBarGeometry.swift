import Foundation
import CoreGraphics

/**
 * 校验菜单栏窗口的实际可见区域，区分可操作窗口与系统保留的离屏副本。
 * 使用 WindowServer 的 Quartz 坐标，不依赖固定屏幕尺寸或 AppKit 副本的屏幕归属。
 */
public enum MenuBarGeometry {
    /**
     * 要求系统可见标记、窗口中心和顶部菜单栏区域同时有效，单位均为点。
     * 纵向错位或标为离屏的副本即使属于同一应用，也不能成为鼠标事件目标。
     */
    public static func isVisibleFrame(_ frame: CGRect, on screen: CGRect, isOnScreen: Bool) -> Bool {
        guard isOnScreen, frame.minX.isFinite, frame.minY.isFinite,
              frame.width.isFinite, frame.height.isFinite, frame.width > 0, frame.height > 0,
              screen.width > 0, screen.height > 0 else { return false }
        return screen.contains(CGPoint(x: frame.midX, y: frame.midY))
            && frame.minY >= screen.minY - 1 && frame.maxY <= screen.minY + 80
    }
}
