import Foundation
import UserNotifications

/// One notification a day, at the time the new verse appears, carrying that
/// verse. Scheduled a week ahead each time the widget data is refreshed, so
/// it keeps coming while the app stays closed for a few days.
enum DailyReminder {
    private static let prefix = "daily-verse-"

    static var isOn: Bool {
        UserDefaults.standard.object(forKey: SettingsKeys.dailyReminder) as? Bool ?? true
    }

    struct Day {
        let start: Date
        let reference: String
        let text: String
    }

    /// Replaces the scheduled reminders with `days`. Does nothing more when
    /// the setting is off or iOS doesn't allow notifications; never asks.
    static func schedule(_ days: [Day]) async {
        let center = UNUserNotificationCenter.current()
        let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: old)
        guard isOn, await isAllowed() else { return }

        let calendar = Calendar.current
        for day in days where day.start > .now {
            let content = UNMutableNotificationContent()
            content.title = day.reference
            content.body = day.text
            content.sound = .default
            content.threadIdentifier = "daily-verse"
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: day.start)
            let request = UNNotificationRequest(identifier: prefix + ISO8601DateFormatter().string(from: day.start),
                                                content: content,
                                                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
            try? await center.add(request)
        }
    }

    static func isAllowed() async -> Bool {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional || status == .ephemeral
    }

    static func isDenied() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    /// Asks iOS once; true when notifications may be sent.
    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        if await isAllowed() { return true }
        return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }
}

/// Asks for an App Store rating once, after the third time someone picks a
/// mood or saves a verse.
enum ReviewPrompt {
    static let dueKey = "reviewPromptDue"
    private static let countKey = "reviewPromptMoments"
    private static let askedKey = "reviewPromptAsked"

    static func noteMoment() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: askedKey) else { return }
        let count = defaults.integer(forKey: countKey) + 1
        defaults.set(count, forKey: countKey)
        if count >= 3 {
            defaults.set(true, forKey: askedKey)
            defaults.set(true, forKey: dueKey)
        }
    }
}
