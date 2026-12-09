#if canImport(XCTest)
import XCTest
#else
import Foundation
#endif
@testable import GlintCore

/**
 * 在临时目录验证真实偏好文件的兼容读取、原子保存和损坏保护。
 * 不访问本机正式偏好，也不依赖菜单栏或系统授权。
 */
final class GlintPreferenceStoreTests: XCTestCase {
    func testMissingFileStartsWithDefaultsAndCanBeSaved() throws {
        try withPreferencesFile { url in
            let store = GlintPreferenceStore(fileURL: url)
            var preferences = try store.load()
            XCTAssertFalse(preferences.enabledOnLaunch)
            preferences.assignments["sample"] = .hidden
            try store.save(preferences)

            let reopened = GlintPreferenceStore(fileURL: url)
            XCTAssertEqual(try reopened.load(), preferences)
        }
    }

    func testCorruptFileIsPreservedAfterLoadAndSaveFailures() throws {
        try withPreferencesFile { url in
            let original = Data("{broken".utf8)
            try original.write(to: url)
            let store = GlintPreferenceStore(fileURL: url)

            XCTAssertThrowsError(try store.load())
            XCTAssertThrowsError(try store.save(GlintPreferences()))
            XCTAssertEqual(try Data(contentsOf: url), original)
        }
    }

    func testFutureVersionIsPreservedAfterLoadAndSaveFailures() throws {
        try withPreferencesFile { url in
            let original = Data("{\"schemaVersion\":99,\"assignments\":{\"sample\":\"hidden\"}}".utf8)
            try original.write(to: url)
            let store = GlintPreferenceStore(fileURL: url)

            XCTAssertThrowsError(try store.load())
            XCTAssertThrowsError(try store.save(GlintPreferences()))
            XCTAssertEqual(try Data(contentsOf: url), original)
        }
    }

    func testReplacedFileCannotBeOverwrittenWithAnEarlierSnapshot() throws {
        try withPreferencesFile { url in
            let store = GlintPreferenceStore(fileURL: url)
            let snapshot = try store.load()
            try store.save(snapshot)

            for replacement in ["{broken", "{\"schemaVersion\":99}"] {
                let original = Data(replacement.utf8)
                try original.write(to: url, options: .atomic)
                XCTAssertThrowsError(try store.save(snapshot))
                XCTAssertEqual(try Data(contentsOf: url), original)
            }
        }
    }

    func testLegacyPreferencesMigrateWithoutLosingHiddenAssignments() throws {
        try withPreferencesFile { url in
            let legacy = Data("{\"schemaVersion\":1,\"assignments\":{\"sample\":\"folded\"}}".utf8)
            try legacy.write(to: url)
            let store = GlintPreferenceStore(fileURL: url)
            var preferences = try store.load()
            XCTAssertEqual(preferences.assignments["sample"], .hidden)
            preferences.autoHideDelay = .infinity
            try store.save(preferences)

            let saved = try GlintPreferenceStore(fileURL: url).load()
            XCTAssertEqual(saved.schemaVersion, GlintPreferences.currentSchemaVersion)
            XCTAssertEqual(saved.assignments["sample"], .hidden)
            XCTAssertEqual(saved.autoHideDelay, 0)
        }
    }

    /**
     * 为每个场景分配项目之外的独立临时目录，完成后只删除本场景创建的数据。
     * 传给被测存储的路径固定到 preferences.json，不借用用户的真实配置。
     */
    private func withPreferencesFile(_ run: (URL) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("GlintPreferences-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try run(directory.appendingPathComponent("preferences.json"))
    }
}
