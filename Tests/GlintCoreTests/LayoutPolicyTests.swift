#if canImport(XCTest)
import XCTest
#else
import Foundation
#endif
@testable import GlintCore

final class LayoutPolicyTests: XCTestCase {
    func testOlderPreferencesReceiveNewDefaultsWithoutLosingAssignments() throws {
        let data = Data("{\"schemaVersion\":1,\"assignments\":{\"app\":\"folded\"}}".utf8)
        let value = try JSONDecoder().decode(GlintPreferences.self, from: data)
        XCTAssertFalse(value.enabledOnLaunch)
        XCTAssertEqual(value.autoHideDelay, 0)
        XCTAssertEqual(value.assignments["app"], .hidden)
    }

    func testUltraWideAndInvalidScreensCannotExceedAppKitLengthLimit() {
        XCTAssertEqual(MenuBarSizing.foldedLength(screenWidth: 100_000), 9999)
        XCTAssertEqual(MenuBarSizing.foldedLength(screenWidth: .infinity), 4096)
        XCTAssertEqual(MenuBarSizing.foldedLength(screenWidth: .nan), 4096)
        XCTAssertEqual(MenuBarSizing.foldedLength(screenWidth: -1), 4096)
        XCTAssertTrue(MenuBarSizing.foldedLength(screenWidth: 3600) > 3600)
    }

    func testOnlyVisibleAndHiddenStatesAreExposed() {
        XCTAssertEqual(ItemVisibility.allCases, [.visible, .hidden])
        XCTAssertEqual(ItemVisibility.visible.title, "显示")
        XCTAssertEqual(ItemVisibility.hidden.title, "隐藏")
    }

    func testSingleBoundarySeparatesVisibleAndHiddenItems() {
        let layout = VisibilityBoundary(position: 800)
        XCTAssertEqual(layout.visibility(at: 900), .visible)
        XCTAssertEqual(layout.visibility(at: 800), .visible)
        XCTAssertEqual(layout.visibility(at: 650), .hidden)
        XCTAssertEqual(layout.visibility(at: 300), .hidden)
    }

    func testLegacyHiddenStatesMergeWithoutLosingUserChoices() throws {
        let data = Data("{\"schemaVersion\":1,\"assignments\":{\"a\":\"folded\",\"b\":\"concealed\",\"c\":\"visible\"}}".utf8)
        let settings = try JSONDecoder().decode(GlintPreferences.self, from: data)
        XCTAssertEqual(settings.schemaVersion, 2)
        XCTAssertEqual(settings.assignments["a"], .hidden)
        XCTAssertEqual(settings.assignments["b"], .hidden)
        XCTAssertEqual(settings.assignments["c"], .visible)
        let encoded = String(decoding: try JSONEncoder().encode(settings), as: UTF8.self)
        XCTAssertFalse(encoded.contains("folded"))
        XCTAssertFalse(encoded.contains("concealed"))
    }

    func testFuturePreferenceVersionRemainsDetectable() throws {
        let data = Data("{\"schemaVersion\":99,\"assignments\":{\"app\":\"hidden\"}}".utf8)
        XCTAssertEqual(try JSONDecoder().decode(GlintPreferences.self, from: data).schemaVersion, 99)
    }

    func testInvalidCoordinatesCannotBeSavedAsSuccessfulLayout() {
        XCTAssertNil(VisibilityBoundary(position: .nan).visibility(at: 650))
        XCTAssertNil(VisibilityBoundary(position: 800).visibility(at: .infinity))
        XCTAssertNil(VisibilityBoundary(position: .infinity).visibility(at: 800))
    }

    func testDefaultInteractionStaysManualUntilUserChangesIt() {
        let settings = GlintPreferences()
        XCTAssertEqual(settings.autoHideDelay, 0)
        XCTAssertFalse(settings.revealOnHover)
        XCTAssertTrue(settings.startCollapsed)
    }

    func testManualModeNeverAutoCollapsesEvenAfterLongIdle() {
        XCTAssertFalse(AutoHidePolicy.shouldCollapse(delay: 0, idle: 100_000, pointerInMenuBar: false, menuOpen: false, editing: false))
    }

    func testAutoHideWaitsUntilConfiguredDelay() {
        XCTAssertFalse(AutoHidePolicy.shouldCollapse(delay: 6, idle: 5.9, pointerInMenuBar: false, menuOpen: false, editing: false))
        XCTAssertTrue(AutoHidePolicy.shouldCollapse(delay: 6, idle: 6, pointerInMenuBar: false, menuOpen: false, editing: false))
    }

    func testOpenMenuAndEditingIndependentlyPreventAutoHide() {
        XCTAssertFalse(AutoHidePolicy.shouldCollapse(delay: 6, idle: 20, pointerInMenuBar: false, menuOpen: true, editing: false))
        XCTAssertFalse(AutoHidePolicy.shouldCollapse(delay: 6, idle: 20, pointerInMenuBar: false, menuOpen: false, editing: true))
        XCTAssertFalse(AutoHidePolicy.shouldCollapse(delay: 6, idle: 20, pointerInMenuBar: true, menuOpen: false, editing: false))
    }

    func testClockRollbackAndInvalidTimesCannotTriggerAutoHide() {
        XCTAssertFalse(AutoHidePolicy.shouldCollapse(delay: 6, idle: -1, pointerInMenuBar: false, menuOpen: false, editing: false))
        XCTAssertFalse(AutoHidePolicy.shouldCollapse(delay: .nan, idle: 20, pointerInMenuBar: false, menuOpen: false, editing: false))
    }

    func testPreferenceRoundTripPreservesSavedAssignments() throws {
        var settings = GlintPreferences()
        settings.autoHideDelay = 10
        settings.assignments["company.item"] = .hidden
        let data = try JSONEncoder().encode(settings)
        XCTAssertEqual(try JSONDecoder().decode(GlintPreferences.self, from: data), settings)
    }

    func testInvalidPreferencesFallBackToPredictableManualMode() {
        var settings = GlintPreferences()
        settings.autoHideDelay = -3
        settings.appearance = "invalid"
        settings.normalize()
        XCTAssertEqual(settings.autoHideDelay, 0)
        XCTAssertEqual(settings.appearance, "system")
        settings.autoHideDelay = 500
        settings.normalize()
        XCTAssertEqual(settings.autoHideDelay, 60)
    }

    func testPersistentIdentitySurvivesWindowNumberChangesAndEscapesSeparators() {
        XCTAssertEqual(ItemIdentity.key(bundle: "app", descriptor: "icon", occurrence: 0), ItemIdentity.key(bundle: "app", descriptor: "icon", occurrence: 0))
        XCTAssertNotEqual(ItemIdentity.key(bundle: "a|b", descriptor: "c", occurrence: 0), ItemIdentity.key(bundle: "a", descriptor: "b|c", occurrence: 0))
        XCTAssertNotEqual(ItemIdentity.key(bundle: "app", descriptor: "icon", occurrence: 0), ItemIdentity.key(bundle: "app", descriptor: "icon", occurrence: 1))
    }
}
