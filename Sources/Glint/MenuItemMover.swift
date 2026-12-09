import AppKit
import ApplicationServices

/**
 * 描述图标移动的可恢复失败。
 * 所有错误都会回到界面；未验证成功的移动不会被保存为布局规则。
 */
enum ItemMoveError: LocalizedError {
    case permission, notVisible, unreadable, mouseBusy, interrupted, unavailable, unverified
    var errorDescription: String? {
        switch self {
        case .permission: return "请先在系统设置中允许 Glint 使用辅助功能，再使用图标显示开关。"
        case .notVisible: return "这个图标目前在屏幕可见范围之外。请先显示全部图标，或暂时减少其他图标后重试。"
        case .unreadable: return "暂时无法读取这个应用的菜单栏图标，请刷新后重试。显示设置没有更改。"
        case .mouseBusy: return "请先松开鼠标，再移动图标。"
        case .interrupted: return "检测到你正在使用鼠标，已停止移动。可以稍后重试。"
        case .unavailable: return "菜单栏尚未准备好。请暂停后重新启用 Glint。"
        case .unverified: return "系统没有完成这次移动，显示设置未保存。请重试或刷新图标列表。"
        }
    }
}

/**
 * 在用户明确选择归属或顺序后执行一次 Command 拖动。
 * 仅使用系统事件接口，不注入其他进程，也不读取屏幕图像。
 */
enum MenuItemMover {
    /**
     * 把已验证的可见图标中心拖动到目标位置。
     * 需要辅助功能权限；用户移动鼠标会中止操作，所有退出路径都释放鼠标按钮。
     * 坐标不在任何显示器内时只记录数值诊断并拒绝发送事件，避免拖动错误目标。
     */
    @MainActor static func move(from origin: CGPoint, to target: CGPoint) async throws {
        guard AXIsProcessTrusted(), CGPreflightPostEventAccess() else { throw ItemMoveError.permission }
        guard !CGEventSource.buttonState(.combinedSessionState, button: .left) else { throw ItemMoveError.mouseBusy }
        let displayBounds = NSScreen.screens.compactMap { screen -> CGRect? in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
            return CGDisplayBounds(CGDirectDisplayID(number.uint32Value))
        }
        guard displayBounds.contains(where: { $0.contains(origin) }),
              displayBounds.contains(where: { $0.contains(target) }) else {
            NSLog("Glint placement outside displays: source=%@ target=%@ displays=%@",
                NSStringFromPoint(origin), NSStringFromPoint(target), displayBounds.map(NSStringFromRect).joined(separator: ", "))
            throw ItemMoveError.notVisible
        }
        guard let source = CGEventSource(stateID: .hidSystemState) else { throw ItemMoveError.unavailable }
        source.localEventsSuppressionInterval = 0
        let permittedEvents: CGEventFilterMask = [.permitLocalMouseEvents, .permitLocalKeyboardEvents, .permitSystemDefinedEvents]
        source.setLocalEventsFilterDuringSuppressionState(permittedEvents, state: .eventSuppressionStateRemoteMouseDrag)
        source.setLocalEventsFilterDuringSuppressionState(permittedEvents, state: .eventSuppressionStateSuppressionInterval)
        let savedPointer = CGEvent(source: nil)?.location ?? origin
        var down = false
        var interrupted = false
        defer {
            if down { post(.leftMouseUp, at: CGEvent(source: nil)?.location ?? target, source: source) }
            if !interrupted { post(.mouseMoved, at: savedPointer, source: source) }
        }
        post(.mouseMoved, at: origin, source: source)
        try await Task.sleep(nanoseconds: 60_000_000)
        post(.leftMouseDown, at: origin, source: source)
        down = true
        try await Task.sleep(nanoseconds: 100_000_000)
        var last = origin
        let steps = max(24, Int(ceil(hypot(target.x - origin.x, target.y - origin.y) / 12)))
        for step in 1...steps {
            try Task.checkCancellation()
            if step > 2, let actual = CGEvent(source: nil)?.location,
               hypot(actual.x - last.x, actual.y - last.y) > 50 {
                interrupted = true
                throw ItemMoveError.interrupted
            }
            let fraction = CGFloat(step) / CGFloat(steps)
            let point = CGPoint(x: origin.x + (target.x - origin.x) * fraction,
                y: origin.y + (target.y - origin.y) * fraction)
            post(.leftMouseDragged, at: point, source: source)
            last = point
            try await Task.sleep(nanoseconds: 12_000_000)
        }
        post(.leftMouseUp, at: target, source: source)
        down = false
        try await Task.sleep(nanoseconds: 150_000_000)
    }

    /**
     * 创建并发送当前拖动的一个事件。
     * 按下、拖动和抬起保持 Command 标记；普通指针移动不携带修饰键。
     * 全部事件经同一队列顺序提交，指针恢复不能通过立即定位抢在抬起事件之前发生。
     */
    private static func post(_ type: CGEventType, at point: CGPoint, source: CGEventSource) {
        guard let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: .left) else { return }
        event.flags = type == .mouseMoved ? [] : .maskCommand
        if type == .leftMouseDown { event.setIntegerValueField(.mouseEventClickState, value: 1) }
        event.post(tap: .cghidEventTap)
    }
}
