import Foundation

/**
 * 描述显示与隐藏之间的唯一边界。
 * 坐标与菜单栏快照采用相同的全局水平坐标系。
 */
public struct VisibilityBoundary {
    public let position: Double

    /**
     * 接受系统实际布局产生的位置。
     * 非有限坐标保持无效，调用方不得据此移动或保存图标设置。
     */
    public init(position: Double) { self.position = position }

    public var isValid: Bool { position.isFinite }

    /**
     * 将边界左侧识别为隐藏，边界及右侧识别为显示。
     * 只在全部图标已显示、菜单栏位置稳定时用于确定用户设置。
     */
    public func visibility(at x: Double) -> ItemVisibility? {
        guard isValid, x.isFinite else { return nil }
        return x < position ? .hidden : .visible
    }
}

/**
 * 为本应用管理的图标生成不依赖临时窗口编号的持久身份。
 * 优先使用辅助功能标识，同一应用缺少标识时按稳定标签及重复序号区分。
 */
public enum ItemIdentity {
    /**
     * 编码应用、图标标识和重复序号。
     * 使用 JSON 编码保证名称中的分隔符不会使不同图标产生相同键。
     */
    public static func key(bundle: String, descriptor: String, occurrence: Int) -> String {
        let parts = [bundle, descriptor, String(occurrence)]
        return (try? JSONEncoder().encode(parts).base64EncodedString()) ?? UUID().uuidString
    }
}

/**
 * 统一自动收起的安全条件，供菜单栏定时器使用。
 * 鼠标仍在菜单栏、弹出菜单仍打开或用户正在整理时，均保持展开。
 */
public enum AutoHidePolicy {
    /**
     * 判断一次定时检查是否允许收起。
     * delay 为零表示关闭；时间回拨和无效时间均不会触发收起。
     */
    public static func shouldCollapse(
        delay: Double, idle: Double, pointerInMenuBar: Bool,
        menuOpen: Bool, editing: Bool
    ) -> Bool {
        delay > 0 && delay.isFinite && idle.isFinite && idle >= delay
            && !pointerInMenuBar && !menuOpen && !editing
    }
}

/**
 * 为折叠占位项计算系统可接受的宽度。
 * AppKit 拒绝超过一万点的状态项，必须在传入原生接口前约束外接显示器尺寸。
 */
public enum MenuBarSizing {
    /**
     * 返回足以把左侧图标推出当前显示器的安全宽度。
     * 异常屏幕尺寸回退到 4096 点，超宽屏也不会突破 AppKit 上限。
     */
    public static func foldedLength(screenWidth: Double) -> Double {
        guard screenWidth.isFinite, screenWidth > 0 else { return 4096 }
        return min(9999, max(4096, screenWidth * 2))
    }
}
