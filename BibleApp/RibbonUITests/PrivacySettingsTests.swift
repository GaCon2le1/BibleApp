import XCTest

/// UI tests never initialize Firebase, even when opting in.
@MainActor
final class PrivacySettingsTests: XCTestCase {
    private let app = XCUIApplication()

    private func launch(_ flags: [String] = []) {
        continueAfterFailure = false
        let token = UUID().uuidString
        app.launchArguments = ["-ribbonUITest", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + flags
        app.launchEnvironment["RIBBON_PRAYER_TEST_SUITE"] = token
        app.launchEnvironment["RIBBON_PLAYLIST_TEST"] = token
        app.launch()
        tap("Skip for now")
        tap("Settings")
    }

    private func tap(_ name: String) {
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.wait(for: \.isHittable, toEqual: true, timeout: 12), name)
        button.tap()
    }

    private func capture(_ name: String) {
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = "RibbonPrivacy-" + name
        image.lifetime = .keepAlways
        add(image)
    }

    func testLargeTextSharingControls() {
        launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
                "-ribbonReduceMotion"])
        let list = app.collectionViews.firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 6))
        for name in ["analytics", "crashes"] {
            let toggle = app.switches["settings." + name].firstMatch
            // Advance by less than a screen so a tall row cannot be skipped.
            for _ in 0..<16 {
                if toggle.isHittable, list.frame.contains(toggle.frame) { break }
                let start = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
                let end = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42))
                start.press(forDuration: 0.08, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
            }
            XCTAssertTrue(toggle.isHittable, name)
            XCTAssertEqual(toggle.value as? String, "0")
            XCTAssertGreaterThanOrEqual(toggle.frame.height, 44)
            XCTAssertLessThanOrEqual(toggle.frame.maxX, app.frame.maxX)
            capture("Large-" + name)
        }
    }

    func testOfflinePolicyAndSupport() {
        launch()
        XCTAssertTrue(app.buttons["settings.privacy"].waitForExistence(timeout: 5))
        capture("Settings")
        tap("settings.privacy")
        XCTAssertTrue(app.staticTexts["Your choices"].waitForExistence(timeout: 5))
        capture("Policy")
        app.navigationBars.buttons.firstMatch.tap()
        tap("settings.support")
        let contact = app.buttons["support.email"].firstMatch
        XCTAssertTrue(contact.wait(for: \.isHittable, toEqual: true, timeout: 5))
        let copy = app.buttons["support.copy"].firstMatch
        XCTAssertTrue(copy.waitForExistence(timeout: 5))
        XCTAssertEqual(copy.value as? String, "viet6990072@gmail.com")
        capture("Support")
        app.navigationBars.buttons.firstMatch.tap()
        tap("Done")
        XCTAssertTrue(app.buttons["prayer.quick"].waitForExistence(timeout: 6))
    }

    func testCrashSharingIsIndependent() {
        launch()
        let reports = app.switches["settings.crashes"].firstMatch
        let usage = app.switches["settings.analytics"].firstMatch
        func check(_ enabled: Bool) {
            XCTAssertTrue(reports.waitForExistence(timeout: 5))
            XCTAssertEqual(reports.value as? String, enabled ? "1" : "0")
            XCTAssertEqual(usage.value as? String, "0")
        }
        check(false)
        for enabled in [true, false] {
            reports.coordinate(withNormalizedOffset: CGVector(dx: 0.90, dy: 0.5)).tap()
            check(enabled)
            app.terminate()
            app.launch()
            tap("Settings")
            check(enabled)
        }
    }

    func testNoUsageHistoryAlongsideCrashSharing() {
        launch()
        let reports = app.switches["settings.crashes"].firstMatch
        let usage = app.switches["settings.analytics"].firstMatch
        XCTAssertTrue(reports.waitForExistence(timeout: 5))
        for selected in [usage, reports, usage] {
            selected.coordinate(withNormalizedOffset: CGVector(dx: 0.90, dy: 0.5)).tap()
            XCTAssertEqual(selected.value as? String, "1")
            XCTAssertNotEqual(usage.value as? String, reports.value as? String)
        }
    }

    func testAnalyticsRequiresOptInAndRemembersWithdrawal() {
        launch()
        let toggle = app.switches["settings.analytics"].firstMatch
        func expectSharing(_ enabled: Bool) {
            XCTAssertTrue(toggle.waitForExistence(timeout: 6))
            XCTAssertEqual(toggle.value as? String, enabled ? "1" : "0")
        }
        func reopen() {
            app.terminate()
            app.launch()
            tap("Settings")
        }

        expectSharing(false)
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.90, dy: 0.5)).tap()
        expectSharing(true)
        reopen()
        expectSharing(true)
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.90, dy: 0.5)).tap()
        expectSharing(false)
        reopen()
        expectSharing(false)
    }
}
