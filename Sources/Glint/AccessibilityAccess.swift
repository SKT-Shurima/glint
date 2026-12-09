import AppKit
import ApplicationServices

/**
 * 观察本应用的辅助功能授权，隔离系统权限查询和设置入口。
 * 只读检查状态，不自动请求授权，也不修改系统权限。
 */
final class AccessibilityAccess {
    private(set) var isTrusted = AXIsProcessTrusted()
    private var timer: Timer?

    /**
     * 在应用运行期间观察授权变化，只有状态发生变化时通知拥有界面状态的一方。
     * 重复观察会先注销原定时器，不保留旧回调或累积轮询任务。
     */
    func observeChanges(_ onChange: @escaping (Bool) -> Void) {
        stopObserving()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let allowed = AXIsProcessTrusted()
            guard allowed != self.isTrusted else { return }
            self.isTrusted = allowed
            onChange(allowed)
        }
    }

    /**
     * 正常退出时停止权限轮询，释放定时器持有的回调。
     * 停止不会撤销用户已有授权，也不会关闭其他应用的设置窗口。
     */
    func stopObserving() {
        timer?.invalidate()
        timer = nil
    }

    /**
     * 由明确的界面操作打开系统辅助功能设置，是否允许仍由用户决定。
     * 不自动勾选权限，也不请求屏幕录制、摄像头或麦克风。
     */
    func openSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else {
            return
        }
        NSWorkspace.shared.open(url)
    }
}
