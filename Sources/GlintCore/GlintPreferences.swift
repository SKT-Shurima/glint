import Foundation

/**
 * 保存本机偏好与用户明确设置的图标归属。
 * 不保存窗口内容、屏幕截图或账户信息；新应用默认不接管菜单栏、不注册自启动。
 */
public struct GlintPreferences: Codable, Equatable {
    /**
     * 定义当前可写格式，解码兼容迁移和存储保护使用同一版本边界。
     */
    public static let currentSchemaVersion = 2

    /**
     * 标识当前偏好格式，读取较新格式时保留原文件。
     */
    public var schemaVersion = Self.currentSchemaVersion
    /**
     * 鼠标离开且菜单关闭后等待的秒数；零表示始终由用户手动收起。
     */
    public var autoHideDelay: Double = 0
    /**
     * 是否允许在控制按钮上悬停展开，首次运行默认关闭。
     */
    public var revealOnHover = false
    /**
     * 启动管理后是否从收起状态开始，不影响当前已经展开的布局。
     */
    public var startCollapsed = true
    /**
     * 记录用户是否启用了菜单栏管理，正常退出后再次打开会恢复管理。
     * 暂停会关闭此设置；本字段不负责注册系统自启动。
     */
    public var enabledOnLaunch = false
    /**
     * 本应用窗口的主题，可选跟随系统、浅色或深色。
     */
    public var appearance = "system"
    /**
     * 用户确认且已验证移动成功的图标归属，不以临时窗口编号作为键。
     */
    public var assignments: [String: ItemVisibility] = [:]

    /**
     * 创建保守的首次运行配置。
     * 保存后的配置可通过 Codable 重新载入，未知版本由持久化层保留并报告。
     */
    public init() {}

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, autoHideDelay, revealOnHover, startCollapsed, enabledOnLaunch, appearance, assignments
    }

    /**
     * 为旧版本尚未保存的新偏好补齐默认值。
     * 缺失字段不会导致整份布局丢失，已有字段类型错误仍明确交给上层报告。
     */
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let savedVersion = try values.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        schemaVersion = savedVersion == 1 ? Self.currentSchemaVersion : savedVersion
        autoHideDelay = try values.decodeIfPresent(Double.self, forKey: .autoHideDelay) ?? 0
        revealOnHover = try values.decodeIfPresent(Bool.self, forKey: .revealOnHover) ?? false
        startCollapsed = try values.decodeIfPresent(Bool.self, forKey: .startCollapsed) ?? true
        enabledOnLaunch = try values.decodeIfPresent(Bool.self, forKey: .enabledOnLaunch) ?? false
        appearance = try values.decodeIfPresent(String.self, forKey: .appearance) ?? "system"
        assignments = try values.decodeIfPresent([String: ItemVisibility].self, forKey: .assignments) ?? [:]
    }

    /**
     * 将损坏或越界的偏好归一化为可运行配置。
     * 自动收起时间限制为关闭或 2～60 秒，避免负值造成持续折叠。
     */
    public mutating func normalize() {
        if !autoHideDelay.isFinite || autoHideDelay < 0 { autoHideDelay = 0 }
        if autoHideDelay > 0 { autoHideDelay = min(60, max(2, autoHideDelay)) }
        if !["system", "light", "dark"].contains(appearance) { appearance = "system" }
    }
}
