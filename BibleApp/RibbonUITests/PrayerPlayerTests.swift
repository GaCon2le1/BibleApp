import XCTest

final class PrayerPlayerTests: XCTestCase {
    @MainActor private func today(shortTimer: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ribbonUITest", "-ribbonFullLayout", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if shortTimer { app.launchArguments += ["-ribbonShortSleepTimer", "-ribbonReduceMotion"] }
        app.launch()
        let skip = app.buttons["Skip for now"]
        XCTAssertTrue(skip.waitForExistence(timeout: 30))
        skip.tap()
        let anxious = app.buttons["mood.Anxious"]
        XCTAssertTrue(anxious.wait(for: \.isHittable, toEqual: true, timeout: 8))
        anxious.tap()
        XCTAssertTrue(app.staticTexts["prayer.reference"].wait(for: \.label, toEqual: "1 Peter 5:7", timeout: 5))
        return app
    }

    @MainActor private func capture(_ app: XCUIApplication, _ title: String) {
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = title
        image.lifetime = .keepAlways
        add(image)
    }

    @MainActor func testShortPrayerAndAmen() {
        let app = today()
        let quick = app.buttons["prayer.quick"]
        XCTAssertTrue(quick.label.contains("0:17"))
        capture(app, "Prayer-Today")
        quick.tap()
        let toggle = app.buttons["prayer.toggle"]
        XCTAssertTrue(toggle.wait(for: \.isHittable, toEqual: true, timeout: 8))
        toggle.tap()
        XCTAssertEqual(toggle.label, "Play")
        let words = app.staticTexts["prayer.words"]
        XCTAssertTrue(words.label.hasPrefix("Father,") || words.label.hasPrefix("I throw"), words.label)
        capture(app, "Prayer-Quick")
        let dim = app.buttons["Dim for prayer"]
        if dim.exists { dim.tap() }
        XCTAssertTrue(app.buttons["Use daylight"].waitForExistence(timeout: 4))
        capture(app, "Prayer-Night")
        app.buttons["Minimize prayer"].tap()
        let open = app.buttons["Open player"]
        XCTAssertTrue(open.waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons["daily.journey"].value as? String, "0 of 3 complete")
        open.tap()
        XCTAssertTrue(toggle.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["Use daylight"].exists)
        toggle.tap()
        let amen = app.buttons["prayer.amen"]
        XCTAssertTrue(amen.waitForExistence(timeout: 24))
        capture(app, "Prayer-Amen")
        amen.tap()
        XCTAssertTrue(quick.waitForExistence(timeout: 6))
        XCTAssertFalse(open.exists)
        XCTAssertEqual(app.buttons["daily.journey"].value as? String, "1 of 3 complete")
    }

    @MainActor func testGuidedSilence() {
        let app = today()
        app.buttons["prayer.guided"].tap()
        let reflect = app.buttons["Reflect"]
        XCTAssertTrue(reflect.waitForExistence(timeout: 7))
        reflect.tap()
        let stay = app.buttons["prayer.stay"]
        XCTAssertTrue(stay.waitForExistence(timeout: 22))
        capture(app, "Prayer-P6Breathing")
        stay.tap()
        XCTAssertEqual(app.buttons["prayer.toggle"].label, "Play")
        XCTAssertEqual(app.staticTexts["prayer.words"].label, "What is the worry that keeps returning?")
        capture(app, "Prayer-Silence")
        app.buttons["Repeat"].tap()
        XCTAssertTrue(stay.waitForNonExistence(timeout: 3))
        XCTAssertTrue(stay.waitForExistence(timeout: 10))
        app.buttons["Continue"].tap()
        XCTAssertTrue(stay.waitForNonExistence(timeout: 4))
        app.buttons["Jump to prayer"].tap()
        XCTAssertTrue(app.staticTexts["prayer.phase"].wait(for: \.label, toEqual: "PRAY", timeout: 5))
        app.buttons["prayer.end"].tap()
        XCTAssertTrue(app.buttons["daily.journey"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons["daily.journey"].value as? String, "0 of 3 complete")
    }

    @MainActor func testLibrary() {
        let app = today()
        let library = app.buttons["prayer.library"]
        app.revealTodayButton("prayer.library")
        library.tap()
        let grief = app.buttons["quick.Grieving"]
        XCTAssertTrue(grief.waitForExistence(timeout: 6))
        capture(app, "Prayer-Library")
        grief.tap()
        XCTAssertTrue(app.buttons["prayer.verse"].wait(for: \.label, toEqual: "Psalm 34:18", timeout: 8))
        app.buttons["prayer.end"].tap()
        XCTAssertTrue(app.buttons["prayer.quick"].waitForExistence(timeout: 5))
    }

    @MainActor func testSoundscapeAndRest() {
        let app = today()
        app.buttons["prayer.guided"].tap()
        let sounds = app.buttons["prayer.sounds"]
        XCTAssertTrue(sounds.waitForExistence(timeout: 6))
        sounds.tap()
        for name in ["ocean", "fire", "forest", "rain"] {
            let choice = app.buttons["sound." + name]
            XCTAssertTrue(choice.waitForExistence(timeout: 4))
            choice.tap()
            XCTAssertTrue(choice.isSelected, name)
        }
        app.sliders["Background"].adjust(toNormalizedSliderPosition: 0.42)
        app.sliders["Voice"].adjust(toNormalizedSliderPosition: 0.8)
        capture(app, "Prayer-Sounds")
        app.buttons["Done"].tap()
        XCTAssertTrue(sounds.waitForExistence(timeout: 4))
        XCTAssertEqual(sounds.value as? String, "Gentle rain")
        let timer = app.buttons["prayer.timer"]
        timer.tap()
        XCTAssertTrue(app.buttons["sleep.60"].waitForExistence(timeout: 4))
        capture(app, "Prayer-Sleep")
        app.buttons["sleep.20"].tap()
        XCTAssertTrue(app.buttons["Use daylight"].waitForExistence(timeout: 4))
        XCTAssertNotEqual(timer.value as? String, "Off")
        capture(app, "Prayer-Rain")
        app.buttons["prayer.end"].tap()
        let quick = app.buttons["prayer.quick"]
        XCTAssertTrue(quick.waitForExistence(timeout: 5))
        quick.tap()
        XCTAssertTrue(timer.waitForExistence(timeout: 5))
        XCTAssertEqual(timer.value as? String, "Off")
        XCTAssertEqual(sounds.value as? String, "Gentle rain")
        timer.tap()
        app.buttons["sleep.10"].tap()
        app.buttons["Minimize prayer"].tap()
        let mini = app.buttons["Open player"]
        XCTAssertTrue(mini.waitForExistence(timeout: 5))
        mini.tap()
        XCTAssertTrue(app.buttons["prayer.restToggle"].waitForExistence(timeout: 23))
        capture(app, "Prayer-Rest")
        app.buttons["prayer.restToggle"].tap()
        XCTAssertEqual(app.buttons["prayer.restToggle"].label, "Play")
        timer.tap()
        app.buttons["sleep.cancel"].tap()
        XCTAssertTrue(app.buttons["prayer.amen"].waitForExistence(timeout: 5))
        app.buttons["prayer.end"].tap()
        XCTAssertTrue(quick.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["daily.journey"].value as? String, "0 of 3 complete")
    }

    @MainActor func testPrayerTransitionsToRainInBackground() async throws {
        let app = today()
        app.buttons["prayer.quick"].tap()
        let toggle = app.buttons["prayer.toggle"]
        XCTAssertTrue(toggle.wait(for: \.isHittable, toEqual: true, timeout: 6))
        toggle.tap()
        app.buttons["prayer.sounds"].tap()
        app.buttons["sound.rain"].tap()
        app.buttons["Done"].tap()
        let timer = app.buttons["prayer.timer"]
        timer.tap()
        app.buttons["sleep.10"].tap()
        XCTAssertTrue(timer.waitForExistence(timeout: 4))
        XCTAssertEqual(timer.value as? String, "10:00")
        toggle.tap()
        XCUIDevice.shared.press(.home)
        // Let the entire 17-second prayer elapse with Ribbon off screen.
        try await Task.sleep(for: .seconds(18))
        XCTAssertEqual(app.state, .runningBackground)
        app.activate()
        let rest = app.buttons["prayer.restToggle"]
        XCTAssertTrue(rest.waitForExistence(timeout: 5))
        XCTAssertEqual(rest.label, "Pause")
        XCTAssertEqual(app.buttons["prayer.sounds"].value as? String, "Gentle rain")
        XCTAssertTrue((timer.value as? String)?.hasPrefix("9:") == true)
        app.buttons["prayer.end"].tap()
    }

    @MainActor func testVoiceOnlyRepeatsAndCancels() {
        let app = today()
        app.buttons["prayer.quick"].tap()
        app.buttons["prayer.sounds"].tap()
        app.buttons["sound.voice"].tap()
        app.buttons["Done"].tap()
        let timer = app.buttons["prayer.timer"]
        XCTAssertTrue(timer.waitForExistence(timeout: 6))
        timer.tap()
        app.buttons["sleep.10"].tap()
        let skip = app.buttons["Forward 5 seconds"]
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        for _ in 0..<3 { skip.tap() }
        let words = app.staticTexts["prayer.words"]
        XCTAssertTrue(words.wait(for: \.label, toEqual: "Father, you know every worry that I carry.", timeout: 6))
        XCTAssertFalse(app.buttons["prayer.amen"].exists)
        timer.tap()
        app.buttons["sleep.cancel"].tap()
        XCTAssertTrue(timer.waitForExistence(timeout: 5))
        XCTAssertEqual(timer.value as? String, "Off")
        app.buttons["prayer.end"].tap()
    }

    @MainActor func testSleepTimerExpiry() {
        let app = today(shortTimer: true)
        app.buttons["prayer.guided"].tap()
        let toggle = app.buttons["prayer.toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.tap()
        let timer = app.buttons["prayer.timer"]
        timer.tap()
        app.buttons["sleep.30"].tap()
        XCTAssertTrue(timer.waitForExistence(timeout: 4))
        XCTAssertEqual(timer.value as? String, "0:08")
        toggle.tap()
        XCTAssertTrue(app.buttons["prayer.amen"].waitForExistence(timeout: 14))
        XCTAssertFalse(toggle.exists)
        app.buttons["Listen again"].tap()
        XCTAssertTrue(timer.waitForExistence(timeout: 5))
        XCTAssertEqual(timer.value as? String, "Off")
        app.buttons["prayer.end"].tap()
        XCTAssertTrue(app.buttons["prayer.quick"].waitForExistence(timeout: 6))
    }
}

extension PrayerPlayerTests {
    @MainActor private func showLiveCard(_ app: XCUIApplication) {
        app.buttons["prayer.sounds"].tap()
        app.buttons["prayer.lockScreen"].tap()
        XCTAssertTrue(app.switches["live.words"].firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor func testPrayerLockControls() {
        let app = today()
        app.buttons["prayer.guided"].tap()
        XCTAssertTrue(app.buttons["prayer.sounds"].waitForExistence(timeout: 5))
        showLiveCard(app)
        app.buttons["live.pause"].tap()
        XCTAssertTrue(app.buttons["live.play"].waitForExistence(timeout: 4))
        capture(app, "Prayer-Controls")
        app.buttons["live.forward"].tap()
        app.buttons["live.back"].tap()
        app.switches["live.words"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["A moment of prayer"].waitForExistence(timeout: 3))
        capture(app, "Prayer-Private")
        app.buttons["live.pray"].tap()
        XCTAssertTrue(app.buttons["live.replay"].waitForExistence(timeout: 4))
        app.buttons["live.pause"].tap()
        app.buttons["Done"].tap()
        XCTAssertTrue(app.staticTexts["prayer.phase"].wait(for: \.label, toEqual: "PRAY", timeout: 4))
        XCTAssertEqual(app.buttons["prayer.toggle"].label, "Play")
        app.buttons["prayer.end"].tap()
    }

    @MainActor func testPrayerLockAmbience() {
        let app = today()
        app.buttons["prayer.quick"].tap()
        XCTAssertTrue(app.buttons["prayer.sounds"].waitForExistence(timeout: 5))
        app.buttons["prayer.sounds"].tap()
        app.buttons["sound.rain"].tap()
        app.buttons["Done"].tap()
        app.buttons["prayer.timer"].tap()
        app.buttons["sleep.10"].tap()
        showLiveCard(app)
        XCTAssertTrue(app.buttons["live.endSounds"].waitForExistence(timeout: 21))
        XCTAssertFalse(app.buttons["live.forward"].exists)
        app.buttons["live.pause"].tap()
        app.buttons["live.extend"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '19:'")).firstMatch.waitForExistence(timeout: 5))
        capture(app, "Prayer-Ambience")
        app.buttons["live.play"].tap()
        app.buttons["live.endSounds"].tap()
        XCTAssertTrue(app.buttons["prayer.amen"].waitForExistence(timeout: 6))
        app.buttons["prayer.end"].tap()
        XCTAssertTrue(app.buttons["daily.journey"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons["daily.journey"].value as? String, "0 of 3 complete")
    }

    @MainActor func testLiveActivityInNotificationCenter() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LIVE_ACTIVITY"] == "1")
        let app = today()
        app.buttons["prayer.guided"].tap()
        XCTAssertTrue(app.buttons["Minimize prayer"].waitForExistence(timeout: 6))
        app.buttons["Minimize prayer"].tap()
        XCTAssertTrue(app.buttons["Open player"].waitForExistence(timeout: 5))
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        openNotificationCenter(app)
        defer { XCUIDevice.shared.press(.home); app.activate() }
        let pause = springboard.buttons["Pause prayer"].firstMatch
        let found = pause.waitForExistence(timeout: 5)
        captureSystem("Prayer-Live")
        XCTAssertTrue(found)
        pause.tap()
        XCTAssertTrue(springboard.buttons["Resume prayer"].firstMatch.waitForExistence(timeout: 5))
        springboard.staticTexts.matching(NSPredicate(format: "label CONTAINS '1 Peter'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["prayer.toggle"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons["prayer.toggle"].label, "Play")
        app.buttons["prayer.end"].tap()
        XCTAssertTrue(app.buttons["prayer.quick"].waitForExistence(timeout: 6))
    }
}

extension PrayerPlayerTests {
    @MainActor private func captureSystem(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor private func openNotificationCenter(_ app: XCUIApplication) {
        let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.001))
        top.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.88)))
    }

    @MainActor func testSleepControlsInNotificationCenter() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LIVE_ACTIVITY"] == "1")
        let app = today()
        app.buttons["prayer.quick"].tap()
        XCTAssertTrue(app.buttons["prayer.sounds"].waitForExistence(timeout: 5))
        app.buttons["prayer.sounds"].tap()
        app.buttons["sound.rain"].tap()
        app.buttons["Done"].tap()
        app.buttons["prayer.timer"].tap()
        app.buttons["sleep.10"].tap()
        XCTAssertTrue(app.buttons["Use daylight"].waitForExistence(timeout: 5))
        openNotificationCenter(app)
        defer { XCUIDevice.shared.press(.home); app.activate() }
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let stop = board.buttons["End sounds"].firstMatch
        let shown = stop.waitForExistence(timeout: 26)
        captureSystem("Prayer-SleepSystem")
        XCTAssertTrue(shown)
        board.buttons["Add 10 minutes"].firstMatch.tap()
        board.buttons["Pause prayer"].firstMatch.tap()
        XCTAssertTrue(board.buttons["Resume prayer"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(board.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '19:'")).firstMatch.waitForExistence(timeout: 5))
        captureSystem("Prayer-RainLive")
        board.buttons["Resume prayer"].firstMatch.tap()
        XCTAssertTrue(board.buttons["Pause prayer"].firstMatch.waitForExistence(timeout: 5))
        stop.tap()
        XCTAssertTrue(stop.waitForNonExistence(timeout: 6))
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(app.buttons["prayer.amen"].waitForExistence(timeout: 6))
        app.buttons["prayer.end"].tap()
    }

    @MainActor func testPrayerOnDynamicIsland() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LIVE_ACTIVITY"] == "1")
        let app = today()
        app.buttons["prayer.guided"].tap()
        XCTAssertTrue(app.buttons["prayer.toggle"].waitForExistence(timeout: 6))
        XCUIDevice.shared.press(.home)
        defer { app.activate() }
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        try await Task.sleep(for: .seconds(2))
        captureSystem("Prayer-Compact")
        let origin = board.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: board.frame.midX, dy: 31)).press(forDuration: 1)
        let pause = board.buttons["Pause prayer"].firstMatch
        let visible = pause.waitForExistence(timeout: 3)
        captureSystem("Prayer-Island")
        XCTAssertTrue(visible)
        pause.tap()
        XCTAssertTrue(board.buttons["Resume prayer"].firstMatch.waitForExistence(timeout: 4))
        app.activate()
        XCTAssertEqual(app.buttons["prayer.toggle"].label, "Play")
        app.buttons["prayer.end"].tap()
        XCTAssertTrue(app.buttons["prayer.quick"].waitForExistence(timeout: 6))
    }
}
