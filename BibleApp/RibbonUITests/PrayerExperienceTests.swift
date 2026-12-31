import XCTest

@MainActor
final class PrayerExperienceTests: XCTestCase {
    private func launch(persistShelf: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ribbonUITest", "-ribbonFullLayout", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if persistShelf { app.launchEnvironment["RIBBON_PRAYER_TEST_SUITE"] = UUID().uuidString }
        app.launch()
        let skip = app.buttons["Skip for now"]
        XCTAssertTrue(skip.waitForExistence(timeout: 30))
        skip.tap()
        XCTAssertTrue(app.buttons["prayer.prepare"].waitForExistence(timeout: 8))
        return app
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = "Prayer-" + name
        image.lifetime = .keepAlways
        add(image)
    }

    func testWidgetPrayerLinks() throws {
        let app = launch(persistShelf: true)
        func open(_ host: String) throws {
            app.open(try XCTUnwrap(URL(string: "bibleapp://" + host)))
            // XCUIApplication may relaunch and recreate the in-memory user store.
            let skip = app.buttons["Skip for now"]
            if skip.waitForExistence(timeout: 2) { skip.tap() }
        }
        try open("daily-prayer")
        XCTAssertTrue(app.buttons["prayer.toggle"].waitForExistence(timeout: 8))
        app.buttons["prayer.end"].tap()
        XCTAssertTrue(app.buttons["prayer.guided"].waitForExistence(timeout: 5))
        app.buttons["prayer.guided"].tap()
        XCTAssertTrue(app.buttons["Jump to prayer"].waitForExistence(timeout: 6))
        app.buttons["Forward 5 seconds"].tap()
        app.buttons["Forward 5 seconds"].tap()
        app.buttons["prayer.end"].tap()
        XCTAssertTrue(app.buttons["prayer.guided"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["prayer.guided"].label.contains("Resume"))
        try open("resume-prayer")
        XCTAssertTrue(app.buttons["Jump to prayer"].waitForExistence(timeout: 8))
        app.buttons["prayer.end"].tap()
    }

    func testFullBreathingAndSleep() {
        let app = launch()
        app.buttons["mood.Anxious"].tap()
        app.buttons["prayer.prepare"].tap()
        XCTAssertTrue(app.buttons["Sleep"].waitForExistence(timeout: 5))
        app.buttons["Sleep"].tap()
        app.buttons["10 min"].tap()
        capture(app, "SleepSetup")
        app.buttons["prepare.begin"].tap()
        XCTAssertTrue(app.staticTexts["Breathe out"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["prayer.toggle"].exists)
        XCTAssertTrue(app.buttons["prayer.timer"].waitForExistence(timeout: 17))
        XCTAssertNotEqual(app.buttons["prayer.timer"].value as? String, "Off")
        XCTAssertTrue(app.buttons["Use daylight"].exists)
        XCTAssertEqual(app.buttons["prayer.sounds"].value as? String, "Gentle rain")
        app.buttons["prayer.end"].tap()
    }

    func testPsalmsAndFavorites() {
        let app = launch()
        app.revealTodayButton("prayer.library")
        app.buttons["prayer.library"].tap()
        XCTAssertTrue(app.buttons["Psalms"].waitForExistence(timeout: 6))
        app.buttons["Psalms"].tap()
        XCTAssertTrue(app.buttons["library.heart.psalm-90"].waitForExistence(timeout: 4))
        app.buttons["library.heart.psalm-90"].tap()
        capture(app, "Psalms")
        app.buttons["Favorites"].tap()
        XCTAssertTrue(app.buttons["play.psalm-90"].exists)
        XCTAssertFalse(app.buttons["quick.Aimless"].exists)
        app.buttons["play.psalm-90"].tap()
        XCTAssertTrue(app.buttons["prayer.toggle"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["prayer.words"].label.hasPrefix("O satisfy"))
        capture(app, "PsalmPlayer")
        XCTAssertTrue(app.staticTexts["psalm.prayer"].waitForExistence(timeout: 34))
        XCTAssertTrue(app.buttons["prayer.reflect"].exists)
        capture(app, "PsalmEnd")
        app.buttons["prayer.amen"].tap()
        XCTAssertTrue(app.buttons["tab.faith"].waitForExistence(timeout: 6))
    }

    func testBreatheReflectAndReview() {
        let app = launch()
        app.buttons["mood.Anxious"].tap()
        app.buttons["prayer.prepare"].tap()
        XCTAssertTrue(app.buttons["prepare.begin"].waitForExistence(timeout: 6))
        capture(app, "Prepare")
        app.buttons["prepare.begin"].tap()
        XCTAssertTrue(app.buttons["prepare.skip"].waitForExistence(timeout: 5))
        capture(app, "Breathe")
        app.buttons["prepare.skip"].tap()
        XCTAssertTrue(app.buttons["prayer.sounds"].waitForExistence(timeout: 7))
        XCTAssertEqual(app.buttons["prayer.sounds"].value as? String, "Gentle rain")
        XCTAssertTrue(app.buttons["feeling.Peaceful"].waitForExistence(timeout: 24))
        app.buttons["feeling.Peaceful"].tap()
        capture(app, "CheckIn")
        app.buttons["prayer.reflect"].tap()
        let editor = app.descendants(matching: .any)["journal.text"].firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Peaceful"].exists)
        editor.tap()
        editor.typeText("Let me be present today.")
        app.buttons["journal.save"].tap()
        XCTAssertTrue(app.buttons["prayer.amen"].waitForExistence(timeout: 5))
        app.buttons["prayer.amen"].tap()
        XCTAssertTrue(app.buttons["tab.faith"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons["daily.journey"].value as? String, "2 of 3 complete")
        app.buttons["tab.faith"].tap()
        let insights = app.buttons["faith.insights"]
        XCTAssertTrue(insights.wait(for: \.isHittable, toEqual: true, timeout: 6))
        capture(app, "FaithSummary")
        insights.tap()
        XCTAssertTrue(app.staticTexts["insights.duration"].waitForExistence(timeout: 6))
        capture(app, "Insights")
        XCTAssertTrue(app.debugDescription.contains("Peaceful"))
        XCTAssertTrue(app.debugDescription.contains("1 of 7"))
    }

    func testReminder() {
        let app = launch()
        app.buttons["tab.faith"].tap()
        let insights = app.buttons["faith.insights"]
        XCTAssertTrue(insights.wait(for: \.isHittable, toEqual: true, timeout: 6))
        insights.tap()
        XCTAssertTrue(app.buttons["insights.reminder"].waitForExistence(timeout: 5))
        app.buttons["insights.reminder"].tap()
        XCTAssertTrue(app.buttons["reminder.enable"].waitForExistence(timeout: 6))
        app.buttons["Before bed"].tap()
        app.buttons["reminder.enable"].tap()
        XCTAssertTrue(app.staticTexts["reminder.enabled"].waitForExistence(timeout: 4))
        capture(app, "Reminder")
        app.buttons["reminder.disable"].tap()
        XCTAssertFalse(app.staticTexts["reminder.enabled"].exists)
    }
}
