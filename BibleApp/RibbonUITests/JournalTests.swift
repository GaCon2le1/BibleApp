import XCTest

final class JournalTests: XCTestCase {
    @MainActor func testDailyJournal() {
        continueAfterFailure = false
        let device = XCUIDevice.shared
        let original = device.orientation
        if original.isLandscape {
            device.orientation = .portrait
            addTeardownBlock { @MainActor in XCUIDevice.shared.orientation = original }
        }
        let app = XCUIApplication()
        app.launchArguments = ["-ribbonUITest", "-ribbonFullLayout", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        let skip = app.buttons["Skip for now"]
        XCTAssertTrue(skip.waitForExistence(timeout: 25))
        skip.tap()
        XCTAssertTrue(app.buttons["daily.listen"].waitForExistence(timeout: 6))
        app.buttons["mood.Anxious"].tap()
        app.swipeUp()
        let write = app.buttons["reflection.write"].firstMatch
        XCTAssertTrue(write.waitForExistence(timeout: 6))
        capture("Daily-Reflection")
        app.buttons["Maybe later"].firstMatch.tap()
        app.buttons["Show"].firstMatch.tap()
        write.tap()
        let editor = app.descendants(matching: .any)["journal.text"].firstMatch
        let save = app.buttons["journal.save"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)
        capture("Journal-Editor")
        editor.tap()
        editor.typeText("A quiet walk by the river")
        save.tap()
        XCTAssertTrue(editor.waitForNonExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["Reflection saved"].waitForExistence(timeout: 6))
        let progress = app.staticTexts["journey.progress"].firstMatch
        XCTAssertEqual(progress.label, "1 of 3 complete")
        app.buttons["tab.faith"].tap()
        let journal = app.buttons["faith.journal"]
        if !journal.isHittable { app.swipeUp() }
        journal.tap()
        let entry = app.buttons["journal.entry"].firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 6))
        XCTAssertTrue(entry.label.contains("quiet walk"))
        capture("My-Journal")
        let search = app.textFields["Search journal"]
        search.tap()
        search.typeText("unrelated")
        XCTAssertTrue(entry.waitForNonExistence(timeout: 5))
        app.buttons["Clear search"].tap()
        XCTAssertTrue(entry.waitForExistence(timeout: 6))
        entry.tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 6))
        editor.tap()
        editor.typeText(" after work")
        save.tap()
        XCTAssertTrue(editor.waitForNonExistence(timeout: 6))
        XCTAssertTrue(entry.label.contains("after work"))
        entry.tap()
        let delete = app.buttons["journal.delete"]
        XCTAssertTrue(delete.waitForExistence(timeout: 6))
        if !delete.isHittable { app.swipeUp() }
        delete.tap()
        app.alerts.buttons["Delete"].tap()
        XCTAssertTrue(app.staticTexts["Your journal is empty"].waitForExistence(timeout: 6))
        app.buttons["Close"].tap()
        XCTAssertTrue(app.staticTexts["Your journal is empty"].waitForNonExistence(timeout: 6))
        app.buttons["tab.sun"].tap()
        XCTAssertTrue(progress.wait(for: \.label, toEqual: "0 of 3 complete", timeout: 6))
    }
}
