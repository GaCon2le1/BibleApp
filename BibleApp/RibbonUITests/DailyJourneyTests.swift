import XCTest

final class DailyJourneyTests: XCTestCase {
    @MainActor private func launch(reduceMotion: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let device = XCUIDevice.shared
        let original = device.orientation
        if original.isLandscape {
            device.orientation = .portrait
            addTeardownBlock { @MainActor in XCUIDevice.shared.orientation = original }
        }
        let app = XCUIApplication()
        app.launchArguments = ["-ribbonUITest", "-ribbonFullLayout", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if reduceMotion { app.launchArguments.append("-ribbonReduceMotion") }
        app.launch()
        let skip = app.buttons["Skip for now"]
        XCTAssertTrue(skip.waitForExistence(timeout: 30))
        skip.tap()
        XCTAssertTrue(app.buttons["daily.journey"].waitForExistence(timeout: 8))
        return app
    }

    @MainActor func testThreeSteps() {
        let app = launch()
        let badge = app.buttons["daily.journey"]
        let status = app.staticTexts["journey.progress"].firstMatch
        func capture(_ title: String) {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = title
            shot.lifetime = .keepAlways
            add(shot)
        }
        XCTAssertEqual(badge.value as? String, "0 of 3 complete")
        app.buttons["mood.Anxious"].tap()
        XCTAssertEqual(badge.value as? String, "0 of 3 complete")
        capture("Today-Journey-Header")
        badge.tap()
        let read = app.buttons["journey.read"]
        XCTAssertTrue(read.wait(for: \.isHittable, toEqual: true, timeout: 5))
        XCTAssertEqual(status.label, "0 of 3 complete")
        read.tap()
        XCTAssertTrue(status.wait(for: \.label, toEqual: "1 of 3 complete", timeout: 5))
        XCTAssertFalse(read.isEnabled)
        app.buttons["journey.pray"].tap()
        let amen = app.buttons["Amen"]
        XCTAssertTrue(amen.waitForExistence(timeout: 6))
        amen.tap()
        XCTAssertTrue(amen.waitForNonExistence(timeout: 6))
        XCTAssertTrue(status.wait(for: \.label, toEqual: "2 of 3 complete", timeout: 6))
        capture("Today-Journey-Steps")
        app.buttons["journey.reflect"].tap()
        let editor = app.descendants(matching: .any)["journal.text"].firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 6))
        editor.tap()
        editor.typeText("A little time by the river")
        app.buttons["journal.save"].tap()
        XCTAssertTrue(editor.waitForNonExistence(timeout: 6))
        XCTAssertTrue(status.wait(for: \.label, toEqual: "3 of 3 complete", timeout: 6))
        XCTAssertTrue(app.staticTexts["journey.complete"].waitForExistence(timeout: 5))
        app.swipeUp()
        capture("Today-Journey-Complete")
        app.swipeDown()
        if !badge.isHittable { app.swipeDown() }
        app.buttons["daily.sky"].tap()
        app.revealTodayButton("Another verse")
        app.buttons["Another verse"].tap()
        XCTAssertEqual(badge.value as? String, "3 of 3 complete")
    }

    @MainActor func testChapterReadingAndPrayerAreIndependent() {
        let app = launch(reduceMotion: true)
        let badge = app.buttons["daily.journey"]
        app.revealTodayButton("daily.read")
        app.buttons["daily.read"].tap()
        let back = app.buttons["Back"]
        XCTAssertTrue(back.waitForExistence(timeout: 8))
        back.tap()
        XCTAssertTrue(badge.waitForExistence(timeout: 6))
        XCTAssertEqual(badge.value as? String, "1 of 3 complete")
        app.revealTodayButton("daily.journey")
        badge.tap()
        XCTAssertFalse(app.buttons["journey.read"].isEnabled)
        XCTAssertTrue(app.buttons["journey.pray"].isEnabled)
        XCTAssertTrue(app.buttons["journey.reflect"].isEnabled)
    }
}
