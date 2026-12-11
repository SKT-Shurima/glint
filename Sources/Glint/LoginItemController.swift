import ServiceManagement

/**
 * 区分登录启动请求、实际启用和系统无法找到应用的状态。
 * 等待允许时保留已提交的请求，但用独立文案说明它还不能自动启动。
 */
enum LoginItemState {
    case notRegistered
    case enabled
    case requiresApproval
    case unavailable

    /**
     * 让已提交但待批准的请求仍能通过关闭开关撤销。
     * 此值表示注册意图，实际运行能力由 enabled 状态和说明文字共同表达。
     */
    var isRegistered: Bool { self == .enabled || self == .requiresApproval }

    /**
     * 用明确的状态词区分已生效与待批准，不只依靠开关颜色表达结果。
     */
    var title: String {
        switch self {
        case .notRegistered: return "未开启"
        case .enabled: return "已开启"
        case .requiresApproval: return "等待系统允许"
        case .unavailable: return "系统未找到登录项"
        }
    }

    /**
     * 说明当前状态对下次登录的实际影响，并给出所需的下一步操作。
     */
    var detail: String {
        switch self {
        case .notRegistered: return "开启后，下次登录 macOS 时自动运行 Glint。"
        case .enabled: return "已登记到系统登录项，下次登录 macOS 时自动运行。"
        case .requiresApproval: return "请求已提交，请在系统设置中允许 Glint，返回后会自动更新状态。"
        case .unavailable: return "请从“应用程序”中的 Glint 重新打开，再设置登录启动。"
        }
    }
}

/**
 * 封装 Glint 主应用的系统登录项操作，不写入自建启动脚本或额外后台服务。
 * 状态始终重新读取系统；用户从系统设置取消允许时不自动重新注册。
 */
final class LoginItemController {
    /**
     * 读取当前系统记录并转为界面状态；未知返回值按不可用处理。
     * 不缓存结果，确保从系统设置返回后能发现外部修改。
     */
    var state: LoginItemState {
        switch SMAppService.mainApp.status {
        case .notRegistered: return .notRegistered
        case .enabled: return .enabled
        case .requiresApproval: return .requiresApproval
        case .notFound: return .unavailable
        @unknown default: return .unavailable
        }
    }

    /**
     * 根据用户明确操作注册或撤销登录启动，重复选择不重复调用系统接口。
     * 系统拒绝或签名错误直接抛给界面，不把请求失败显示成已启用。
     */
    func setEnabled(_ enabled: Bool) throws {
        if enabled && !state.isRegistered {
            try SMAppService.mainApp.register()
        } else if !enabled && state.isRegistered {
            try SMAppService.mainApp.unregister()
        }
    }

    /**
     * 从明确的界面操作进入系统登录项页面，允许与否仍由用户决定。
     * 不替用户改变其他应用的登录项，也不修改系统安全设置。
     */
    func openSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
