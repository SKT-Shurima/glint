import Foundation

/**
 * 读写 Glint 自己的偏好，持久化规则不依赖窗口或可写模型。
 * 每次保存前重新核对文件，损坏数据和较新格式均保持原样，不自动回退覆盖。
 */
public final class GlintPreferenceStore {
    private let fileURL: URL
    private var canWrite = false

    /**
     * 绑定唯一的偏好文件，构造时不创建目录或读写数据。
     * 生产环境传入应用支持目录，测试传入独立临时目录，存储层不自行选择其他路径。
     */
    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /**
     * 载入并归一化当前支持的偏好，文件不存在时返回首次运行配置。
     * 只有成功读取或确认文件不存在后才允许保存；其他读取失败均保护原文件。
     */
    public func load() throws -> GlintPreferences {
        canWrite = false
        guard let data = try readExistingFile() else {
            canWrite = true
            return GlintPreferences()
        }

        var preferences = try decodeSupportedPreferences(data)
        preferences.normalize()
        canWrite = true
        return preferences
    }

    /**
     * 将已支持的偏好原子写入绑定文件。
     * 保存前重新验证磁盘内容，防止运行期间被替换的损坏文件或未来格式遭到覆盖。
     */
    public func save(_ preferences: GlintPreferences) throws {
        guard canWrite else {
            throw PreferenceStoreError.protectedFile
        }
        guard preferences.schemaVersion == GlintPreferences.currentSchemaVersion else {
            throw PreferenceStoreError.unsupportedVersion
        }
        if let existing = try readExistingFile() {
            _ = try decodeSupportedPreferences(existing)
        }

        var normalized = preferences
        normalized.normalize()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(normalized)
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: fileURL, options: .atomic)
    }

    /**
     * 仅将文件不存在视为首次运行，权限拒绝和其他 I/O 错误继续向调用方报告。
     * 不用文件存在性预检查替代读取，避免检查与读取之间的竞态掩盖真实错误。
     */
    private func readExistingFile() throws -> Data? {
        do {
            return try Data(contentsOf: fileURL)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        }
    }

    /**
     * 接纳兼容迁移后的当前格式，拒绝不可识别或损坏的偏好。
     * 错误文案交代原文件被保留，调用方可继续使用内存默认值而不覆盖磁盘。
     */
    private func decodeSupportedPreferences(_ data: Data) throws -> GlintPreferences {
        let preferences: GlintPreferences
        do {
            preferences = try JSONDecoder().decode(GlintPreferences.self, from: data)
        } catch {
            throw PreferenceStoreError.invalidFile
        }
        guard preferences.schemaVersion == GlintPreferences.currentSchemaVersion else {
            throw PreferenceStoreError.unsupportedVersion
        }
        return preferences
    }
}

/**
 * 描述需要保留原文件的持久化失败，不把读取问题当成重置授权。
 */
private enum PreferenceStoreError: LocalizedError {
    case protectedFile
    case invalidFile
    case unsupportedVersion

    var errorDescription: String? {
        switch self {
        case .protectedFile:
            return "原偏好尚未成功读取，已保留原文件，本次设置仅在内存中生效。"
        case .invalidFile:
            return "偏好文件无法识别，已保留原文件，本次先使用内存设置。"
        case .unsupportedVersion:
            return "偏好来自不支持的版本，已保留原文件，请使用匹配的 Glint 版本。"
        }
    }
}
