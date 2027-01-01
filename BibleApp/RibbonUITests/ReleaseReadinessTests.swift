import XCTest

@MainActor
final class ReleaseReadinessTests: XCTestCase {
    private let app = XCUIApplication()

    private func start(_ extra: [String] = []) {
        continueAfterFailure = false
        let token = UUID().uuidString
        app.launchEnvironment["RIBBON_PLAYLIST_TEST"] = token
        app.launchEnvironment["RIBBON_PRAYER_TEST_SUITE"] = token
        app.launchArguments = ["-ribbonUITest", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + extra
        app.launch()
    }

    private func tap(_ id: String) {
        let control = app.buttons[id].firstMatch
        XCTAssertTrue(control.wait(for: \.isHittable, toEqual: true, timeout: 10), id)
        control.tap()
    }

    private func capture(_ name: String) {
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = "RibbonP1-" + name
        image.lifetime = .keepAlways
        add(image)
    }

    func testStorageRetryAndExistingProfile() {
        start(["-ribbonFailOpen", "-ribbonFailCreate", "-ribbonFailOnboarding"])
        tap("storage.retry")
        tap("storage.retry")
        tap("intro.skip")
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        app.alerts.buttons["Try again"].tap()
        XCTAssertTrue(app.buttons["prayer.quick"].waitForExistence(timeout: 10))
        tap("mood.Thankful")
        XCTAssertTrue(app.buttons["mood.Thankful"].wait(for: \.isSelected, toEqual: true, timeout: 5))
        // Exercise a second open failure after the profile has been saved.
        app.terminate()
        app.launchArguments = ["-ribbonUITest", "-ribbonFailOpen", "-AppleLanguages", "(en)"]
        app.launch()
        tap("storage.retry")
        XCTAssertTrue(app.buttons["mood.Thankful"].wait(for: \.isSelected, toEqual: true, timeout: 10))
        XCTAssertFalse(app.buttons["intro.skip"].exists)
    }

    func testHitTargets() {
        start()
        tap("intro.skip")
        func check(_ id: String) {
            let button = app.buttons[id].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 8), id)
            XCTAssertGreaterThanOrEqual(button.frame.height, 44, id)
            XCTAssertGreaterThanOrEqual(button.frame.width, 44, id)
        }
        check("prayer.prepare")
        check("All 12 moods")
        app.revealTodayButton("daily.reference")
        check("daily.reference")
        tap("tab.book")
        check("See all")
        tap("tab.faith")
        check("Calendar")
    }

    func testLargeText() {
        let category = ProcessInfo.processInfo.environment["RIBBON_TEXT_SIZE"] ?? "UICTContentSizeCategoryAccessibilityXXXL"
        start(["-UIPreferredContentSizeCategoryName", category, "-ribbonReduceMotion"])
        XCTAssertTrue(app.buttons["intro.skip"].waitForExistence(timeout: 12))
        capture("Intro")
        tap("intro.skip")
        XCTAssertTrue(app.buttons["prayer.quick"].waitForExistence(timeout: 10))
        capture("Today")
        tap("daily.sky")
        capture("Sky")
        tap("tab.book")
        XCTAssertTrue(app.buttons["bible.play"].waitForExistence(timeout: 8))
        capture("Bible")
        tap("tab.faith")
        XCTAssertTrue(app.buttons["Calendar"].waitForExistence(timeout: 8))
        capture("Faith")
        tap("Calendar")
        XCTAssertTrue(app.buttons["Previous month"].waitForExistence(timeout: 6))
        capture("Calendar")
    }
}
