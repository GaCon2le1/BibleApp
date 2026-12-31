import XCTest

final class RibbonUITests: XCTestCase {
    @MainActor
    private func launch(reducedMotion: Bool = false, missingAudio: Bool = false,
                        autoplay: Bool = false, shortTimer: Bool = false, keepAudio: Bool = false,
                        autoFocus: Bool = true) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ribbonUITest", "-ribbonFullLayout", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if !autoFocus { app.launchArguments += ["-ribbon.reader.focus", "NO"] }
        if keepAudio { app.launchArguments.append("-ribbonKeepTestAudio") }
        if reducedMotion { app.launchArguments.append("-ribbonReduceMotion") }
        if shortTimer { app.launchArguments.append("-ribbonShortSleepTimer") }
        if missingAudio { app.launchArguments.append("-ribbonMissingAudio") }
        if autoplay { app.launchArguments += ["-ribbon.reader.autoplay", "YES"] }
        app.launch()
        return app
    }

    @MainActor
    private func openKJV(_ app: XCUIApplication) {
        let skip = app.buttons["Skip for now"]
        XCTAssertTrue(skip.waitForExistence(timeout: 25))
        skip.tap()
        app.buttons["tab.book"].tap()
        app.buttons["bible.translation"].tap()
        app.buttons["King James Version"].firstMatch.tap()
        let play = app.buttons["bible.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 6))
        XCTAssertTrue(play.label.contains("KJV"))
        play.tap()
    }

    @MainActor
    func testMissingRecordingOffersVoiceAndRetry() {
        let app = launch(missingAudio: true)
        openKJV(app)
        let retry = app.buttons["Retry"]
        XCTAssertTrue(retry.waitForExistence(timeout: 10))
        retry.tap()
        let voice = app.buttons["Use iOS voice"]
        XCTAssertTrue(voice.waitForExistence(timeout: 10))
        voice.tap()
        XCTAssertTrue(app.buttons["Stop reading"].waitForExistence(timeout: 5))
        app.buttons["Stop reading"].tap()
        XCTAssertTrue(app.buttons["Listen to KJV chapter"].exists)
        app.buttons["reader.chapter"].tap()
        app.buttons["Berean Standard Bible"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Read aloud"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["Close chapter audio"].exists)
    }

    @MainActor
    func testLiveAudioFocusMode() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LIVE_AUDIO"] == "1")
        let app = launch()
        openKJV(app)
        let tools = app.buttons["chapter.mode"]
        let pause = app.buttons["Pause chapter"]
        let slider = app.sliders["Chapter position"]
        XCTAssertTrue(slider.waitForExistence(timeout: 8))
        XCTAssertTrue(slider.wait(for: \.isEnabled, toEqual: true, timeout: 20))
        pause.tap()
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.10, dy: 0.5)).tap()
        XCTAssertTrue(tools.waitForExistence(timeout: 5))
        app.buttons["Play chapter"].tap()
        XCTAssertTrue(tools.waitForNonExistence(timeout: 10))
        XCTAssertFalse(pause.exists)
        XCTAssertFalse(slider.exists)
        let focused = XCTAttachment(screenshot: app.screenshot())
        focused.name = "KJV-Focus"
        focused.lifetime = .keepAlways
        add(focused)

        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.46)).tap()
        XCTAssertTrue(tools.waitForExistence(timeout: 3))
        XCTAssertTrue(pause.exists)
        XCTAssertTrue(tools.waitForNonExistence(timeout: 9))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.46)).tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 3))
        pause.tap()
        XCTAssertTrue(tools.waitForExistence(timeout: 3))
    }

    @MainActor
    func testLiveKJVPlayback() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LIVE_AUDIO"] == "1",
                          "Opt in to streaming from the production KJV endpoint.")
        // Waiting for verse 5 can exceed the seven-second auto-hide delay.
        // testLiveAudioFocusMode covers the automatic transition separately.
        let app = launch(autoplay: true, autoFocus: false)
        openKJV(app)
        func expectSpoken(_ reference: String, timeout: TimeInterval = 5) {
            let verse = app.buttons.matching(NSPredicate(
                format: "label BEGINSWITH %@ AND value == %@", reference + ".", "Current verse"
            )).firstMatch
            XCTAssertTrue(verse.waitForExistence(timeout: timeout), "Expected audio focus on \(reference)")
            XCTAssertTrue(verse.wait(for: \.isHittable, toEqual: true, timeout: 3), "Scroll to \(reference)")
            XCTAssertTrue(verse.isSelected)
        }
        let elapsed = app.staticTexts["chapter.elapsed"]
        let duration = app.staticTexts["chapter.duration"]
        XCTAssertTrue(elapsed.waitForExistence(timeout: 8))
        XCTAssertTrue(duration.wait(for: \.label, toEqual: "0:43", timeout: 20))
        let pause = app.buttons["Pause chapter"]
        pause.tap()
        let play = app.buttons["Play chapter"]
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        let slider = app.sliders["Chapter position"]
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.10, dy: 0.5)).tap()
        expectSpoken("Psalm 23:1", timeout: 15)
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.10, dy: 0.5))
            .press(forDuration: 0.15, thenDragTo: slider.coordinate(withNormalizedOffset: CGVector(dx: 0.20, dy: 0.5)))
        expectSpoken("Psalm 23:2")
        let before = elapsed.label
        app.buttons["Forward 15 seconds"].tap()
        app.buttons["Forward 15 seconds"].tap()
        XCTAssertNotEqual(elapsed.label, before)
        expectSpoken("Psalm 23:6")
        app.buttons["Back 15 seconds"].tap()
        expectSpoken("Psalm 23:4")
        let saved = elapsed.label
        XCTAssertNotEqual(saved, before)
        app.buttons["Close chapter audio"].tap()
        XCTAssertTrue(slider.waitForNonExistence(timeout: 5))
        app.buttons["Listen to KJV chapter"].tap()
        XCTAssertTrue(duration.wait(for: \.label, toEqual: "0:43", timeout: 20))
        XCTAssertTrue(elapsed.label.hasPrefix("0:2"), "Expected resume around 23s, got \(elapsed.label)")
        expectSpoken("Psalm 23:4")
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "KJV-Psalm-23"
        capture.lifetime = .keepAlways
        add(capture)
        let old = elapsed.label
        let advancing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", old),
                                                  object: elapsed)
        XCTAssertEqual(XCTWaiter.wait(for: [advancing], timeout: 8), .completed)
        expectSpoken("Psalm 23:5", timeout: 8)
        app.buttons["reader.chapter"].tap()
        app.buttons["Next audio chapter"].tap()
        XCTAssertTrue(app.buttons["reader.chapter"].wait(for: \.label, toEqual: "Psalm 24, KJV", timeout: 6))
        XCTAssertTrue(pause.waitForExistence(timeout: 6))
        XCTAssertTrue(duration.wait(for: \.label, toEqual: "1:02", timeout: 20))
        pause.tap()
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        expectSpoken("Psalm 24:10")
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5)).tap()
        play.tap()
        app.swipeRight()
        XCTAssertTrue(app.buttons["reader.chapter"].wait(for: \.label, toEqual: "Psalm 23, KJV", timeout: 6))
        XCTAssertTrue(duration.wait(for: \.label, toEqual: "0:43", timeout: 20))
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["reader.chapter"].wait(for: \.label, toEqual: "Psalm 24, KJV", timeout: 15))
        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        app.buttons["reader.chapter"].tap()
        app.buttons["Previous audio chapter"].tap()
        XCTAssertTrue(app.buttons["reader.chapter"].wait(for: \.label, toEqual: "Psalm 23, KJV", timeout: 6))
        app.buttons["reader.chapter"].tap()
        app.buttons["Berean Standard Bible"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Read aloud"].waitForExistence(timeout: 6))
        XCTAssertFalse(slider.exists)
    }

    @MainActor
    func testLiveLongKJVChapter() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LIVE_AUDIO"] == "1")
        let app = launch(reducedMotion: true)
        XCTAssertTrue(app.buttons["Skip for now"].waitForExistence(timeout: 25))
        app.buttons["Skip for now"].tap()
        app.buttons["tab.book"].tap()
        app.buttons["bible.translation"].tap()
        app.buttons["King James Version"].firstMatch.tap()
        app.buttons["Search the Bible"].tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.tap()
        field.typeText("Psalm 119:1")
        let first = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Psalm 119:1")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        first.tap()
        let listen = app.buttons["Listen to KJV chapter"]
        XCTAssertTrue(listen.waitForExistence(timeout: 10))
        listen.tap()
        let slider = app.sliders["Chapter position"]
        XCTAssertTrue(slider.waitForExistence(timeout: 8))
        XCTAssertTrue(slider.wait(for: \.isEnabled, toEqual: true, timeout: 20))
        app.buttons["Pause chapter"].tap()
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        let lastLines = app.buttons.matching(NSPredicate(
            format: "label BEGINSWITH %@ AND value == %@", "Psalm 119:17", "Current verse"
        )).firstMatch
        XCTAssertTrue(lastLines.waitForExistence(timeout: 10))
        XCTAssertTrue(lastLines.isHittable)
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "KJV-Psalm-119"
        capture.lifetime = .keepAlways
        add(capture)
    }

    @MainActor
    func testDailyReadingAndLibrary() {
        let app = launch()

        @discardableResult
        func button(_ name: String, timeout: TimeInterval = 6) -> XCUIElement {
            let item = app.buttons[name].firstMatch
            XCTAssertTrue(item.waitForExistence(timeout: timeout), "Missing button \(name)")
            return item
        }

        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }

        let skip = button("Skip for now", timeout: 25)
        capture("01-Onboarding")
        skip.tap()

        let anxious = button("mood.Anxious")
        if !anxious.isHittable { app.swipeUp() }
        anxious.tap()
        XCTAssertTrue(app.staticTexts["FOR AN ANXIOUS HEART"].waitForExistence(timeout: 5))
        let savedReference = button("daily.reference").label.components(separatedBy: " · ").first!
        capture("02-Today")
        let save = button("daily.save")
        app.revealTodayButton("daily.save")
        save.tap()
        XCTAssertEqual(save.label, "Remove bookmark")

        let prayer = button("daily.prayer")
        app.revealTodayButton("daily.prayer")
        prayer.tap()
        let amen = button("Amen")
        capture("03-Prayer")
        amen.tap()

        app.revealTodayButton("daily.read")
        button("daily.read").tap()
        let back = button("Back")
        button("Reading preferences")
        capture("04-Reader")
        back.tap()

        button("tab.book").tap()
        button("Search the Bible")
        capture("05-Bible")

        button("tab.pic").tap()
        let widgets = button("Widgets")
        button("Wallpaper settings")
        capture("06-Personalize")
        widgets.tap()
        button("Widget settings")
        capture("07-Widgets")

        button("tab.faith").tap()
        let saved = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Saved verses")).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 6))
        capture("08-My-Faith")
        if !saved.isHittable { app.swipeUp() }
        saved.tap()
        button("Remove \(savedReference) from saved verses")
        capture("09-Saved-verses")
        button("Close").tap()

        let journey = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Finding Peace")).firstMatch
        XCTAssertTrue(journey.waitForExistence(timeout: 6))
        journey.tap()
        button("Day 1")
        capture("10-Finding-Peace")
        button("Complete day 1").tap()
        XCTAssertTrue(journey.waitForExistence(timeout: 6))
        journey.tap()
        button("Complete day 2")
    }

    @MainActor
    func testSearchAndAnnotate() {
        let app = launch()
        let skip = app.buttons["Skip for now"]
        XCTAssertTrue(skip.waitForExistence(timeout: 25))
        skip.tap()
        app.buttons["tab.book"].tap()
        app.buttons["Search the Bible"].tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.tap()
        field.typeText("John 3:16")
        let result = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "John 3:16")).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 8))
        result.tap()
        let highlight = app.buttons["Highlight"]
        XCTAssertTrue(highlight.waitForExistence(timeout: 8))
        highlight.tap()
        XCTAssertTrue(highlight.isSelected)
        app.buttons["Note"].tap()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        editor.tap()
        editor.typeText("Read again with family")
        let saveNote = app.navigationBars.buttons["Save"]
        XCTAssertTrue(saveNote.waitForExistence(timeout: 8))
        saveNote.tap()
        XCTAssertTrue(editor.waitForNonExistence(timeout: 8))
        let back = app.buttons["Back"]
        back.tap()
        XCTAssertTrue(back.waitForNonExistence(timeout: 8))
        app.buttons["tab.faith"].tap()
        let notes = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Notes & highlights")).firstMatch
        XCTAssertTrue(notes.waitForExistence(timeout: 8))
        notes.tap()
        let note = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Read again with family")).firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 8))
        XCTAssertTrue(note.label.localizedCaseInsensitiveContains("John 3:16"))
    }
}

extension RibbonUITests {
    @MainActor
    func testTodayRotationAndPrayerPeriods() {
        let app = launch()
        let skip = app.buttons["Skip for now"]
        XCTAssertTrue(skip.waitForExistence(timeout: 25))
        skip.tap()
        let sky = app.buttons["daily.sky"]
        let originalSky = sky.label
        let anxious = app.buttons["mood.Anxious"]
        anxious.tap()
        let reference = app.buttons["daily.reference"].firstMatch
        var visited = Set([reference.label])
        for _ in 0..<5 {
            app.revealTodayButton("Another verse")
            app.buttons["Another verse"].tap()
            XCTAssertTrue(visited.insert(reference.label).inserted)
        }
        let last = reference.label
        app.revealTodayButton("mood.Anxious")
        anxious.tap()
        XCTAssertEqual(reference.label, last)

        let card = app.buttons["daily.prayer"]
        app.revealTodayButton("daily.prayer")
        card.tap()
        let words = app.staticTexts["daily.words"]
        XCTAssertTrue(words.waitForExistence(timeout: 5))
        let initial = words.label
        let amen = app.buttons["Amen"]
        amen.tap()
        XCTAssertTrue(amen.waitForNonExistence(timeout: 5))
        card.tap()
        XCTAssertTrue(app.buttons["Prayed today"].waitForExistence(timeout: 5))
        XCTAssertEqual(words.label, initial)
        app.buttons["Close"].tap()
        XCTAssertTrue(words.waitForNonExistence(timeout: 5))
        if !sky.isHittable { app.swipeDown() }
        XCTAssertTrue(sky.wait(for: \.isHittable, toEqual: true, timeout: 5))
        sky.tap()
        XCTAssertNotEqual(sky.label, originalSky)
        XCTAssertEqual(reference.label, last)
        app.revealTodayButton("daily.prayer")
        card.tap()
        XCTAssertTrue(amen.waitForExistence(timeout: 5))
        XCTAssertNotEqual(words.label, initial)
    }

    @MainActor
    func testMotionAcrossTabs() {
        let app = launch()
        let skip = app.buttons["Skip for now"]
        XCTAssertTrue(skip.waitForExistence(timeout: 25))
        skip.tap()
        let thankful = app.buttons["mood.Thankful"]
        if !thankful.isHittable { app.swipeUp() }
        thankful.tap()
        XCTAssertTrue(thankful.isSelected)
        app.buttons["mood.Anxious"].tap()
        // Psalm 23:2 may itself be the daily verse. In that case the next
        // Anxious selection on a fresh profile is Psalm 46:1.
        let alternative = app.buttons["daily.reference"].firstMatch.label.hasPrefix("Psalm 46:1")
        let bookmark = app.buttons["daily.save"]
        app.revealTodayButton("daily.save")
        bookmark.tap()
        XCTAssertEqual(bookmark.label, "Remove bookmark")

        let sky = app.buttons["daily.sky"]
        app.revealTodayButton("daily.sky")
        let previousSky = sky.label
        sky.tap()
        XCTAssertNotEqual(sky.label, previousSky)
        app.revealTodayButton("daily.prayer")
        app.buttons["daily.prayer"].tap()
        let amen = app.buttons["Amen"]
        XCTAssertTrue(amen.waitForExistence(timeout: 6))
        amen.tap()
        XCTAssertTrue(amen.waitForNonExistence(timeout: 6))
        sky.tap()
        app.revealTodayButton("daily.read")
        app.buttons["daily.read"].tap()
        let highlight = app.buttons["Highlight"]
        XCTAssertTrue(highlight.waitForExistence(timeout: 6))
        highlight.tap()
        XCTAssertTrue(highlight.isSelected)
        app.swipeLeft()
        XCTAssertTrue(app.staticTexts[alternative ? "Psalm 47" : "Psalm 24"].firstMatch.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", alternative ? "Psalm 47:1." : "Psalm 24:1.")).firstMatch.exists)
        app.swipeRight()
        XCTAssertTrue(app.staticTexts[alternative ? "Psalm 46" : "Psalm 23"].firstMatch.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", alternative ? "Psalm 46:1." : "Psalm 23:2.")).firstMatch.exists)
        app.buttons["Back"].tap()

        app.buttons["tab.book"].tap()
        app.buttons["New Testament"].tap()
        XCTAssertTrue(app.buttons["Matthew"].firstMatch.waitForExistence(timeout: 6))
        app.buttons["Old Testament"].tap()
        app.buttons["Genesis"].firstMatch.tap()
        let chapter = app.buttons["Genesis 1"].firstMatch
        XCTAssertTrue(chapter.waitForExistence(timeout: 6))
        chapter.tap()
        let back = app.buttons["Back"]
        XCTAssertTrue(back.waitForExistence(timeout: 6))
        back.tap()
        app.buttons["tab.pic"].tap()
        let next = app.buttons["Next theme"]
        XCTAssertTrue(next.waitForExistence(timeout: 6))
        let name = app.staticTexts["theme.name"]
        let initial = name.label
        next.tap()
        let second = name.label
        XCTAssertNotEqual(second, initial)
        app.buttons["Previous theme"].tap()
        XCTAssertEqual(name.label, initial)
        app.swipeLeft()
        XCTAssertEqual(name.label, second)
        app.swipeRight()
        XCTAssertEqual(name.label, initial)
        app.buttons["Widgets"].tap()
        app.buttons["Small"].tap()
        app.buttons["Medium"].tap()
        app.buttons["tab.faith"].tap()
        let journey = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Finding Peace")).firstMatch
        XCTAssertTrue(journey.waitForExistence(timeout: 6))
        journey.tap()
        let complete = app.buttons["Complete day 1"]
        XCTAssertTrue(complete.waitForExistence(timeout: 6))
        complete.tap()
        XCTAssertTrue(complete.waitForNonExistence(timeout: 6))
        XCTAssertTrue(journey.waitForExistence(timeout: 6))
        XCTAssertTrue(journey.label.contains("DAY 2"))
    }

    @MainActor
    func testReducedMotionActions() {
        let app = launch(reducedMotion: true)
        let skip = app.buttons["Skip for now"]
        XCTAssertTrue(skip.waitForExistence(timeout: 25))
        skip.tap()
        app.buttons["mood.Anxious"].tap()
        app.revealTodayButton("daily.save")
        app.buttons["daily.save"].tap()
        XCTAssertEqual(app.buttons["daily.save"].label, "Remove bookmark")
        app.revealTodayButton("daily.prayer")
        app.buttons["daily.prayer"].tap()
        let amen = app.buttons["Amen"]
        XCTAssertTrue(amen.waitForExistence(timeout: 6))
        amen.tap()
        XCTAssertTrue(amen.waitForNonExistence(timeout: 6))
        app.buttons["tab.book"].tap()
        app.buttons["Genesis"].firstMatch.tap()
        let chapter = app.buttons["Genesis 1"].firstMatch
        XCTAssertTrue(chapter.waitForExistence(timeout: 6))
        chapter.tap()
        let highlight = app.buttons["Highlight"]
        XCTAssertTrue(highlight.waitForExistence(timeout: 6))
        highlight.tap()
        XCTAssertTrue(highlight.isSelected)
        app.buttons["Back"].tap()
        app.buttons["tab.pic"].tap()
        app.buttons["Next theme"].tap()
        app.buttons["Previous theme"].tap()
        app.buttons["tab.faith"].tap()
        XCTAssertTrue(app.buttons["tab.faith"].isSelected)
    }
}

extension RibbonUITests {
    @MainActor private func streamingPsalm(autoplay: Bool = false, shortTimer: Bool = false) throws -> XCUIApplication {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LIVE_AUDIO"] == "1")
        let app = launch(autoplay: autoplay, shortTimer: shortTimer)
        openKJV(app)
        let loop = app.buttons["chapter.loop"]
        XCTAssertTrue(loop.wait(for: \.isEnabled, toEqual: true, timeout: 20))
        app.buttons["Pause chapter"].tap()
        app.buttons["chapter.verses"].tap()
        app.buttons["chapter.jump.2"].tap()
        XCTAssertTrue(app.buttons["Pause chapter"].waitForExistence(timeout: 6))
        app.buttons["Pause chapter"].tap()
        XCTAssertTrue(app.buttons["chapter.verse.2"].wait(for: \.isSelected, toEqual: true, timeout: 6))
        return app
    }

    @MainActor private func captureAudio(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Bible-" + name
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor func testChapterScenes() throws {
        let app = try streamingPsalm()
        captureAudio(app, "ReadAlong")
        let mode = app.buttons["chapter.mode"]
        let time = app.staticTexts["chapter.elapsed"].label
        mode.tap()
        let current = app.buttons["chapter.current"]
        XCTAssertTrue(current.waitForExistence(timeout: 4))
        XCTAssertTrue(current.label.contains("Psalm 23:2"))
        XCTAssertEqual(app.staticTexts["chapter.elapsed"].label, time)
        captureAudio(app, "Immersive")
        app.buttons["chapter.focus"].tap()
        XCTAssertTrue(mode.waitForNonExistence(timeout: 3))
        captureAudio(app, "Focus")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.46)).tap()
        XCTAssertTrue(mode.waitForExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["chapter.elapsed"].label, time)
        app.buttons["chapter.scene"].tap()
        captureAudio(app, "Scenes")
        app.buttons["scene.rain"].tap()
        let sound = app.buttons["chapter.sound"]
        XCTAssertEqual(sound.value as? String, "Gentle rain")
        sound.tap()
        app.buttons["chapter.sound.ocean"].tap()
        captureAudio(app, "Sound")
        app.buttons["chapter.done"].tap()
        app.buttons["chapter.scene"].tap()
        app.buttons["scene.forest"].tap()
        XCTAssertEqual(sound.value as? String, "Ocean waves")
        app.buttons["chapter.speed"].tap()
        captureAudio(app, "Speed")
        app.buttons["chapter.rate.150"].tap()
        XCTAssertEqual(app.buttons["chapter.speed"].label, "1.5×")
        app.buttons["Next verse"].tap()
        XCTAssertTrue(app.buttons["Pause chapter"].waitForExistence(timeout: 4))
        XCTAssertTrue(current.label.contains("Psalm 23:3"))
        mode.tap()
        XCTAssertTrue(app.buttons["chapter.verse.3"].wait(for: \.isSelected, toEqual: true, timeout: 3))
        XCTAssertTrue(app.buttons["Pause chapter"].exists)
        app.buttons["Close chapter audio"].tap()
    }

    @MainActor func testChapterVerseLoop() throws {
        let app = try streamingPsalm()
        app.buttons["chapter.speed"].tap()
        app.buttons["chapter.rate.200"].tap()
        app.buttons["chapter.verse.2"].press(forDuration: 0.8)
        let run = app.buttons["chapter.loop.start"]
        XCTAssertTrue(run.waitForExistence(timeout: 4))
        app.buttons["chapter.loop.to.1"].tap()
        captureAudio(app, "Loop")
        run.tap()
        let loop = app.buttons["chapter.loop"]
        XCTAssertTrue(loop.wait(for: \.label, toEqual: "2/3", timeout: 7))
        XCTAssertTrue(loop.wait(for: \.label, toEqual: "3/3", timeout: 5))
        XCTAssertTrue(app.buttons["Play chapter"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["chapter.verse.1"].isSelected)
        XCTAssertEqual(app.buttons["chapter.verses"].label, "Loop complete")
        loop.tap()
        app.buttons["chapter.loop.from.6"].tap()
        app.buttons["chapter.loop.gap.3"].tap()
        run.tap()
        let quiet = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Quiet'")).firstMatch
        XCTAssertTrue(quiet.waitForExistence(timeout: 10))
        app.buttons["Pause chapter"].tap()
        XCTAssertTrue(app.buttons["Play chapter"].waitForExistence(timeout: 4))
        app.buttons["chapter.verse.5"].tap()
        XCTAssertTrue(app.buttons["Pause chapter"].waitForExistence(timeout: 4))
        XCTAssertEqual(loop.label, "Loop")
        XCTAssertTrue(app.buttons["chapter.verse.5"].isSelected)
        app.buttons["Close chapter audio"].tap()
    }

    @MainActor func testChapterManualScroll() throws {
        let app = try streamingPsalm()
        app.buttons["chapter.verse.2"].tap()
        app.swipeUp(velocity: .slow)
        let follow = app.buttons["chapter.follow"]
        XCTAssertTrue(follow.waitForExistence(timeout: 5))
        captureAudio(app, "Follow")
        follow.tap()
        XCTAssertTrue(follow.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Pause chapter"].exists)
        app.buttons["Close chapter audio"].tap()
    }
}

extension RibbonUITests {
    @MainActor func testGlobalChapterPlayer() throws {
        let app = try streamingPsalm()
        let timer = app.buttons["chapter.timer"]
        app.buttons["chapter.mode"].tap()
        timer.tap()
        XCTAssertTrue(app.buttons["chapter.sleep.60"].waitForExistence(timeout: 4))
        captureAudio(app, "Sleep")
        app.buttons["chapter.sleep.15"].tap()
        XCTAssertTrue(timer.waitForExistence(timeout: 4))
        XCTAssertEqual(timer.value as? String, "15:00")
        captureAudio(app, "Countdown")
        app.buttons["chapter.minimize"].tap()
        let mini = app.buttons["mini.open"]
        XCTAssertTrue(mini.waitForExistence(timeout: 6))
        XCTAssertTrue((mini.value as? String)?.contains("Psalm 23, Verse 2") == true)
        let play = app.buttons["mini.play"]
        XCTAssertEqual(play.label, "Play")
        play.tap()
        for tab in ["tab.sun", "tab.pic", "tab.faith", "tab.book"] {
            app.buttons[tab].tap()
            XCTAssertTrue(app.buttons[tab].isSelected)
            XCTAssertEqual(play.label, "Pause")
            XCTAssertTrue(mini.isHittable)
            if tab == "tab.sun" { captureAudio(app, "MiniToday") }
        }
        captureAudio(app, "MiniBible")
        play.tap()
        let miniTimer = app.buttons["mini.timer"]
        let time = try XCTUnwrap(miniTimer.value as? String)
        XCTAssertNotEqual(time, "15:00")
        mini.tap()
        XCTAssertTrue(app.buttons["chapter.current"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["Play chapter"].exists)
        XCTAssertEqual(timer.value as? String, time)
        app.buttons["chapter.minimize"].tap()
        miniTimer.tap()
        app.buttons["chapter.sleep.cancel"].tap()
        XCTAssertTrue(miniTimer.waitForExistence(timeout: 4))
        XCTAssertEqual(miniTimer.value as? String, "Off")
        app.buttons["mini.close"].tap()
        XCTAssertTrue(mini.waitForNonExistence(timeout: 4))
    }

    @MainActor func testGlobalTimerEndOverridesAutoplay() throws {
        let app = try streamingPsalm(autoplay: true)
        app.buttons["chapter.timer"].tap()
        app.buttons["chapter.sleep.end"].tap()
        app.sliders["Chapter position"].coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        app.buttons["Play chapter"].tap()
        app.buttons["chapter.minimize"].tap()
        let mini = app.buttons["mini.open"]
        let ended = app.buttons.matching(NSPredicate(format: "identifier == 'mini.open' AND value == 'Psalm 23, Finished'")).firstMatch
        XCTAssertTrue(ended.waitForExistence(timeout: 10))
        XCTAssertTrue(mini.exists)
        XCTAssertEqual(app.buttons["mini.play"].label, "Play")
        XCTAssertEqual(app.buttons["mini.timer"].value as? String, "Off")
        mini.tap()
        XCTAssertTrue(app.buttons["chapter.verses"].wait(for: \.label, toEqual: "Replay chapter", timeout: 5))
    }

    @MainActor func testGlobalTimedAutoplayAndExpiry() throws {
        let app = try streamingPsalm(shortTimer: true)
        app.buttons["chapter.timer"].tap()
        app.buttons["chapter.sleep.5"].tap()
        app.sliders["Chapter position"].coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        app.buttons["Play chapter"].tap()
        app.buttons["chapter.minimize"].tap()
        app.buttons["tab.faith"].tap()
        let mini = app.buttons["mini.open"]
        let next = app.buttons.matching(NSPredicate(format: "identifier == 'mini.open' AND value BEGINSWITH 'Psalm 24,'")).firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 9))
        XCTAssertEqual(app.buttons["mini.play"].label, "Pause")
        XCTAssertTrue(app.buttons["mini.play"].wait(for: \.label, toEqual: "Play", timeout: 9))
        XCTAssertEqual(app.buttons["mini.timer"].value as? String, "Off")
        mini.tap()
        XCTAssertTrue(app.buttons["reader.chapter"].wait(for: \.label, toEqual: "Psalm 24, KJV", timeout: 6))
        XCTAssertTrue(app.buttons["Play chapter"].exists)
        XCTAssertNotEqual(app.staticTexts["chapter.elapsed"].label, "0:00")
        app.buttons["Close chapter audio"].tap()
        app.buttons["Back"].tap()
        XCTAssertTrue(mini.waitForNonExistence(timeout: 4))
    }
}

extension RibbonUITests {
    @MainActor func testOfflineQueueAfterRelaunch() throws {
        let app = try streamingPsalm()
        app.buttons["chapter.queue"].tap()
        let download = app.buttons["download.start.PSA.23.1"]
        XCTAssertTrue(download.waitForExistence(timeout: 5))
        download.tap()
        XCTAssertTrue(app.buttons["download.saved.PSA.23.1"].waitForExistence(timeout: 30))
        app.buttons["queue.browse"].tap()
        let add = app.buttons["queue.add.PSA.25.1"]
        XCTAssertTrue(add.wait(for: \.isHittable, toEqual: true, timeout: 6))
        add.tap()
        app.buttons["download.start.PSA.25.1"].tap()
        XCTAssertTrue(app.buttons["download.saved.PSA.25.1"].waitForExistence(timeout: 30))
        captureAudio(app, "ChapterDownloads")
        app.buttons["shelf.done"].tap()
        app.buttons["chapter.queue"].tap()
        XCTAssertTrue(app.buttons["queue.options.PSA.25.1"].waitForExistence(timeout: 5))
        captureAudio(app, "UpNext")
        app.terminate()

        // The launch flag replaces every remote recording URL with a nonexistent file.
        let offline = launch(missingAudio: true, keepAudio: true)
        openKJV(offline)
        XCTAssertTrue(offline.buttons["chapter.loop"].wait(for: \.isEnabled, toEqual: true, timeout: 10))
        offline.buttons["Pause chapter"].tap()
        offline.buttons["chapter.verses"].tap()
        offline.buttons["chapter.jump.2"].tap()
        XCTAssertTrue(offline.buttons["chapter.verse.2"].wait(for: \.isSelected, toEqual: true, timeout: 4))
        captureAudio(offline, "OfflinePlayer")
        offline.sliders["Chapter position"].coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()
        offline.buttons["chapter.minimize"].tap()
        offline.buttons["tab.faith"].tap()
        let next = offline.buttons.matching(NSPredicate(format: "identifier == 'mini.open' AND value BEGINSWITH 'Psalm 25,'")).firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 10))
        next.tap()
        XCTAssertTrue(offline.buttons["chapter.loop"].wait(for: \.isEnabled, toEqual: true, timeout: 5))
        XCTAssertEqual(offline.buttons["chapter.queue"].value as? String, "0 chapters")
        offline.buttons["Close chapter audio"].tap()
        offline.buttons["Back"].tap()
        offline.buttons["tab.book"].tap()
        offline.buttons["bible.downloads"].tap()
        let saved = offline.buttons["download.saved.PSA.23.1"]
        XCTAssertTrue(saved.waitForExistence(timeout: 6))
        captureAudio(offline, "OfflineLibrary")
        saved.tap()
        offline.alerts.buttons["Remove"].tap()
        XCTAssertTrue(saved.waitForNonExistence(timeout: 5))
    }

    @MainActor func testQueueAndDownloadFailure() {
        let app = launch(missingAudio: true)
        app.buttons["Skip for now"].tap()
        app.buttons["tab.book"].tap()
        app.buttons["bible.translation"].tap()
        app.buttons["King James Version"].firstMatch.tap()
        app.buttons["bible.queue"].tap()
        app.buttons["queue.browse"].tap()
        app.buttons["queue.add.PSA.24.1"].tap()
        app.buttons["queue.add.PSA.25.1"].tap()
        app.buttons["queue.options.PSA.25.1"].tap()
        app.buttons["Play next"].tap()
        app.buttons["shelf.done"].tap()
        app.buttons["bible.queue"].tap()
        let first = app.buttons["queue.options.PSA.25.1"]
        let second = app.buttons["queue.options.PSA.24.1"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertLessThan(first.frame.minY, second.frame.minY)
        app.buttons["download.start.PSA.25.1"].tap()
        XCTAssertTrue(app.buttons["download.start.PSA.25.1"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["download.saved.PSA.25.1"].exists)
        first.tap()
        app.buttons["Remove from queue"].tap()
        XCTAssertTrue(first.waitForNonExistence(timeout: 4))
        XCTAssertTrue(second.exists)
    }
}

extension RibbonUITests {
    @MainActor func testDownloadCompleteBook() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LIVE_AUDIO"] == "1")
        let app = launch()
        XCTAssertTrue(app.buttons["Skip for now"].waitForExistence(timeout: 25))
        app.buttons["Skip for now"].tap()
        app.buttons["tab.book"].tap()
        app.buttons["bible.translation"].tap()
        app.buttons["King James Version"].firstMatch.tap()
        app.buttons["bible.downloads"].tap()
        app.buttons["Browse books"].tap()
        let search = app.textFields["Find a book"]
        search.tap()
        search.typeText("Joel")
        let book = app.buttons["shelf.book.JOL"]
        XCTAssertTrue(book.wait(for: \.isHittable, toEqual: true, timeout: 5))
        book.tap()
        app.buttons["download.book"].tap()
        app.alerts.buttons["Download"].tap()
        for number in 1...3 {
            XCTAssertTrue(app.buttons["download.saved.JOL.\(number).1"].waitForExistence(timeout: 25))
        }
        captureAudio(app, "BookOffline")
        app.buttons["shelf.play.JOL.2.1"].tap()
        let mini = app.buttons["mini.open"]
        XCTAssertTrue(mini.waitForExistence(timeout: 6))
        XCTAssertTrue((mini.value as? String)?.hasPrefix("Joel 2,") == true)
        mini.tap()
        XCTAssertTrue(app.buttons["chapter.loop"].wait(for: \.isEnabled, toEqual: true, timeout: 5))
        app.buttons["Close chapter audio"].tap()
    }
}

extension RibbonUITests {
    @MainActor func testDailyListeningSession() {
        let app = launch(missingAudio: true)
        XCTAssertTrue(app.buttons["Skip for now"].waitForExistence(timeout: 25))
        app.buttons["Skip for now"].tap()
        app.buttons["mood.Anxious"].tap()
        let start = app.buttons["session.start"]
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            .press(forDuration: 0.06, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.36)), withVelocity: .slow, thenHoldForDuration: 0.15)
        app.buttons["session.period"].tap()
        app.buttons["session.period.midday"].tap()
        XCTAssertTrue(start.label.contains("3 min"))
        XCTAssertEqual(app.staticTexts["session.title"].label, "Letting go of worry")
        captureAudio(app, "DailySession")
        start.tap()
        let button = app.buttons["session.play"]
        XCTAssertTrue(button.waitForExistence(timeout: 8))
        let elapsed = app.staticTexts["session.elapsed"]
        XCTAssertTrue(elapsed.waitForExistence(timeout: 4))
        let initial = elapsed.label
        XCTAssertTrue(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", initial), object: elapsed)], timeout: 6) == .completed)
        captureAudio(app, "SessionBreathe")
        app.buttons["session.favorite"].tap()
        XCTAssertEqual(app.buttons["session.favorite"].label, "Unsave session")
        let stage = app.staticTexts["session.stage"]
        app.buttons["session.next"].tap()
        XCTAssertTrue(stage.wait(for: \.label, toEqual: "Scripture", timeout: 5))
        XCTAssertTrue(app.staticTexts["session.words"].exists)
        captureAudio(app, "SessionScripture")
        app.buttons["session.minimize"].tap()
        app.buttons["tab.faith"].tap()
        let mini = app.buttons["mini.open"]
        XCTAssertTrue(mini.waitForExistence(timeout: 5))
        XCTAssertTrue((mini.value as? String)?.contains("Letting go of worry") == true)
        app.buttons["mini.play"].tap()
        XCTAssertEqual(app.buttons["mini.play"].label, "Play")
        mini.tap()
        XCTAssertTrue(button.wait(for: \.label, toEqual: "Play", timeout: 4))
        button.tap()
        for step in ["Reflect", "Pray", "Rest"] {
            app.buttons["session.next"].tap()
            XCTAssertTrue(stage.wait(for: \.label, toEqual: step, timeout: 4))
        }
        app.buttons["session.next"].tap()
        XCTAssertTrue(app.buttons["session.amen"].waitForExistence(timeout: 4))
        captureAudio(app, "SessionAmen")
        app.buttons["session.amen"].tap()
        XCTAssertTrue(mini.waitForNonExistence(timeout: 5))
        app.buttons["faith.history"].tap()
        let recorded = app.buttons["history.play.daily.midday.anxiety"]
        XCTAssertTrue(recorded.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["history.saved.midday.anxiety"].exists)
        XCTAssertTrue(app.staticTexts["history.duration"].label.contains("sec"))
        captureAudio(app, "ListeningHistory")
        app.buttons["30 days"].tap()
        captureAudio(app, "ListeningMonth")
        recorded.tap()
        XCTAssertTrue(stage.wait(for: \.label, toEqual: "Breathe", timeout: 6))
        app.buttons["session.close"].tap()
        app.buttons["tab.sun"].tap()
        XCTAssertEqual(app.buttons["daily.journey"].value as? String, "1 of 3 complete")
    }
}


extension RibbonUITests {
    @MainActor func testDailySessionInBackground() async throws {
        let app = launch(reducedMotion: true, missingAudio: true)
        XCTAssertTrue(app.buttons["Skip for now"].waitForExistence(timeout: 25))
        app.buttons["Skip for now"].tap()
        app.buttons["mood.Thankful"].tap()
        app.revealTodayButton("session.start")
        app.buttons["session.period"].tap()
        app.buttons["session.period.bedtime"].tap()
        XCTAssertTrue(app.buttons["session.start"].label.contains("20 min"))
        app.buttons["session.start"].tap()
        XCTAssertTrue(app.buttons["session.play"].wait(for: \.isEnabled, toEqual: true, timeout: 8))
        XCUIDevice.shared.press(.home)
        try await Task.sleep(for: .seconds(18))
        XCTAssertEqual(app.state, .runningBackground)
        app.activate()
        XCTAssertTrue(app.staticTexts["session.stage"].wait(for: \.label, toEqual: "Scripture", timeout: 5))
        XCTAssertEqual(app.buttons["session.play"].label, "Pause")
        captureAudio(app, "BedtimeSession")
        app.buttons["session.close"].tap()
        XCTAssertTrue(app.buttons["session.start"].waitForExistence(timeout: 4))
        XCTAssertEqual(app.buttons["daily.journey"].value as? String, "0 of 3 complete")
    }

    @MainActor func testChapterAndPrayerHistory() throws {
        let app = try streamingPsalm()
        app.buttons["Close chapter audio"].tap()
        app.buttons["Back"].tap()
        app.buttons["tab.sun"].tap()
        app.buttons["mood.Anxious"].tap()
        app.buttons["prayer.quick"].tap()
        XCTAssertTrue(app.buttons["prayer.toggle"].waitForExistence(timeout: 6))
        app.buttons["prayer.toggle"].tap()
        app.buttons["Minimize prayer"].tap()
        app.buttons["mini.close"].tap()
        app.buttons["tab.faith"].tap()
        app.buttons["faith.history"].tap()
        let quick = app.buttons["history.play.prayer.anxiety-en"].firstMatch
        XCTAssertTrue(quick.waitForExistence(timeout: 6))
        let chapter = app.buttons["history.play.chapter.PSA.23.1"].firstMatch
        XCTAssertTrue(chapter.exists)
        captureAudio(app, "RecentListening")
        quick.tap()
        XCTAssertTrue(app.buttons["prayer.toggle"].waitForExistence(timeout: 6))
        app.buttons["Minimize prayer"].tap()
        app.buttons["mini.close"].tap()
        app.buttons["faith.history"].tap()
        chapter.tap()
        XCTAssertTrue(app.buttons["reader.chapter"].wait(for: \.label, toEqual: "Psalm 23, KJV", timeout: 6))
        XCTAssertTrue(app.buttons["Pause chapter"].waitForExistence(timeout: 6))
        app.buttons["Close chapter audio"].tap()
    }
}

extension RibbonUITests {
    @MainActor private func playlists(_ app: XCUIApplication) {
        continueAfterFailure = false
        app.launchArguments = ["-ribbonUITest", "-ribbonFullLayout", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let tab = app.buttons["tab.faith"]
        if !tab.waitForExistence(timeout: 3) {
            XCTAssertTrue(app.buttons["Skip for now"].waitForExistence(timeout: 15))
            app.buttons["Skip for now"].tap()
        }
        tab.tap()
        app.buttons["faith.playlists"].tap()
        XCTAssertTrue(app.buttons["playlist.create"].waitForExistence(timeout: 5))
    }

    @MainActor func testPersonalPlaylist() {
        let app = XCUIApplication()
        app.launchEnvironment["RIBBON_PLAYLIST_TEST"] = UUID().uuidString
        playlists(app)
        captureAudio(app, "Playlists")
        app.buttons["playlist.create"].tap()
        let name = app.textFields["playlist.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 4))
        name.tap()
        name.typeText("Quiet walks")
        app.buttons["playlist.save"].tap()
        let add = app.buttons["playlist.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 6))
        add.tap()
        app.buttons["picker.prayer:anxiety-en"].tap()
        let second = app.buttons["picker.prayer:hope-en"]
        if !second.exists || second.frame.midY > app.frame.height * 0.78 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.73))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.34)),
                       withVelocity: .slow, thenHoldForDuration: 0.15)
        }
        XCTAssertTrue(second.wait(for: \.isHittable, toEqual: true, timeout: 4))
        second.tap()
        captureAudio(app, "PlaylistPicker")
        XCTAssertTrue(app.buttons["picker.commit"].wait(for: \.label, toEqual: "Add 2", timeout: 5))
        app.buttons["picker.commit"].tap()
        let first = app.buttons["playlist.track.prayer:anxiety-en"]
        XCTAssertTrue(first.waitForExistence(timeout: 6))
        captureAudio(app, "PersonalPlaylist")
        app.terminate()
        playlists(app)
        app.buttons["playlist.open.Quiet walks"].tap()
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["playlist.track.prayer:hope-en"].exists)
        app.buttons["playlist.playAll"].tap()
        let current = app.staticTexts["playlist.current"]
        XCTAssertTrue(current.wait(for: \.label, toEqual: "Letting go of worry", timeout: 6))
        captureAudio(app, "PlaylistPlayer")
        XCTAssertTrue(current.wait(for: \.label, toEqual: "Room for hope", timeout: 23))
        app.buttons["playlist.previous"].tap()
        XCTAssertTrue(current.wait(for: \.label, toEqual: "Letting go of worry", timeout: 4))
        app.buttons["playlist.stop"].tap()
        app.buttons["playlist.menu"].tap()
        app.buttons["Rename"].tap()
        XCTAssertTrue(name.waitForExistence(timeout: 6))
        name.tap()
        name.typeText(" 2")
        app.buttons["playlist.save"].tap()
        XCTAssertTrue(app.staticTexts["Quiet walks 2"].waitForExistence(timeout: 5))
        app.buttons["playlist.options.prayer:hope-en"].tap()
        app.buttons["Remove"].tap()
        XCTAssertTrue(app.buttons["playlist.track.prayer:hope-en"].waitForNonExistence(timeout: 4))
        app.buttons["playlist.menu"].tap()
        app.buttons["Delete playlist"].tap()
        app.alerts.buttons["Delete"].tap()
        XCTAssertTrue(app.buttons["playlist.create"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["playlist.open.Quiet walks 2"].exists)
    }

    @MainActor func testThemedCollection() {
        let app = XCUIApplication()
        playlists(app)
        app.buttons["collection.peace"].tap()
        XCTAssertTrue(app.buttons["collection.copy"].waitForExistence(timeout: 5))
        captureAudio(app, "ThemedCollection")
        let copy = app.buttons["collection.copy"]
        copy.tap()
        XCTAssertTrue(copy.wait(for: \.label, toEqual: "Saved to your playlists", timeout: 5))
        app.buttons["playlist.playAll"].tap()
        let next = app.buttons["playlist.next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        next.tap()
        let current = app.staticTexts["playlist.current"]
        XCTAssertTrue(current.wait(for: \.label, toEqual: "I lie down in peace", timeout: 4))
        next.tap()
        XCTAssertTrue(current.wait(for: \.label, toEqual: "A little stillness", timeout: 4))
        app.buttons["playlist.minimize"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["playlist.open.When worry returns"].waitForExistence(timeout: 4))
        app.buttons["playlists.done"].tap()
        app.buttons["tab.book"].tap()
        let mini = app.buttons["mini.open"]
        XCTAssertTrue(mini.waitForExistence(timeout: 5))
        XCTAssertTrue((mini.value as? String)?.contains("3/3") == true)
        app.buttons["mini.play"].tap()
        mini.tap()
        XCTAssertTrue(app.buttons["playlist.toggle"].wait(for: \.label, toEqual: "Play", timeout: 4))
        app.buttons["playlist.stop"].tap()
    }
}

extension RibbonUITests {
    @MainActor func testPlaylistKeepsOfflineBibleQueue() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LIVE_AUDIO"] == "1")
        let app = launch()
        XCTAssertTrue(app.buttons["Skip for now"].waitForExistence(timeout: 25))
        app.buttons["Skip for now"].tap()
        app.buttons["tab.book"].tap()
        app.buttons["bible.translation"].tap()
        app.buttons["King James Version"].firstMatch.tap()
        let queue = app.buttons["bible.queue"]
        queue.tap()
        app.buttons["queue.browse"].tap()
        app.buttons["queue.add.PSA.23.1"].tap()
        app.buttons["shelf.done"].tap()
        queue.tap()
        app.buttons["queue.savePlaylist"].tap()
        app.buttons["playlist.create"].tap()
        let field = app.textFields["playlist.name"]
        XCTAssertTrue(field.waitForExistence(timeout: 6))
        field.tap()
        field.typeText("Still waters")
        app.buttons["playlist.save"].tap()
        XCTAssertTrue(app.buttons["shelf.done"].wait(for: \.isHittable, toEqual: true, timeout: 6))
        app.buttons["shelf.done"].tap()
        app.buttons["tab.faith"].tap()
        app.buttons["faith.playlists"].tap()
        app.buttons["playlist.open.Still waters"].tap()
        app.buttons["playlist.add"].tap()
        app.buttons["picker.prayer:anxiety-en"].tap()
        app.buttons["picker.commit"].tap()
        app.buttons["playlist.download"].tap()
        app.alerts.buttons["Download"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["playlist.offline"].firstMatch.waitForExistence(timeout: 28))
        captureAudio(app, "OfflinePlaylist")
        app.buttons["playlist.playAll"].tap()
        let current = app.staticTexts["playlist.current"]
        XCTAssertTrue(current.wait(for: \.label, toEqual: "Psalm 23", timeout: 6))
        let slider = app.sliders["Track position"]
        XCTAssertTrue(slider.wait(for: \.isEnabled, toEqual: true, timeout: 8))
        slider.adjust(toNormalizedSliderPosition: 0.94)
        XCTAssertTrue(current.wait(for: \.label, toEqual: "Letting go of worry", timeout: 10))
        app.buttons["playlist.stop"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["playlists.done"].tap()
        app.buttons["tab.book"].tap()
        queue.tap()
        XCTAssertTrue(app.buttons["queue.options.PSA.23.1"].waitForExistence(timeout: 5))
    }
}

extension RibbonUITests {
    @MainActor private func revealSmart(_ app: XCUIApplication, _ id: String) {
        let button = app.buttons[id]
        for _ in 0..<5 {
            if button.exists && button.isHittable && button.frame.midY < app.frame.height - 145 { return }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.7))
                .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.4)),
                       withVelocity: .slow, thenHoldForDuration: 0.16)
        }
        XCTAssertTrue(button.isHittable)
    }

    @MainActor func testBedtimeListening() {
        let app = XCUIApplication()
        app.launchArguments = ["-ribbonUITest", "-ribbonFullLayout", "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-ribbonShortSleepTimer"]
        app.launchEnvironment["RIBBON_PLAYLIST_TEST"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["Skip for now"].waitForExistence(timeout: 25))
        app.buttons["Skip for now"].tap()
        revealSmart(app, "today.bedtime")
        captureAudio(app, "SmartToday")
        app.buttons["today.bedtime"].tap()
        let next = app.buttons["bedtime.next"]
        XCTAssertTrue(next.waitForExistence(timeout: 6))
        next.tap()
        let title = app.staticTexts["bedtime.title"]
        XCTAssertTrue(title.wait(for: \.label, toEqual: "Psalm 3:3", timeout: 5))
        app.buttons["bedtime.heart"].tap()
        app.buttons["bedtime.sound"].tap()
        app.buttons["bedtime.sound.ocean"].tap()
        app.buttons["bedtime.mix"].tap()
        XCTAssertTrue(app.sliders["Background"].waitForExistence(timeout: 5))
        app.sliders["Background"].adjust(toNormalizedSliderPosition: 0.38)
        captureAudio(app, "NightMix")
        app.buttons["mix.done"].tap()
        let toggle = app.buttons["bedtime.toggle"]
        XCTAssertTrue(title.wait(for: \.label, toEqual: "Psalm 3:5", timeout: 15))
        toggle.tap()
        XCTAssertTrue(toggle.wait(for: \.label, toEqual: "Play", timeout: 4))
        captureAudio(app, "BedtimeMode")
        app.terminate()
        app.launch()
        if app.buttons["Skip for now"].waitForExistence(timeout: 4) { app.buttons["Skip for now"].tap() }
        let resume = app.buttons["continue.resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 15))
        captureAudio(app, "SmartContinue")
        resume.tap()
        XCTAssertTrue(title.wait(for: \.label, toEqual: "Psalm 3:5", timeout: 6))
        app.buttons["bedtime.timer"].tap()
        XCTAssertTrue(app.buttons["timer.playlist"].waitForExistence(timeout: 4))
        captureAudio(app, "SmartTimer")
        app.buttons["timer.5"].tap()
        app.buttons["timer.set"].tap()
        next.tap()
        app.buttons["bedtime.minimize"].tap()
        let mini = app.buttons["mini.timer"]
        XCTAssertTrue(mini.waitForExistence(timeout: 5))
        XCTAssertNotEqual(mini.value as? String, "Off")
        XCTAssertTrue(app.buttons["mini.play"].wait(for: \.label, toEqual: "Play", timeout: 10))
        XCTAssertEqual(mini.value as? String, "Off")
    }

    @MainActor func testPicksAndRoutine() {
        let app = launch(reducedMotion: true, missingAudio: true)
        XCTAssertTrue(app.buttons["Skip for now"].waitForExistence(timeout: 25))
        app.buttons["Skip for now"].tap()
        revealSmart(app, "today.picks")
        app.buttons["today.picks"].tap()
        app.buttons["pick.mood.Anxious"].tap()
        XCTAssertEqual(app.staticTexts["pick.featured"].label, "A Quiet Moment")
        app.buttons["pick.mood.Tired"].tap()
        XCTAssertEqual(app.staticTexts["pick.featured"].label, "Peace Before Sleep")
        captureAudio(app, "MadeForYou")
        app.buttons["pick.play"].tap()
        XCTAssertTrue(app.buttons["bedtime.minimize"].waitForExistence(timeout: 6))
        app.buttons["bedtime.minimize"].tap()
        app.buttons["Done"].firstMatch.tap()
        app.buttons["mini.close"].tap()
        app.buttons["tab.faith"].tap()
        app.buttons["faith.routines"].tap()
        XCTAssertTrue(app.buttons["routine.add"].waitForExistence(timeout: 6))
        captureAudio(app, "ListeningRoutine")
        app.buttons["routine.add"].tap()
        app.textFields["routine.name"].tap()
        app.textFields["routine.name"].typeText("Walk")
        captureAudio(app, "RoutineEditor")
        app.buttons["routine.day.1"].tap()
        app.buttons["routine.save"].tap()
        let preview = app.buttons["routine.preview.Walk"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        preview.tap()
        XCTAssertTrue(app.buttons["routine.listen"].waitForExistence(timeout: 5))
        captureAudio(app, "RoutinePreview")
        app.buttons["routine.listen"].tap()
        XCTAssertTrue(app.staticTexts["bedtime.title"].wait(for: \.label, toEqual: "Psalm 143:8", timeout: 5))
        app.buttons["bedtime.minimize"].tap()
        let toggle = app.switches["routine.toggle.Walk"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 6))
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5)).tap()
        XCTAssertEqual(toggle.value as? String, "0")
        app.buttons["routine.edit.Walk"].tap()
        XCTAssertTrue(app.buttons["routine.delete"].waitForExistence(timeout: 5))
        captureAudio(app, "RoutineEdit")
        app.buttons["routine.delete"].tap()
        app.buttons["Delete"].firstMatch.tap()
        XCTAssertTrue(preview.waitForNonExistence(timeout: 6))
    }
}

extension RibbonUITests {
    @MainActor func testBedtimeBoundaries() {
        let app = launch(reducedMotion: true)
        XCTAssertTrue(app.buttons["Skip for now"].waitForExistence(timeout: 25))
        app.buttons["Skip for now"].tap()
        revealSmart(app, "today.bedtime")
        app.buttons["today.bedtime"].tap()
        let timer = app.buttons["bedtime.timer"]
        XCTAssertTrue(timer.waitForExistence(timeout: 6))
        timer.tap()
        app.buttons["timer.track"].tap()
        app.buttons["timer.set"].tap()
        let forward = app.buttons["Forward 15 seconds"]
        forward.tap()
        if app.buttons["bedtime.toggle"].label == "Pause" { forward.tap() }
        let toggle = app.buttons["bedtime.toggle"]
        XCTAssertTrue(toggle.wait(for: \.label, toEqual: "Play", timeout: 6))
        XCTAssertTrue(app.staticTexts["playlist.caption"].label.contains("Timer ended"))
        toggle.tap()
        XCTAssertTrue(app.staticTexts["bedtime.title"].wait(for: \.label, toEqual: "Psalm 3:3", timeout: 6))
        timer.tap()
        app.buttons["timer.custom"].tap()
        app.buttons["timer.set"].tap()
        XCTAssertTrue(timer.waitForExistence(timeout: 4))
        XCTAssertNotEqual(timer.label, "Timer")
        timer.tap()
        app.buttons["timer.cancel"].tap()
        XCTAssertTrue(toggle.wait(for: \.label, toEqual: "Pause", timeout: 4))
        app.buttons["bedtime.order"].tap()
        app.buttons["Open standard player"].tap()
        XCTAssertTrue(app.buttons["playlist.toggle"].waitForExistence(timeout: 5))
        let last = app.buttons["playlist.jump.guided:peace-en"]
        if !last.exists || !last.isHittable { app.swipeUp() }
        XCTAssertTrue(last.waitForExistence(timeout: 4))
        last.tap()
        app.buttons["listening.timer"].tap()
        app.buttons["timer.playlist"].tap()
        app.buttons["timer.set"].tap()
        app.sliders["Track position"].adjust(toNormalizedSliderPosition: 1)
        XCTAssertTrue(app.buttons["playlist.toggle"].wait(for: \.label, toEqual: "Play again", timeout: 10))
    }
}
