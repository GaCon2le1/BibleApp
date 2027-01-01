import SwiftData
import Foundation

/// One store shared by the UI and by Lock Screen intents, which can run
/// with no scene attached. Uses the same default location as the previous
/// `.modelContainer(for: UserState.self)`, so existing data carries over.
enum SharedModelContainer {
    private static var cached: ModelContainer?

    static func open() throws -> ModelContainer {
        if let cached { return cached }
        #if DEBUG
        try simulateFailure("-ribbonFailOpen")
        #endif
        let container = try makeContainer()
        cached = container
        return container
    }

    static func loadProfile() throws -> (ModelContainer, UserState) {
        let container = try open()
        let context = container.mainContext
        context.autosaveEnabled = true
        var request = FetchDescriptor<UserState>()
        request.fetchLimit = 1
        if let profile = try context.fetch(request).first { return (container, profile) }
        let profile = UserState()
        context.insert(profile)
        do {
            #if DEBUG
            try simulateFailure("-ribbonFailCreate")
            #endif
            try context.save()
            return (container, profile)
        } catch {
            context.rollback()
            throw error
        }
    }

    #if DEBUG
    private static var simulated: Set<String> = []
    static func simulateFailure(_ argument: String) throws {
        guard BibleAppApp.isRunningUITests, ProcessInfo.processInfo.arguments.contains(argument),
              simulated.insert(argument).inserted else { return }
        throw CocoaError(.fileWriteOutOfSpace)
    }
    #endif

    private static func makeContainer() throws -> ModelContainer {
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
    }
}
