import XCTest

@MainActor
final class PlaybackReliabilityTests: XCTestCase {
    private let app = XCUIApplication()
    private func start(_ flags: [String] = []) {
        continueAfterFailure = false
        let suite = UUID().uuidString
        app.launchEnvironment["RIBBON_PLAYLIST_TEST"] = suite
        app.launchEnvironment["RIBBON_PRAYER_TEST_SUITE"] = suite
        app.launchArguments = ["-ribbonUITest", "-AppleLocale", "en_US", "-AppleLanguages", "(en)",
                               "-ribbon.reader.focus", "NO", "-ribbonReduceMotion"] + flags
        app.launch()
        tap("intro.skip")
    }

    private func tap(_ id: String) {
        let item = app.buttons[id].firstMatch
        XCTAssertTrue(item.wait(for: \.isHittable, toEqual: true, timeout: 10), id)
        item.tap()
    }

    private func outage() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LIVE_AUDIO"] == "1")
        start(["-ribbonTransientChapterFailure"])
        tap("tab.book")
        tap("bible.play")
        XCTAssertTrue(app.staticTexts["chapter.slow"].waitForExistence(timeout: 20))
    }

    func testReconnectKeepsVerse() throws {
        try outage()
        XCTAssertTrue(app.staticTexts["chapter.slow"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.buttons["chapter.verse.2"].firstMatch.wait(for: \.isSelected, toEqual: true, timeout: 16))
        XCTAssertTrue(app.buttons["Pause chapter"].exists)
    }

    func testRepeatedFailuresOfferManualRetry() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LIVE_AUDIO"] == "1")
        start(["-ribbonRepeatedChapterFailure"])
        tap("tab.book")
        tap("bible.play")
        XCTAssertTrue(app.buttons["chapter.retry"].waitForExistence(timeout: 42))
        XCTAssertTrue(app.buttons["Use iOS voice"].exists)
        tap("chapter.retry")
        XCTAssertTrue(app.buttons["chapter.verse.2"].firstMatch.wait(for: \.isSelected, toEqual: true, timeout: 18))
    }

    func testPauseCancelsReconnect() async throws {
        try outage()
        let pause = app.buttons["Pause chapter"]
        XCTAssertTrue(pause.isHittable)
        pause.tap()
        try await Task.sleep(for: .seconds(4))
        XCTAssertTrue(app.buttons["Play chapter"].exists)
        XCTAssertFalse(app.buttons["Forward 15 seconds"].isEnabled)
        tap("Play chapter")
        XCTAssertTrue(app.buttons["chapter.verse.2"].firstMatch.wait(for: \.isSelected, toEqual: true, timeout: 16))
    }

    func testChapterResumeAcrossRelaunch() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LIVE_AUDIO"] == "1")
        start(["-ribbonPersistAudioPosition"])
        let elapsed = app.staticTexts["chapter.elapsed"]
        for pass in 1...2 {
            tap("tab.book")
            tap("bible.play")
            XCTAssertTrue(app.staticTexts["chapter.duration"].wait(for: \.label, toEqual: "0:43", timeout: 18))
            tap("Pause chapter")
            if pass == 1 {
                tap("Forward 15 seconds")
                XCTAssertTrue(elapsed.label.hasPrefix("0:1"), elapsed.label)
                app.terminate()
                app.launch()
            } else {
                XCTAssertTrue(elapsed.label.hasPrefix("0:1"), elapsed.label)
            }
        }
    }

    func testLargeTextChapterControls() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LIVE_AUDIO"] == "1")
        start(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        tap("tab.book")
        tap("bible.play")
        XCTAssertTrue(app.staticTexts["chapter.duration"].wait(for: \.label, toEqual: "0:43", timeout: 24))
        tap("Pause chapter")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "RibbonP3-LargeChapter"
        shot.lifetime = .keepAlways
        add(shot)
        for name in ["Play chapter", "Back 15 seconds", "Forward 15 seconds", "chapter.more", "chapter.minimize"] {
            let button = app.buttons[name].firstMatch
            XCTAssertTrue(button.isHittable, name)
            XCTAssertGreaterThanOrEqual(button.frame.height, 44, name)
            XCTAssertGreaterThanOrEqual(button.frame.width, 44, name)
        }
    }

    func testPlayerCycles() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_PROFILE_AUDIO"] == "1")
        start()
        tap("mood.Anxious")
        for index in 1...10 {
            tap("prayer.guided")
            tap("Minimize prayer")
            tap("mini.open")
            tap("prayer.end")
            print("RibbonCycles \(index)")
        }
    }

    func testThirtyMinuteBackgroundTimer() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LONG_AUDIO"] == "1")
        executionTimeAllowance = 2100
        start()
        tap("mood.Anxious")
        tap("prayer.quick")
        tap("prayer.toggle")
        tap("prayer.sounds")
        tap("sound.rain")
        tap("Done")
        tap("prayer.timer")
        tap("sleep.30")
        let timer = app.buttons["prayer.timer"]
        XCTAssertTrue(timer.waitForExistence(timeout: 6))
        XCTAssertEqual(timer.value as? String, "30:00")
        tap("prayer.toggle")
        XCUIDevice.shared.press(.home)
        let start = ContinuousClock.now
        for minute in [1, 5, 10, 15, 20, 25, 29] {
            try await Task.sleep(until: start.advanced(by: .seconds(minute * 60)), clock: .continuous)
            XCTAssertEqual(app.state, .runningBackground)
            print("RibbonBackground minute \(minute)")
        }
        app.activate()
        XCTAssertTrue(app.buttons["prayer.restToggle"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["prayer.amen"].waitForExistence(timeout: 68))
        XCTAssertFalse(app.buttons["prayer.restToggle"].exists)
    }
}
