import SwiftUI
import SwiftData
import UserNotifications

@main
struct BibleAppApp: App {
    @State private var profile = Result { try SharedModelContainer.loadProfile() }
    @State private var showingSupport = false
    @State private var ads = AdsCoordinator()

    init() {
        guard !Self.isRunningUITests else { return }
        UsageAnalytics.shared.restoreConsent()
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
            switch profile {
            case let .success((container, state)):
                ContentView(state: state, ads: ads)
                    .modelContainer(container)
                    .task {
                        guard !Self.isRunningUITests else { return }
                        await ListeningReminders.shared.reconcileVisibility()
                    }
            case .failure:
                ContentUnavailableView {
                    Label("Couldn’t open your library", systemImage: "externaldrive.badge.exclamationmark")
                } description: {
                    Text("Check available storage and try again. If this continues, contact support before removing the app.")
                } actions: {
                    Button("Try again") {
                        profile = Result { try SharedModelContainer.loadProfile() }
                    }
                    .accessibilityIdentifier("storage.retry")
                    Button("Contact Support") { showingSupport = true }
                }
                .sheet(isPresented: $showingSupport) { NavigationStack { SupportView() } }
                .tint(.ribbonRed)
                .background(Color.ribbonCream)
                .preferredColorScheme(.light)
            }
        }
    }
}
