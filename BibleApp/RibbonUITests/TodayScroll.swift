import XCTest

extension XCUIApplication {
    /// The Today tab bar floats above the scroll view. XCTest's automatic
    /// scroll can otherwise place a verse action directly under a tab.
    @MainActor func revealTodayButton(_ identifier: String) {
        let button = buttons[identifier].firstMatch
        for _ in 0..<3 {
            let y = button.frame.midY
            if y > frame.height * 0.13, y < frame.height * 0.81, button.isHittable { return }
            let up = y > frame.height * 0.81
            let start = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.73 : 0.26))
            let end = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.26 : 0.73))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.15)
        }
    }
}
