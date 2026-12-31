import XCTest

final class PrayerLibraryTests: XCTestCase {
    @MainActor private func launch(_ app: XCUIApplication) {
        continueAfterFailure = false
        app.launchArguments = ["-ribbonUITest", "-ribbonFullLayout", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if app.launchEnvironment["RIBBON_PRAYER_TEST_SUITE"] == nil {
            app.launchEnvironment["RIBBON_PRAYER_TEST_SUITE"] = UUID().uuidString
        }
        app.launch()
        let skip = app.buttons["Skip for now"]
        XCTAssertTrue(skip.waitForExistence(timeout: 25))
        skip.tap()
        XCTAssertTrue(app.buttons["mood.Anxious"].waitForExistence(timeout: 7))
        app.buttons["mood.Anxious"].tap()
        XCTAssertTrue(app.staticTexts["prayer.reference"].wait(for: \.label, toEqual: "1 Peter 5:7", timeout: 5))
    }

    @MainActor private func capture(_ app: XCUIApplication, _ name: String) {
        let photo = XCTAttachment(screenshot: app.screenshot())
        photo.name = name
        photo.lifetime = .keepAlways
        add(photo)
    }

    @MainActor private func open(_ id: String, in app: XCUIApplication) {
        app.revealTodayButton(id)
        app.buttons[id].tap()
    }

    @MainActor func testJourneyAndDailyAmenSurviveReopening() {
        let app = XCUIApplication()
        launch(app)
        open("prayer.journeys", in: app)
        let plan = app.buttons["journey.stillness"]
        XCTAssertTrue(plan.waitForExistence(timeout: 6))
        capture(app, "Prayer-Journeys")
        plan.tap()
        let day = app.buttons["prayerDay.1"]
        XCTAssertTrue(day.waitForExistence(timeout: 6))
        XCTAssertEqual(day.value as? String, "Today")
        XCTAssertFalse(app.buttons["prayerDay.2"].isEnabled)
        capture(app, "Prayer-DayOne")
        app.buttons["quick.Anxious"].tap()
        XCTAssertTrue(app.staticTexts["prayer.day"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["prayer.day"].label.contains("Day 1 of 7"))
        XCTAssertTrue(app.buttons["prayer.amen"].waitForExistence(timeout: 24))
        app.buttons["prayer.amen"].tap()
        XCTAssertTrue(app.buttons["daily.journey"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons["daily.journey"].value as? String, "1 of 3 complete")
        app.terminate()
        launch(app)
        open("prayer.journeys", in: app)
        XCTAssertTrue(day.waitForExistence(timeout: 6))
        XCTAssertEqual(day.value as? String, "Completed")
        XCTAssertFalse(app.buttons["prayerDay.2"].isEnabled)
        capture(app, "Prayer-DayDone")
        app.buttons["Done"].tap()
    }

    @MainActor func testResumeGuidedPrayerAndFavoritesAcrossLaunch() {
        let app = XCUIApplication()
        launch(app)
        app.buttons["prayer.guided"].tap()
        XCTAssertTrue(app.buttons["Reflect"].waitForExistence(timeout: 6))
        let heart = app.buttons["player.heart.Anxious"]
        heart.tap()
        XCTAssertTrue(heart.isSelected)
        app.buttons["Reflect"].tap()
        let phase = app.staticTexts["prayer.phase"]
        XCTAssertTrue(phase.wait(for: \.label, toEqual: "REFLECT", timeout: 5))
        app.buttons["prayer.toggle"].tap()
        app.buttons["prayer.end"].tap()
        XCTAssertTrue(app.buttons["prayer.continue"].waitForExistence(timeout: 6))
        app.buttons["prayer.quick"].tap()
        XCTAssertTrue(app.buttons["prayer.end"].waitForExistence(timeout: 6))
        app.buttons["prayer.end"].tap()
        XCTAssertTrue(app.buttons["prayer.continue"].waitForExistence(timeout: 6))
        app.terminate()
        launch(app)
        XCTAssertTrue(app.buttons["today.heart.Anxious"].isSelected)
        XCTAssertTrue(app.buttons["prayer.guided"].label.hasPrefix("Resume"))
        app.revealTodayButton("prayer.continue")
        capture(app, "Prayer-Continue")
        app.buttons["prayer.continue"].tap()
        XCTAssertTrue(phase.wait(for: \.label, toEqual: "REFLECT", timeout: 6))
        app.buttons["prayer.end"].tap()
        XCTAssertTrue(app.buttons["prayer.library"].waitForExistence(timeout: 6))
        open("prayer.library", in: app)
        let favorites = app.buttons["Favorites"]
        XCTAssertTrue(favorites.waitForExistence(timeout: 6))
        favorites.tap()
        XCTAssertTrue(app.buttons["restart.Anxious"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["quick.Grieving"].exists)
        capture(app, "Prayer-Favorites")
        app.buttons["restart.Anxious"].tap()
        XCTAssertTrue(phase.wait(for: \.label, toEqual: "SETTLE IN", timeout: 6))
        app.buttons["prayer.end"].tap()
        XCTAssertTrue(app.buttons["prayer.library"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["prayer.continue"].exists)
        open("prayer.library", in: app)
        favorites.tap()
        app.buttons["library.heart.Anxious"].tap()
        XCTAssertTrue(app.staticTexts["No favorites yet"].waitForExistence(timeout: 5))
    }
}

extension PrayerLibraryTests {
    @MainActor func testResumeWithinCourageJourney() {
        let app = XCUIApplication()
        launch(app)
        open("prayer.journeys", in: app)
        let card = app.buttons["journey.courage"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        capture(app, "Prayer-Journeys")
        card.tap()
        let guided = app.buttons["guided.Doubting"]
        XCTAssertTrue(guided.waitForExistence(timeout: 6))
        capture(app, "Prayer-Week")
        guided.tap()
        XCTAssertTrue(app.buttons["Reflect"].waitForExistence(timeout: 6))
        app.buttons["Reflect"].tap()
        XCTAssertTrue(app.staticTexts["prayer.phase"].wait(for: \.label, toEqual: "REFLECT", timeout: 4))
        app.buttons["prayer.end"].tap()
        XCTAssertTrue(app.buttons["prayer.continue"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["daily.journey"].value as? String, "0 of 3 complete")
        open("prayer.continue", in: app)
        XCTAssertTrue(app.staticTexts["prayer.day"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["prayer.day"].label.contains("Courage to begin"))
        XCTAssertEqual(app.staticTexts["prayer.phase"].label, "REFLECT")
        capture(app, "Prayer-ResumeDay")
        app.sliders["Prayer position"].adjust(toNormalizedSliderPosition: 1)
        XCTAssertTrue(app.buttons["prayer.amen"].waitForExistence(timeout: 12))
        app.buttons["prayer.amen"].tap()
        XCTAssertTrue(app.buttons["prayer.journeys"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["prayer.continue"].exists)
        open("prayer.journeys", in: app)
        XCTAssertTrue(app.buttons["prayerDay.1"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons["prayerDay.1"].value as? String, "Completed")
        capture(app, "Prayer-DayDone")
        app.buttons["Done"].tap()
    }
}
