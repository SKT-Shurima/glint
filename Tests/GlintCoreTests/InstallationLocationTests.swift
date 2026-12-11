#if canImport(XCTest)
import XCTest
#else
import Foundation
#endif
@testable import GlintCore

/**
 * 覆盖安装位置判断，防止把下载目录、磁盘镜像和外部符号链接登记为登录启动。
 */
final class InstallationLocationTests: XCTestCase {
    func testSystemAndCurrentUserApplicationsAreAccepted() {
        let roots = [URL(fileURLWithPath: "/Applications"), URL(fileURLWithPath: "/Users/example/Applications")]
        XCTAssertTrue(InstallationLocation.isInstalled(applicationURL: URL(fileURLWithPath: "/Applications/Glint.app"), applicationDirectories: roots))
        XCTAssertTrue(InstallationLocation.isInstalled(applicationURL: URL(fileURLWithPath: "/Users/example/Applications/Glint.app"), applicationDirectories: roots))
    }

    func testSimilarDirectoryNamesAndTheRootItselfAreRejected() {
        let root = URL(fileURLWithPath: "/Applications")
        XCTAssertFalse(InstallationLocation.isInstalled(applicationURL: URL(fileURLWithPath: "/Applications Backup/Glint.app"), applicationDirectories: [root]))
        XCTAssertFalse(InstallationLocation.isInstalled(applicationURL: root, applicationDirectories: [root]))
    }

    func testDownloadsDiskImagesAndOtherUsersAreRejected() {
        let roots = [URL(fileURLWithPath: "/Applications"), URL(fileURLWithPath: "/Users/example/Applications")]
        for path in ["/Users/example/Downloads/Glint.app", "/Volumes/Glint/Glint.app", "/Users/another/Applications/Glint.app"] {
            XCTAssertFalse(InstallationLocation.isInstalled(applicationURL: URL(fileURLWithPath: path), applicationDirectories: roots))
        }
    }

    func testNormalizedPathsCannotEscapeTheApplicationsDirectory() {
        let root = URL(fileURLWithPath: "/Applications")
        XCTAssertTrue(InstallationLocation.isInstalled(applicationURL: URL(fileURLWithPath: "/Applications/Utilities/Glint.app"), applicationDirectories: [root]))
        XCTAssertFalse(InstallationLocation.isInstalled(applicationURL: URL(fileURLWithPath: "/Applications/../tmp/Glint.app"), applicationDirectories: [root]))
    }

    func testSymbolicLinksToAnExternalAppAreRejected() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let applications = folder.appendingPathComponent("Applications")
        let external = folder.appendingPathComponent("Downloads/Glint.app")
        try FileManager.default.createDirectory(at: applications, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: external, withIntermediateDirectories: true)
        let link = applications.appendingPathComponent("Glint.app")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: external)
        XCTAssertFalse(InstallationLocation.isInstalled(applicationURL: link, applicationDirectories: [applications]))
    }
}
