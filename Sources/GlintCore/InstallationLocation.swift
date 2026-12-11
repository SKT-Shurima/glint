import Foundation

/**
 * 判断 Glint 是否已经放入当前用户可用的应用程序目录。
 * 按实际路径分段比较并解析符号链接，避免把安装镜像或相似目录名当作已安装。
 */
public enum InstallationLocation {
    /**
     * 供启动设置检查当前应用包的位置，不移动文件，也不修改系统登录项。
     * 应用目录由调用方提供；其他用户的目录、目录本身和指向外部的链接均不算安装。
     */
    public static func isInstalled(applicationURL: URL, applicationDirectories: [URL]) -> Bool {
        let application = applicationURL.resolvingSymlinksInPath().standardizedFileURL.pathComponents
        return applicationDirectories.contains { directory in
            let root = directory.resolvingSymlinksInPath().standardizedFileURL.pathComponents
            return application.count > root.count && application.starts(with: root)
        }
    }
}
