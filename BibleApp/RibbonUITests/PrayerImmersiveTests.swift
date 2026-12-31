import XCTest

final class PrayerImmersiveTests: XCTestCase {
    @MainActor private func today(reducedMotion: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ribbonUITest", "-ribbonFullLayout", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if reducedMotion { app.launchArguments.append("-ribbonReduceMotion") }
        app.launch()
        XCTAssertTrue(app.buttons["Skip for now"].waitForExistence(timeout: 30))
        app.buttons["Skip for now"].tap()
        let anxious = app.buttons["mood.Anxious"]
        XCTAssertTrue(anxious.wait(for: \.isHittable, toEqual: true, timeout: 8))
        anxious.tap()
        XCTAssertTrue(app.staticTexts["prayer.reference"].wait(for: \.label, toEqual: "1 Peter 5:7", timeout: 5))
        return app
    }

    @MainActor private func guided() -> XCUIApplication {
        let app = today()
        app.buttons["prayer.guided"].tap()
        XCTAssertTrue(app.buttons["prayer.toggle"].wait(for: \.isHittable, toEqual: true, timeout: 8))
        return app
    }

    @MainActor private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Prayer-P6" + name
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor func testSceneryAndScripture() {
        let app = guided()
        let scene = app.buttons["prayer.scene"]
        let sounds = app.buttons["prayer.sounds"]
        scene.tap()
        XCTAssertTrue(app.buttons["scene.night"].waitForExistence(timeout: 4))
        capture(app, "Scene")
        app.buttons["scene.night"].tap()
        XCTAssertTrue(sounds.waitForExistence(timeout: 4))
        XCTAssertEqual(sounds.value as? String, "Fireplace")
        app.buttons["prayer.verse"].tap()
        capture(app, "Verse")
        app.buttons["prayer.fromVerse"].tap()
        app.buttons["prayer.toggle"].tap()
        XCTAssertTrue(app.staticTexts["prayer.words"].wait(for: \.label, toEqual: "Casting all your care upon him; for he careth for you.", timeout: 4))
        capture(app, "Night")
        sounds.tap()
        XCTAssertTrue(app.buttons["sound.automatic"].isSelected)
        app.buttons["sound.ocean"].tap()
        capture(app, "Sound")
        app.buttons["Done"].tap()
        scene.tap()
        app.buttons["scene.rain"].tap()
        XCTAssertEqual(sounds.value as? String, "Ocean waves")
        capture(app, "Rain")
        sounds.tap()
        app.buttons["sound.automatic"].tap()
        app.buttons["Done"].tap()
        XCTAssertEqual(sounds.value as? String, "Gentle rain")
        app.buttons["prayer.timer"].tap()
        capture(app, "Timer")
        app.buttons["sleep.1"].tap()
        XCTAssertEqual(app.buttons["prayer.timer"].value as? String, "1:00")
        app.buttons["prayer.end"].tap()
    }

    @MainActor func testPassageAndSoundMatchingWithReducedMotion() {
        let app = today(reducedMotion: true)
        app.revealTodayButton("prayer.library")
        app.buttons["prayer.library"].tap()
        XCTAssertTrue(app.buttons["guided.Anxious"].waitForExistence(timeout: 5))
        let guided = app.buttons["guided.Lost"]
        for _ in 0..<3 {
            if guided.isHittable { break }
            app.swipeUp(velocity: .slow)
        }
        guided.tap()
        let reference = app.buttons["prayer.verse"]
        XCTAssertTrue(reference.wait(for: \.label, toEqual: "Proverbs 3:5-6", timeout: 6))
        reference.tap()
        let quote = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@ AND label CONTAINS[c] %@",
                                                         "Trust in the", "direct thy paths")).firstMatch
        XCTAssertTrue(quote.waitForExistence(timeout: 5))
        capture(app, "Proverbs")
        app.buttons["prayer.fromVerse"].tap()
        app.buttons["prayer.toggle"].tap()
        for (scene, sound) in [("forest", "Forest"), ("sky", "Voice only"), ("sea", "Ocean waves"), ("dawn", "Forest")] {
            app.buttons["prayer.scene"].tap()
            app.buttons["scene." + scene].tap()
            XCTAssertEqual(app.buttons["prayer.sounds"].value as? String, sound)
            capture(app, scene.capitalized)
        }
        app.buttons["prayer.end"].tap()
    }

    @MainActor func testFocusAndEyesClosed() {
        let app = guided()
        let toggle = app.buttons["prayer.toggle"]
        XCTAssertTrue(toggle.waitForNonExistence(timeout: 12))
        XCTAssertTrue(app.staticTexts["prayer.words"].wait(for: \.label, toEqual: "Find a place where you can be still for a few minutes.", timeout: 4))
        capture(app, "Focus")
        let center = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        center.tap()
        XCTAssertTrue(toggle.wait(for: \.isHittable, toEqual: true, timeout: 4))
        app.buttons["prayer.eyes"].tap()
        capture(app, "Eyes")
        app.buttons["eyes.start"].tap()
        let screen = app.buttons["eyes.screen"]
        XCTAssertTrue(screen.waitForExistence(timeout: 5))
        center.tap()
        wait(for: [expectation(for: NSPredicate(format: "value == %@", "Paused"), evaluatedWith: screen)], timeout: 3)
        XCTAssertEqual(screen.value as? String, "Paused")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.82, dy: 0.4)).doubleTap()
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.18, dy: 0.4)).doubleTap()
        XCTAssertEqual(screen.value as? String, "Paused")
        center.press(forDuration: 1)
        XCTAssertTrue(toggle.wait(for: \.isHittable, toEqual: true, timeout: 4))
        XCTAssertEqual(toggle.label, "Play")
        app.buttons["prayer.end"].tap()
    }
}
