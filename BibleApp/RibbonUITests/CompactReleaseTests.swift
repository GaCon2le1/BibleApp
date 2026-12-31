import XCTest

/// Exercise the default release feature set, with only storage and system prompts isolated.
final class CompactReleaseTests: XCTestCase {
    @MainActor private func launch() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ribbonUITest", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchArguments += ["-ribbon.reader.focus", "NO"]
        app.launchEnvironment["RIBBON_PRAYER_TEST_SUITE"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["Skip for now"].waitForExistence(timeout: 25))
        app.buttons["Skip for now"].tap()
        XCTAssertTrue(app.buttons["prayer.quick"].waitForExistence(timeout: 10))
        return app
    }

    @MainActor private func tap(_ id: String, in app: XCUIApplication) {
        let button = app.buttons[id].firstMatch
        if !button.exists { XCTAssertTrue(button.waitForExistence(timeout: 7), id) }
        // Only scroll content buttons in the active tab. During modal transitions a tab
        // can already exist behind the presented player.
        if ["today.bedtime", "prayer.library", "reflection.write", "faith.reminder", "faith.personalize"].contains(id), !button.isHittable {
            app.revealTodayButton(id)
        }
        if !button.isHittable { XCTAssertTrue(button.wait(for: \.isHittable, toEqual: true, timeout: 5), id) }
        button.tap()
    }

    @MainActor private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Ribbon-1.0-" + name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor func testTodayMoodAndSky() {
        let app = launch()
        let sky = app.buttons["daily.sky"]
        let original = sky.label
        tap("mood.Thankful", in: app)
        XCTAssertTrue(app.buttons["mood.Thankful"].isSelected)
        tap("mood.Anxious", in: app)
        XCTAssertTrue(app.buttons["mood.Anxious"].isSelected)
        let verse = app.buttons["daily.reference"].firstMatch
        let reference = verse.label
        tap("daily.sky", in: app)
        XCTAssertNotEqual(sky.label, original)
        XCTAssertEqual(verse.label, reference)
        XCTAssertTrue(app.buttons["mood.Anxious"].isSelected)
        tap("daily.sky", in: app)
        XCTAssertEqual(sky.label, original)
        app.revealTodayButton("daily.save")
        tap("daily.save", in: app)
        XCTAssertEqual(app.buttons["daily.save"].label, "Remove bookmark")
        tap("Another verse", in: app)
        XCTAssertNotEqual(verse.label, reference)
    }

    @MainActor func testReflection() {
        let app = launch()
        tap("reflection.write", in: app)
        tap("journal.cancel", in: app)
    }

    @MainActor func testLiveChapterTools() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RIBBON_LIVE_AUDIO"] == "1")
        let app = launch()
        tap("tab.book", in: app)
        tap("bible.play", in: app)
        tap("chapter.more", in: app)
        tap("chapter.queue", in: app)
        XCTAssertTrue(app.buttons["shelf.done"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["queue.savePlaylist"].exists)
    }

    @MainActor func testLegacyLinksAndPrayerWidget() throws {
        let app = launch()
        func open(_ host: String) throws {
            app.open(try XCTUnwrap(URL(string: "bibleapp://" + host)))
            let skip = app.buttons["Skip for now"]
            if skip.waitForExistence(timeout: 2) { skip.tap() }
        }
        try open("personalize")
        tap("personalize.close", in: app)
        XCTAssertTrue(app.buttons["tab.faith"].isSelected)
        for host in ["listen", "feed"] {
            try open(host)
            XCTAssertTrue(app.buttons["prayer.quick"].wait(for: \.isHittable, toEqual: true, timeout: 6))
        }
        try open("daily-prayer")
        XCTAssertTrue(app.buttons["prayer.toggle"].waitForExistence(timeout: 8))
    }

    @MainActor func testCompactTabsAndPreferences() {
        let app = launch()
        capture(app, "Today")
        for id in ["tab.pic", "prayer.journeys", "today.playlists", "today.picks", "today.routines", "session.start"] {
            XCTAssertFalse(app.buttons[id].exists, id)
        }
        tap("Settings", in: app)
        XCTAssertFalse(app.buttons["More verses & reflection"].exists)
        XCTAssertFalse(app.buttons["Audio library"].exists)
        tap("Done", in: app)
        tap("tab.book", in: app)
        XCTAssertTrue(app.buttons["bible.play"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["bible.play"].label.contains("KJV"))
        capture(app, "Bible")
        XCTAssertFalse(app.buttons["bible.queue"].exists)
        XCTAssertFalse(app.buttons["Audio library"].exists)
        tap("bible.downloads", in: app)
        tap("shelf.done", in: app)
        tap("tab.faith", in: app)
        XCTAssertTrue(app.buttons["faith.favorites"].waitForExistence(timeout: 6))
        capture(app, "MyFaith")
        for id in ["faith.insights", "faith.playlists", "faith.routines"] {
            XCTAssertFalse(app.buttons[id].exists, id)
        }
        tap("faith.favorites", in: app)
        XCTAssertTrue(app.buttons["Explore prayers"].waitForExistence(timeout: 6))
        tap("Done", in: app)
        tap("faith.personalize", in: app)
        tap("personalize.close", in: app)
        tap("faith.reminder", in: app)
        tap("Done", in: app)
    }

    @MainActor func testPrayerSessionsAndMiniPlayer() {
        let app = launch()
        tap("session.period", in: app)
        tap("session.period.midday", in: app)
        XCTAssertTrue(app.buttons["session.minimize"].waitForExistence(timeout: 6))
        tap("session.minimize", in: app)
        XCTAssertTrue(app.buttons["session.minimize"].waitForNonExistence(timeout: 5))
        tap("tab.faith", in: app)
        tap("mini.open", in: app)
        tap("session.close", in: app)
        tap("tab.sun", in: app)
        tap("prayer.quick", in: app)
        tap("prayer.more", in: app)
        XCTAssertTrue(app.buttons["prayer.eyes"].waitForExistence(timeout: 4))
    }

    @MainActor func testExploreCollections() {
        let app = launch()
        tap("prayer.library", in: app)
        tap("prayer.collections", in: app)
        XCTAssertFalse(app.buttons["playlist.create"].exists)
        tap("collection.morning", in: app)
        XCTAssertTrue(app.buttons["playlist.playAll"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["collection.copy"].exists)
        tap("playlist.playAll", in: app)
        XCTAssertTrue(app.buttons["playlist.minimize"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["playlist.saveTrack"].exists)
    }

    @MainActor func testBedtimeAndResume() {
        let app = launch()
        tap("today.bedtime", in: app)
        tap("bedtime.minimize", in: app)
        tap("tab.book", in: app)
        tap("mini.open", in: app)
        XCTAssertTrue(app.buttons["bedtime.toggle"].waitForExistence(timeout: 5))
    }
}
