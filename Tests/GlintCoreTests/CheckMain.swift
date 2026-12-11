import Foundation

/**
 * 在没有完整 Xcode 的本机执行与 XCTest 相同的测试用例。
 * 任意断言失败或编码抛错都会返回失败状态，不输出未经执行的通过结果。
 */
@main
struct CommandLineChecks {
    /**
     * 逐项执行布局、手动交互和持久化边界检查。
     * 每项使用明确的场景名称，最后输出真实完成的数量。
     */
    static func main() throws {
        let suite = LayoutPolicyTests()
        let storage = GlintPreferenceStoreTests()
        let compatibility = MacOSCompatibilityTests()
        let geometry = MenuBarGeometryTests()
        let installation = InstallationLocationTests()
        let checks: [(String, () throws -> Void)] = [
            ("旧偏好补齐新字段并保留图标归属", suite.testOlderPreferencesReceiveNewDefaultsWithoutLosingAssignments),
            ("超宽屏与异常尺寸不会超出原生状态项上限", suite.testUltraWideAndInvalidScreensCannotExceedAppKitLengthLimit),
            ("仅暴露显示与隐藏两种状态", suite.testOnlyVisibleAndHiddenStatesAreExposed),
            ("单一边界区分显示与隐藏", suite.testSingleBoundarySeparatesVisibleAndHiddenItems),
            ("旧隐藏设置合并且保留用户选择", suite.testLegacyHiddenStatesMergeWithoutLosingUserChoices),
            ("未来偏好版本仍可被识别并保护", suite.testFuturePreferenceVersionRemainsDetectable),
            ("无效坐标不能保存为成功布局", suite.testInvalidCoordinatesCannotBeSavedAsSuccessfulLayout),
            ("默认仅由用户手动切换", suite.testDefaultInteractionStaysManualUntilUserChangesIt),
            ("手动模式不会自行收起", suite.testManualModeNeverAutoCollapsesEvenAfterLongIdle),
            ("自动收起遵守设定时长", suite.testAutoHideWaitsUntilConfiguredDelay),
            ("菜单打开、鼠标停留、整理均阻止收起", suite.testOpenMenuAndEditingIndependentlyPreventAutoHide),
            ("时钟回拨和无效时间不触发收起", suite.testClockRollbackAndInvalidTimesCannotTriggerAutoHide),
            ("保存后仍保留图标归属", suite.testPreferenceRoundTripPreservesSavedAssignments),
            ("损坏偏好恢复到手动模式", suite.testInvalidPreferencesFallBackToPredictableManualMode),
            ("持久身份不依赖窗口编号且避免分隔符碰撞", suite.testPersistentIdentitySurvivesWindowNumberChangesAndEscapesSeparators),
            ("首次偏好可保存并重新载入", storage.testMissingFileStartsWithDefaultsAndCanBeSaved),
            ("损坏偏好读取和保存失败均保留原文件", storage.testCorruptFileIsPreservedAfterLoadAndSaveFailures),
            ("较新格式的偏好不会被覆盖", storage.testFutureVersionIsPreservedAfterLoadAndSaveFailures),
            ("运行期间被替换的偏好不会被旧快照覆盖", storage.testReplacedFileCannotBeOverwrittenWithAnEarlierSnapshot),
            ("旧偏好迁移保留隐藏项并规范保存值", storage.testLegacyPreferencesMigrateWithoutLosingHiddenAssignments),
            ("macOS 15 和 26 允许菜单栏管理", compatibility.testMacOS15And26AllowMenuBarManagement),
            ("较旧系统和未适配的新系统禁止启用管理", compatibility.testOlderAndNewerSystemsCannotEnableManagement),
            ("不支持的系统给出版本说明而非误导授权", compatibility.testUnsupportedSystemExplainsVersionRatherThanRequestingPermissions),
            ("刘海屏使用实际可见窗口位置", geometry.testVisibleNotchedScreenUsesTheActualWindowFrame),
            ("外接屏离屏副本不能成为拖放目标", geometry.testOffscreenReplicasAndWrongVerticalCoordinatesCannotBeUsed),
            ("无效坐标不能用于拖放", geometry.testInvalidCoordinatesCannotBecomeDragDestinations),
            ("系统及当前用户的应用程序目录可用", installation.testSystemAndCurrentUserApplicationsAreAccepted),
            ("相似目录名及目录本身不算安装", installation.testSimilarDirectoryNamesAndTheRootItselfAreRejected),
            ("下载、磁盘镜像及其他用户目录不能注册启动", installation.testDownloadsDiskImagesAndOtherUsersAreRejected),
            ("规范化路径不能越出应用程序目录", installation.testNormalizedPathsCannotEscapeTheApplicationsDirectory),
            ("指向外部应用的符号链接不算安装", installation.testSymbolicLinksToAnExternalAppAreRejected)
        ]
        for (name, run) in checks { try run(); print("PASS \(name)") }
        print("\(checks.count) 项检查通过")
    }
}
