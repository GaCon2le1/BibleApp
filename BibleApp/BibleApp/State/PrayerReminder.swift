import Foundation
import UserNotifications
import Observation

@Observable final class PrayerReminder: NSObject, UNUserNotificationCenterDelegate {
    static let shared = PrayerReminder()
    nonisolated private static let identifier = "ribbon.prayer.daily"
    var opened = false
    private(set) var time: Date?
    private(set) var denied = false
    private(set) var busy = false
    private(set) var error: String?
    private let center = UNUserNotificationCenter.current()

    func refresh() async {
        guard !BibleAppApp.isRunningUITests, !busy else { return }
        let status = await center.notificationSettings().authorizationStatus
        let requests = await center.pendingNotificationRequests()
        guard !busy else { return }
        denied = status == .denied
        let request = requests.first { $0.identifier == Self.identifier }
        time = (request?.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
    }

    func schedule(_ date: Date) async {
        guard !busy else { return }
        error = nil
        busy = true
        defer { busy = false }
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let content = UNMutableNotificationContent()
        content.title = "A quiet moment"
        content.body = "Your daily prayer is ready when you are."
        content.sound = .default
        let request = UNNotificationRequest(identifier: Self.identifier, content: content, trigger: trigger)
        do {
            if !BibleAppApp.isRunningUITests {
                guard try await center.requestAuthorization(options: [.alert, .sound]) else {
                    denied = true
                    return
                }
                try await center.add(request)
            }
            denied = false
            if time == nil { Track.reminderToggle(on: true) }
            time = trigger.nextTriggerDate()
        } catch {
            self.error = "Couldn’t set a reminder. Please try again."
        }
    }

    func disable() {
        guard !busy else { return }
        if !BibleAppApp.isRunningUITests {
            center.removePendingNotificationRequests(withIdentifiers: [Self.identifier])
            center.removeDeliveredNotifications(withIdentifiers: [Self.identifier])
        }
        if time != nil { Track.reminderToggle(on: false) }
        error = nil
        time = nil
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                             willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        FeatureFlags.listeningRoutine && notification.request.identifier.hasPrefix(ListeningReminders.prefix) ? [.banner, .list] : []
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                             didReceive response: UNNotificationResponse) async {
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier else { return }
        let id = response.notification.request.identifier
        if id == Self.identifier {
            await MainActor.run { self.opened = true }
        } else if FeatureFlags.listeningRoutine, id.hasPrefix(ListeningReminders.prefix),
                  let uuid = UUID(uuidString: String(id.dropFirst(ListeningReminders.prefix.count).prefix(36))) {
            await MainActor.run { ListeningReminders.shared.pending = uuid }
        }
    }
}
