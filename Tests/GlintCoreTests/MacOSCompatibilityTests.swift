#if canImport(XCTest)
import XCTest
#else
import Foundation
#endif
@testable import GlintCore

/**
 * 验证已确定的系统支持范围，防止未来系统误用失效的菜单栏隐藏机制。
 * 不伪造实际操作系统，也不申请辅助功能权限。
 */
final class MacOSCompatibilityTests: XCTestCase {
    func testMacOS15And26AllowMenuBarManagement() {
        for version in [15, 26] {
            let compatibility = MacOSCompatibility(majorVersion: version)
            XCTAssertTrue(compatibility.canManageMenuBar)
            XCTAssertNil(compatibility.unavailableReason)
        }
    }

    func testOlderAndNewerSystemsCannotEnableManagement() {
        for version in [0, 14, 27, 28, 99] {
            XCTAssertFalse(MacOSCompatibility(majorVersion: version).canManageMenuBar)
        }
    }

    func testUnsupportedSystemExplainsVersionRatherThanRequestingPermissions() {
        let old = MacOSCompatibility(majorVersion: 14).unavailableReason ?? ""
        let current = MacOSCompatibility(majorVersion: 27).unavailableReason ?? ""
        let future = MacOSCompatibility(majorVersion: 28).unavailableReason ?? ""
        XCTAssertTrue(old.contains("macOS 15"))
        XCTAssertTrue(current.contains("macOS 27"))
        XCTAssertTrue(future.contains("macOS 28"))
        XCTAssertFalse(current.contains("辅助功能"))
    }
}
