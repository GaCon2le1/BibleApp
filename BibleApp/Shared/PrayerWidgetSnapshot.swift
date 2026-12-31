import Foundation

nonisolated struct PrayerWidgetSnapshot: Codable, Equatable {
    static let kind = "RibbonPrayer"
    var listenedDays: [Date] = []
    var canResume = false

    static var shared: Self {
        get {
            guard let data = UserDefaults(suiteName: VerseWidgetStore.groupID)?.data(forKey: kind),
                  let state = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
            return state
        }
        set {
            UserDefaults(suiteName: VerseWidgetStore.groupID)?.set(try? JSONEncoder().encode(newValue), forKey: kind)
        }
    }
}
