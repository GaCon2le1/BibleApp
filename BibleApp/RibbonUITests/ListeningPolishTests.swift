import XCTest

@MainActor
final class ListeningPolishTests: XCTestCase {
    private let app = XCUIApplication()

    private func start(_ flags: [String] = []) {
        continueAfterFailure = false
        let token = UUID().uuidString
        app.launchEnvironment["RIBBON_PLAYLIST_TEST"] = token
        app.launchEnvironment["RIBBON_PRAYER_TEST_SUITE"] = token
        app.launchArguments = ["-ribbonUITest", "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
                               "-ribbon.reader.focus", "NO"] + flags
        app.launch()
        tap("intro.skip")
    }

    private func tap(_ id: String) {
        let button = app.buttons[id].firstMatch
        XCTAssertTrue(button.wait(for: \.isHittable, toEqual: true, timeout: 12), id)
        button.tap()
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "RibbonP2-" + name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testAdaptivePrayerActions() {
        start(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
               "-ribbonReduceMotion"])
        let guided = app.buttons["prayer.guided"].firstMatch
        let timed = app.buttons["session.period"].firstMatch
        let read = app.buttons["daily.prayer"].firstMatch
        XCTAssertTrue(guided.waitForExistence(timeout: 8))
        XCTAssertTrue(timed.waitForExistence(timeout: 6))
        XCTAssertTrue(read.waitForExistence(timeout: 6))
        XCTAssertLessThanOrEqual(guided.frame.maxY, timed.frame.minY + 1)
        XCTAssertLessThanOrEqual(timed.frame.maxY, read.frame.minY + 1)
        app.revealTodayButton("prayer.guided")
        capture("ActionsAX")
        // The mood grid creates off-screen rows lazily. Scroll into the grid
        // before asking XCTest for an individual button's frame.
        let mood = app.buttons["mood.Anxious"].firstMatch
        for _ in 0..<6 {
            if mood.exists, mood.isHittable, mood.frame.midY < app.frame.height * 0.80 { break }
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.70))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.43))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.15)
        }
        capture("MoodsAX")
        XCTAssertTrue(mood.exists && mood.isHittable)
    }

    func testShelfAfterChangingEditions() {
        start()
        tap("tab.book")
        for edition in ["Berean Standard Bible", "Catholic Public Domain Version", "King James Version"] {
            tap("bible.translation")
            tap(edition)
            XCTAssertTrue(app.buttons["bible.translation"].wait(for: \.label, toEqual: "Translation, " + edition, timeout: 8))
        }
        XCTAssertLessThan(app.buttons["bible.translation"].frame.height, 52)
        capture("Shelf")
        tap("Genesis")
        tap("Genesis 1")
        XCTAssertTrue(app.buttons["chapter.save.GEN.1.1"].waitForExistence(timeout: 8))
        capture("Reader")
    }

    func testShortPrayerEyesAndReplay() {
        start()
        tap("mood.Anxious")
        tap("prayer.quick")
        XCTAssertTrue(app.buttons["prayer.eyes.direct"].waitForExistence(timeout: 8))
        capture("Prayer")
        tap("prayer.eyes.direct")
        XCTAssertTrue(app.buttons["eyes.start"].waitForExistence(timeout: 5))
        capture("Eyes")
        // Keep the instructions open longer than the original short recording.
        XCTAssertFalse(app.buttons["prayer.amen"].waitForExistence(timeout: 21))
        tap("eyes.start")
        XCTAssertTrue(app.buttons["eyes.screen"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["prayer.amen"].waitForExistence(timeout: 26))
        XCTAssertEqual(app.staticTexts["prayer.phase"].label, "PRAYER COMPLETE")
        capture("Complete")
        tap("prayer.replay")
        XCTAssertTrue(app.buttons["prayer.toggle"].waitForExistence(timeout: 5))
    }

    func testUnavailableAudioCanRetry() {
        start(["-ribbonMissingAudio"])
        tap("tab.book")
        tap("bible.play")
        tap("chapter.retry")
        XCTAssertTrue(app.buttons["Use iOS voice"].waitForExistence(timeout: 8))
        capture("Retry")
    }

    func testSaveFromAudioBar() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LIVE_AUDIO"] == "1")
        start()
        tap("tab.book")
        tap("bible.play")
        let id = "chapter.save.PSA.23.1"
        tap(id)
        XCTAssertTrue(app.buttons[id].wait(for: \.label, toEqual: "Manage downloaded chapter", timeout: 35))
        capture("Saved")
        app.terminate()
        app.launchArguments += ["-ribbonMissingAudio", "-ribbonKeepTestAudio"]
        app.launch()
        tap("tab.book")
        tap("bible.play")
        XCTAssertTrue(app.buttons["chapter.verse.2"].firstMatch.wait(for: \.isSelected, toEqual: true, timeout: 16))
        capture("Offline")
    }
}
