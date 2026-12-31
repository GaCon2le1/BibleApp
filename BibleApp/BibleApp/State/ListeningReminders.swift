import BibleFeedKit
import Foundation
import Observation
import UserNotifications

@Observable final class ListeningReminders {
    static let shared = ListeningReminders()
    nonisolated static let prefix = "ribbon.listen."
    private let key = "ribbon.listening.routines"
    private let center = UNUserNotificationCenter.current()
    private(set) var routines: [ListeningRoutine]
    private(set) var busy = false
    private(set) var denied = false
    var error: String?
    var pending: UUID?

    private init() {
        if let data = SmartListening.defaults?.data(forKey: key),
           let stored = try? JSONDecoder().decode([ListeningRoutine].self, from: data) {
            routines = stored
        } else {
            routines = [
                .init(name: "Morning Prayer", hour: 6, minute: 30, collectionID: "blessings"),
                .init(name: "Midday Peace", hour: 12, minute: 30, days: Set(2...6), collectionID: "moment"),
                .init(name: "Sleep with Scripture", hour: 22, minute: 0, collectionID: "bedtime")
            ]
        }
    }

    // Suspend only routine notifications when upgrading to the compact layout.
    // Keep saved schedules, and leave the separate daily prayer reminder alone.
    func reconcileVisibility() async {
        guard !BibleAppApp.isRunningUITests else { return }
        let suspendedKey = "ribbon.listening.routines.suspended"
        if !FeatureFlags.listeningRoutine {
            let pending = await center.pendingNotificationRequests().map(\.identifier)
            let delivered = await center.deliveredNotifications().map(\.request.identifier)
            center.removePendingNotificationRequests(withIdentifiers: pending.filter { $0.hasPrefix(Self.prefix) })
            center.removeDeliveredNotifications(withIdentifiers: delivered.filter { $0.hasPrefix(Self.prefix) })
            SmartListening.defaults?.set(true, forKey: suspendedKey)
        } else if SmartListening.defaults?.bool(forKey: suspendedKey) == true {
            do {
                for routine in routines where routine.enabled {
                    for request in requests(routine) { try await center.add(request) }
                }
                SmartListening.defaults?.removeObject(forKey: suspendedKey)
            } catch {
                self.error = "Couldn’t restore reminders. Check notification settings and try again."
            }
        }
    }

    func refresh() async {
        guard !BibleAppApp.isRunningUITests else { return }
        denied = await center.notificationSettings().authorizationStatus == .denied
    }

    func requests(_ routine: ListeningRoutine) -> [UNNotificationRequest] {
        guard let collection = AudioCollection.find(routine.collectionID) else { return [] }
        return routine.schedule.map { time in
            let content = UNMutableNotificationContent()
            content.title = routine.name
            content.body = collection.title + " · Tap to listen"
            content.sound = .default
            let id = Self.prefix + routine.id.uuidString + "." + String(time.weekday ?? 0)
            return UNNotificationRequest(identifier: id, content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: time, repeats: true))
        }
    }

    func save(_ item: ListeningRoutine, delete: Bool = false) async -> Bool {
        guard FeatureFlags.listeningRoutine, !busy else { return false }
        busy = true
        error = nil
        defer { busy = false }
        let old = routines.first { $0.id == item.id }.map(requests) ?? []
        let next = delete ? [] : requests(item)
        if !delete && item.enabled && next.isEmpty {
            error = "Choose a day and a collection."
            return false
        }
        if !BibleAppApp.isRunningUITests {
            do {
                if !next.isEmpty {
                    guard try await center.requestAuthorization(options: [.alert, .sound]) else {
                        denied = true
                        error = "Allow notifications in Settings to enable reminders. You can still save a disabled routine."
                        return false
                    }
                    denied = false
                    let pending = await center.pendingNotificationRequests()
                    let replacing = Set(old.map(\.identifier))
                    guard pending.filter({ !replacing.contains($0.identifier) }).count + next.count <= 60 else {
                        error = "Turn off another reminder or choose fewer days."
                        return false
                    }
                    for request in next { try await center.add(request) }
                }
                let removed = Set(old.map(\.identifier)).subtracting(next.map(\.identifier))
                center.removePendingNotificationRequests(withIdentifiers: Array(removed))
                center.removeDeliveredNotifications(withIdentifiers: old.map(\.identifier))
            } catch {
                center.removePendingNotificationRequests(withIdentifiers: next.map(\.identifier))
                for request in old { try? await center.add(request) }
                self.error = "Couldn’t update reminders. Check notification settings and try again."
                return false
            }
        }
        routines.removeAll { $0.id == item.id }
        if !delete { routines.append(item) }
        routines.sort { ($0.hour, $0.minute, $0.name) < ($1.hour, $1.minute, $1.name) }
        SmartListening.defaults?.set(try? JSONEncoder().encode(routines), forKey: key)
        return true
    }
}
