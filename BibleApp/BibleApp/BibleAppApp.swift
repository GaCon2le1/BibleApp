import SwiftUI
import SwiftData
import UserNotifications
import FirebaseCore

@main
struct BibleAppApp: App {
    @State private var ads = AdsCoordinator()

    init() {
        guard !Self.isRunningUITests else { return }
        FirebaseApp.configure()
        UNUserNotificationCenter.current().delegate = PrayerReminder.shared
    }

    static var isRunningUITests: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-ribbonUITest")
        #else
        false
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ContentView(ads: ads)
                .task {
                    guard !Self.isRunningUITests else { return }
                    await ListeningReminders.shared.reconcileVisibility()
                }
        }
        .modelContainer(SharedModelContainer.shared)
    }
}
