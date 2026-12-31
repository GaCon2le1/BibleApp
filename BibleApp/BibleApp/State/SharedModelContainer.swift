import SwiftData
import Foundation

/// One store shared by the UI and by Lock Screen intents, which can run
/// with no scene attached. Uses the same default location as the previous
/// `.modelContainer(for: UserState.self)`, so existing data carries over.
enum SharedModelContainer {
    static let shared: ModelContainer = {
        do {
            if BibleAppApp.isRunningUITests {
                #if DEBUG
                if let token = ProcessInfo.processInfo.environment["RIBBON_PLAYLIST_TEST"].flatMap(UUID.init(uuidString:)) {
                    let store = URL.cachesDirectory.appending(component: token.uuidString + ".store")
                    return try ModelContainer(for: UserState.self, JournalEntry.self, ListeningEntry.self, SavedSession.self,
                                              PersonalPlaylist.self, configurations: ModelConfiguration(url: store))
                }
                #endif
                return try ModelContainer(for: UserState.self, JournalEntry.self, ListeningEntry.self, SavedSession.self, PersonalPlaylist.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            }
            return try ModelContainer(for: UserState.self, JournalEntry.self, ListeningEntry.self, SavedSession.self, PersonalPlaylist.self)
        } catch {
            fatalError("Could not create the model container: \(error)")
        }
    }()
}
