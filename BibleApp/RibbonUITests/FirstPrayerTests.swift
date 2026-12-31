import XCTest

@MainActor
final class FirstPrayerTests: XCTestCase {
    private func launch(reduced: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        let token = UUID().uuidString
        app.launchArguments = ["-ribbonUITest", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if reduced { app.launchArguments.append("-ribbonReduceMotion") }
        app.launchEnvironment["RIBBON_PRAYER_TEST_SUITE"] = token
        app.launchEnvironment["RIBBON_PLAYLIST_TEST"] = token
        app.launch()
        XCTAssertTrue(app.buttons["intro.play"].waitForExistence(timeout: 24))
        return app
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "FirstPrayer-" + name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tap(_ id: String, _ app: XCUIApplication) {
        let button = app.buttons[id].firstMatch
        if !button.exists { XCTAssertTrue(button.waitForExistence(timeout: 6), id) }
        if id == "faith.reminder", !button.isHittable { app.revealTodayButton(id) }
        if !button.isHittable {
            XCTAssertTrue(button.wait(for: \.isHittable, toEqual: true, timeout: 7), id)
        }
        button.tap()
    }

    /// Opt in on an isolated simulator with tracking requests enabled. Leave
    /// the privacy decision untouched and never start the ad SDK in UI tests.
    func testTrackingPromptAfterOnboarding() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_PREVIEW_ATT"] == "1")
        let app = XCUIApplication()
        app.launchArguments = ["-ribbonUITest", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["RIBBON_PREVIEW_ATT"] = "1"
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        app.launch()
        XCTAssertTrue(app.buttons["intro.play"].waitForExistence(timeout: 15))
        XCTAssertFalse(system.alerts.firstMatch.exists)
        tap("intro.skip", app)
        let prompt = system.alerts.firstMatch
        XCTAssertTrue(prompt.waitForExistence(timeout: 7))
        XCTAssertTrue(prompt.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] 'advertising identifier'")).firstMatch.exists)
        let photo = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        photo.name = "RibbonATT"
        photo.lifetime = .keepAlways
        add(photo)
        app.terminate()
    }

    func testFirstPrayerAndReturn() {
        let app = launch()
        let title = app.staticTexts["intro.title"]
        XCTAssertEqual(title.label, "A grateful heart")
        capture(app, "Welcome")
        for (mood, prayer) in [("Weary", "Strength for today"), ("Restless", "A little stillness"),
                               ("Thankful", "A grateful heart"), ("Anxious", "Letting go of worry")] {
            tap("mood." + mood, app)
            XCTAssertEqual(title.label, prayer)
        }
        tap("intro.play", app)
        let caption = app.staticTexts["intro.caption"]
        XCTAssertTrue(caption.waitForExistence(timeout: 5))
        let first = caption.label
        XCTAssertFalse(first.isEmpty)
        capture(app, "Player")
        let change = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", first), object: caption)
        XCTAssertEqual(XCTWaiter.wait(for: [change], timeout: 8), .completed)
        tap("prayer.toggle", app)
        XCTAssertEqual(app.buttons["prayer.toggle"].label, "Play")
        tap("Forward 5 seconds", app)
        tap("Back 5 seconds", app)
        tap("prayer.toggle", app)
        XCTAssertTrue(app.buttons["intro.reminder"].waitForExistence(timeout: 24))
        capture(app, "Reminder")
        tap("intro.reminder", app)
        XCTAssertTrue(app.buttons["prayer.quick"].waitForExistence(timeout: 7))
        XCTAssertFalse(app.buttons["mini.open"].exists)
        XCTAssertTrue(app.buttons["mood.Anxious"].isSelected)
        tap("tab.faith", app)
        tap("faith.reminder", app)
        XCTAssertTrue(app.staticTexts["reminder.enabled"].waitForExistence(timeout: 6))
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["prayer.quick"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["intro.play"].exists)
    }

    func testSkipAndEditTopics() {
        let app = launch(reduced: true)
        tap("Skip for now", app)
        XCTAssertTrue(app.buttons["prayer.quick"].waitForExistence(timeout: 8))
        tap("Settings", app)
        tap("Edit topics", app)
        XCTAssertTrue(app.staticTexts["What’s on your mind?"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["intro.play"].exists)
        tap("Cancel", app)
        XCTAssertTrue(app.buttons["prayer.quick"].wait(for: \.isHittable, toEqual: true, timeout: 6))
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["prayer.quick"].waitForExistence(timeout: 15))
    }

    func testReducedMotionNightPreview() {
        let app = launch(reduced: true)
        tap("intro.play", app)
        tap("intro.finish", app)
        let picker = app.datePickers.firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 4))
        picker.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
        let hours = app.pickerWheels.firstMatch
        XCTAssertTrue(hours.waitForExistence(timeout: 4))
        hours.adjust(toPickerWheelValue: "3")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.23)).tap()
        XCTAssertTrue(hours.waitForNonExistence(timeout: 4))
        capture(app, "Night")
        tap("intro.later", app)
        XCTAssertTrue(app.buttons["prayer.quick"].waitForExistence(timeout: 8))
    }

    func testMoodPreviewAndWaveform() {
        let app = launch()
        let title = app.staticTexts["intro.title"]
        tap("mood.Restless", app)
        XCTAssertEqual(title.label, "A little stillness")
        tap("mood.Restless", app)
        XCTAssertEqual(title.label, "A grateful heart")
        tap("mood.Anxious", app)
        XCTAssertEqual(title.label, "Letting go of worry")
        capture(app, "Selection")
        tap("intro.play", app)
        let caption = app.staticTexts["intro.caption"]
        XCTAssertTrue(caption.waitForExistence(timeout: 5))
        let first = caption.label
        let moved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", first), object: caption)
        XCTAssertEqual(XCTWaiter.wait(for: [moved], timeout: 8), .completed)
        let slider = app.sliders["Prayer position"]
        XCTAssertTrue(slider.isHittable)
        slider.adjust(toNormalizedSliderPosition: 0.82)
        XCTAssertTrue(app.buttons["intro.reminder"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Amen."].waitForExistence(timeout: 5))
        capture(app, "Amen")
        tap("intro.later", app)
        XCTAssertTrue(app.buttons["prayer.quick"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["mood.Anxious"].isSelected)
    }

    func testBackAndDeclineReminder() {
        let app = launch()
        tap("intro.play", app)
        tap("intro.back", app)
        tap("intro.play", app)
        tap("intro.finish", app)
        tap("intro.later", app)
        XCTAssertTrue(app.buttons["prayer.quick"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["mini.open"].exists)
        tap("tab.faith", app)
        tap("faith.reminder", app)
        XCTAssertTrue(app.buttons["reminder.enable"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.staticTexts["reminder.enabled"].exists)
    }
}
