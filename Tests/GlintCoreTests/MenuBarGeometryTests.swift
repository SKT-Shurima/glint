#if canImport(XCTest)
import XCTest
#else
import Foundation
#endif
@testable import GlintCore
import CoreGraphics

/**
 * 验证菜单栏交互只使用实际可见窗口，覆盖本机出现的外接屏离屏副本。
 */
final class MenuBarGeometryTests: XCTestCase {
    func testVisibleNotchedScreenUsesTheActualWindowFrame() {
        let screen = CGRect(x: 0, y: 0, width: 1800, height: 1169)
        XCTAssertTrue(MenuBarGeometry.isVisibleFrame(CGRect(x: 1444, y: 0, width: 20, height: 43), on: screen, isOnScreen: true))
    }

    func testOffscreenReplicasAndWrongVerticalCoordinatesCannotBeUsed() {
        let screen = CGRect(x: 1800, y: 48, width: 2560, height: 1440)
        let replica = CGRect(x: 4002, y: 24, width: 20, height: 24)
        XCTAssertFalse(MenuBarGeometry.isVisibleFrame(replica, on: screen, isOnScreen: false))
        XCTAssertFalse(MenuBarGeometry.isVisibleFrame(replica, on: screen, isOnScreen: true))
        XCTAssertTrue(MenuBarGeometry.isVisibleFrame(CGRect(x: 4002, y: 48, width: 20, height: 24), on: screen, isOnScreen: true))
    }

    func testInvalidCoordinatesCannotBecomeDragDestinations() {
        let screen = CGRect(x: 0, y: 0, width: 1800, height: 1169)
        XCTAssertFalse(MenuBarGeometry.isVisibleFrame(CGRect(x: CGFloat.infinity, y: 0, width: 20, height: 24), on: screen, isOnScreen: true))
        XCTAssertFalse(MenuBarGeometry.isVisibleFrame(CGRect(x: 100, y: 100, width: 20, height: 24), on: screen, isOnScreen: true))
    }
}
