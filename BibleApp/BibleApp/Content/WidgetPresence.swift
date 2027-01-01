import Foundation
import WidgetKit

/// Which widgets the user has placed. WidgetKit has no "added" callback, so
/// each time the app comes forward the placed sizes are compared with the
/// ones seen last time and every new size counts as one `widget_added`.
@MainActor
enum WidgetPresence {
    private static let seenKey = "widgetPresence.seenFamilies"
    /// Launch and becoming active both ask at once; one check is enough.
    private static var isChecking = false

    static func configurations() async -> [WidgetInfo]? {
        await withCheckedContinuation { continuation in
            WidgetCenter.shared.getCurrentConfigurations { result in
                continuation.resume(returning: try? result.get())
            }
        }
    }

    static func track() async {
        guard UsageAnalytics.shared.isEnabled, !isChecking else { return }
        isChecking = true
        defer { isChecking = false }
        guard let widgets = await configurations(), UsageAnalytics.shared.isEnabled else { return }
        let placed = Set(widgets.map { "\($0.family)" })
        let defaults = UserDefaults.standard
        let seen = Set(defaults.stringArray(forKey: seenKey) ?? [])
        for _ in placed.subtracting(seen) {
            Track.widgetAdded.record()
        }
        defaults.set(Array(placed), forKey: seenKey)
    }
}
