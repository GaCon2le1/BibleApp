import SwiftUI
import SwiftData
import FirebaseCore

@main
struct BibleAppApp: App {
    @State private var ads = AdsCoordinator()

    init() {
        FirebaseApp.configure()
    }

    var body: some Scene {
        WindowGroup {
            ContentView(ads: ads)
                .task {
                    ads.start()
                    await ads.requestTrackingAuthorizationIfNeeded()
                }
        }
        .modelContainer(SharedModelContainer.shared)
    }
}
