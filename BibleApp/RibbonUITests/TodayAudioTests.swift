import XCTest

final class TodayAudioTests: XCTestCase {
    @MainActor private func openToday(missing: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let device = XCUIDevice.shared
        let original = device.orientation
        if original.isLandscape {
            device.orientation = .portrait
            addTeardownBlock { @MainActor in XCUIDevice.shared.orientation = original }
        }
        let app = XCUIApplication()
        app.launchArguments = ["-ribbonUITest", "-ribbonFullLayout", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if missing { app.launchArguments.append("-ribbonMissingAudio") }
        app.launch()
        let skip = app.buttons["Skip for now"]
        XCTAssertTrue(skip.waitForExistence(timeout: 25))
        skip.tap()
        XCTAssertTrue(app.buttons["daily.listen"].waitForExistence(timeout: 6))
        app.buttons["mood.Anxious"].tap()
        app.revealTodayButton("daily.listen")
        return app
    }

    @MainActor func testMissingVerseAudio() {
        let app = openToday(missing: true)
        let listen = app.buttons["daily.listen"]
        listen.tap()
        XCTAssertTrue(listen.wait(for: \.label, toEqual: "Retry · KJV", timeout: 8))
        XCTAssertTrue(app.buttons["daily.reference"].firstMatch.label.contains("BSB"))
        XCTAssertEqual(app.buttons["daily.journey"].value as? String, "0 of 3 complete")
        app.buttons["Close verse audio"].tap()
        XCTAssertEqual(listen.label, "Listen · KJV")
    }

    @MainActor func testLiveVerseAndHandoff() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LIVE_AUDIO"] == "1")
        let app = openToday()
        let listen = app.buttons["daily.listen"]
        let original = app.buttons["daily.reference"].firstMatch.label
        XCTAssertTrue(original.contains("BSB"))
        listen.tap()
        let text = app.staticTexts["daily.text"].firstMatch
        XCTAssertTrue(listen.wait(for: \.label, toEqual: "Pause", timeout: 22))
        XCTAssertTrue(app.buttons["daily.reference"].firstMatch.label.contains("KJV"))
        XCTAssertEqual(text.value as? String, "Current verse")
        let photo = XCTAttachment(screenshot: app.screenshot())
        photo.name = "Today-Listen"
        photo.lifetime = .keepAlways
        add(photo)
        listen.tap()
        XCTAssertEqual(listen.label, "Resume")
        XCTAssertEqual(app.buttons["daily.journey"].value as? String, "0 of 3 complete")
        listen.tap()
        XCTAssertTrue(listen.wait(for: \.label, toEqual: "Replay · KJV", timeout: 15))
        XCTAssertNotEqual(text.value as? String, "Current verse")
        XCTAssertEqual(app.buttons["daily.journey"].value as? String, "1 of 3 complete")
        listen.tap()
        XCTAssertTrue(listen.wait(for: \.label, toEqual: "Pause", timeout: 6))
        XCTAssertEqual(text.value as? String, "Current verse")
        XCTAssertTrue(listen.wait(for: \.label, toEqual: "Replay · KJV", timeout: 15))
        XCTAssertEqual(app.buttons["daily.journey"].value as? String, "1 of 3 complete")
        app.buttons["daily.continue"].tap()
        XCTAssertTrue(app.buttons["Pause chapter"].waitForExistence(timeout: 6))
        let expected = original.hasPrefix("Psalm 23:2") ? "Psalm 23:3." : "Psalm 46:2."
        let current = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND value == %@", expected, "Current verse")).firstMatch
        XCTAssertTrue(current.waitForExistence(timeout: 4))
        app.buttons["Back"].tap()
        XCTAssertTrue(app.buttons["daily.reference"].firstMatch.wait(for: \.label, toEqual: original, timeout: 5))
        XCTAssertEqual(listen.label, "Listen · KJV")
    }
}
