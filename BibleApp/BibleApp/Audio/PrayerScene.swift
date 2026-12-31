import Foundation

enum PrayerScene: String, CaseIterable, Identifiable {
    case night, dawn, rain, forest, sky, sea

    var id: Self { self }
    var artwork: String { "Ribbon" + rawValue.capitalized }

    var title: String {
        switch self {
        case .night: "Midnight stars"
        case .dawn: "Golden sunrise"
        case .rain: "Rainy window"
        case .forest: "Sacred forest"
        case .sky: "Heavenly sky"
        case .sea: "Peaceful lake"
        }
    }

    var sound: PrayerSound {
        switch self {
        case .night: .fire
        case .dawn, .forest: .forest
        case .rain: .rain
        case .sky: .voice
        case .sea: .ocean
        }
    }

    static func preferred(evening: Bool) -> Self {
        if !BibleAppApp.isRunningUITests,
           let name = UserDefaults.standard.string(forKey: "prayer.scene"),
           let scene = Self(rawValue: name) { return scene }
        return evening ? .night : .dawn
    }

    func remember() {
        guard !BibleAppApp.isRunningUITests else { return }
        UserDefaults.standard.set(rawValue, forKey: "prayer.scene")
    }
}
