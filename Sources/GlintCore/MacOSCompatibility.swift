import Foundation

/**
 * 明确本版本菜单栏控制的系统范围，架构兼容与隐藏机制兼容分别判断。
 * macOS 27 更换了菜单栏机制，适配前保持功能关闭，不回退到已知失效的宽度方案。
 */
public struct MacOSCompatibility: Equatable {
    public let majorVersion: Int

    /**
     * 根据实际系统主版本建立能力快照，也供边界测试传入固定版本。
     * 不读取或修改系统设置，不将未来系统自动当作已支持版本。
     */
    public init(majorVersion: Int) {
        self.majorVersion = majorVersion
    }

    /**
     * 允许 macOS 15 至 26 使用当前菜单栏控制路径。
     * 安装最低版本仍由应用元数据和编译目标约束，此处负责运行时功能保护。
     */
    public var canManageMenuBar: Bool {
        (15..<27).contains(majorVersion)
    }

    /**
     * 为不支持的系统提供实际原因，窗口与命令入口使用同一文案。
     * 提示只说明本版本能力，不引导用户授予无法解决版本问题的系统权限。
     */
    public var unavailableReason: String? {
        guard !canManageMenuBar else { return nil }
        if majorVersion < 15 {
            return "Glint 需要 macOS 15 或更新版本。当前系统不支持本版本的菜单栏管理。"
        }
        return "当前 macOS \(majorVersion) 暂不支持图标管理。系统菜单栏机制已变化，Glint 尚未完成适配，因此不会启用隐藏或移动图标。"
    }
}
