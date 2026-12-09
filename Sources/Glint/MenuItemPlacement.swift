import AppKit
import GlintCore

/**
 * 执行一次图标移动并验证结果，模型继续拥有可写偏好和列表状态。
 * 只接收目标、身份、显示器快照和边界查询，不接收整个模型或控制器。
 */
enum MenuItemPlacement {
    /**
     * 在菜单栏已展开且布局稳定后移动指定图标，返回验证成功的最新快照。
     * 不保存偏好；位置读取失败与屏幕外坐标分别报告，由调用方恢复临时展开状态。
     * 诊断仅记录本次移动的坐标和失败阶段，不读取或记录外部窗口内容。
     */
    @MainActor static func apply(
        itemID: String,
        visibility: ItemVisibility,
        destination: CGPoint,
        screenBounds: CGRect,
        readBoundary: () -> VisibilityBoundary?
    ) async throws -> [MenuItemSnapshot] {
        guard let initialBoundary = readBoundary() else {
            throw ItemMoveError.unavailable
        }
        let initial = await scan(boundary: initialBoundary, screenBounds: screenBounds)
        try Task.checkCancellation()
        guard let source = initial.first(where: { $0.id == itemID }), source.isMovable else {
            NSLog("Glint placement source unavailable, snapshot count=%ld", initial.count)
            throw ItemMoveError.unreadable
        }

        NSLog("Glint placement source=%@ destination=%@ screen=%@",
            NSStringFromRect(source.frame), NSStringFromPoint(destination), NSStringFromRect(screenBounds))

        try await MenuItemMover.move(
            from: CGPoint(x: source.frame.midX, y: source.frame.midY),
            to: destination
        )
        try await Task.sleep(nanoseconds: 350_000_000)
        guard let currentBoundary = readBoundary() else {
            throw ItemMoveError.unavailable
        }
        let verified = await scan(boundary: currentBoundary, screenBounds: screenBounds)
        try Task.checkCancellation()
        guard let moved = verified.first(where: { $0.id == itemID }), moved.visibility == visibility else {
            throw ItemMoveError.unverified
        }
        return verified
    }

    /**
     * 将只读辅助功能扫描放在后台执行，避免外部应用响应慢时阻塞窗口。
     * 每次只传不可变的边界和显示器快照，不共享模型中的可写集合。
     */
    private static func scan(boundary: VisibilityBoundary, screenBounds: CGRect) async -> [MenuItemSnapshot] {
        await Task.detached {
            MenuCatalog.scan(boundary: boundary, assignments: [:], screenBounds: screenBounds)
        }.value
    }
}
