import Foundation
import BibleFeedKit

/// How the user says they feel, mapped onto the 12 topics the verse library
/// is tagged with.
enum Mood: String, CaseIterable, Identifiable {
    case anxious, grieving, doubting, thankful, weary, lost
    case restless, discouraged, lonely, guilty, aimless, unworthy

    var id: String { rawValue }

    /// The six chips shown on Today; the rest live behind "More".
    static let featured: [Mood] = [.anxious, .grieving, .doubting, .thankful, .weary, .lost]

    var topic: Topic {
        switch self {
        case .anxious: .anxiety
        case .grieving: .grief
        case .doubting: .doubt
        case .thankful: .gratitude
        case .weary: .strength
        case .lost: .guidance
        case .restless: .peace
        case .discouraged: .hope
        case .lonely: .love
        case .guilty: .forgiveness
        case .aimless: .purpose
        case .unworthy: .worth
        }
    }

    var title: String { rawValue.capitalized }

    /// A few words saying what the mood means, shown under its name.
    var hint: String {
        switch self {
        case .anxious: "Worry won't let go"
        case .grieving: "Missing someone"
        case .doubting: "Faith feels far"
        case .thankful: "Counting blessings"
        case .weary: "Running on empty"
        case .lost: "Not sure which way"
        case .restless: "Can't find peace"
        case .discouraged: "Hope is low"
        case .lonely: "Feeling alone"
        case .guilty: "Carrying regret"
        case .aimless: "Searching for purpose"
        case .unworthy: "Feeling not enough"
        }
    }

    /// Face illustration in Assets.xcassets/MoodFaces (mockup mood-faces-v2, F2).
    var face: String { "mood-\(rawValue)" }

    var symbol: String {
        switch self {
        case .anxious: "wind"
        case .grieving: "drop"
        case .doubting: "questionmark.circle"
        case .thankful: "heart"
        case .weary: "battery.25percent"
        case .lost: "safari"
        case .restless: "tornado"
        case .discouraged: "cloud.rain"
        case .lonely: "person"
        case .guilty: "arrow.uturn.backward.circle"
        case .aimless: "signpost.right"
        case .unworthy: "hand.raised"
        }
    }

    var eyebrow: String {
        switch self {
        case .grieving: "For when you're grieving"
        case .thankful: "For a thankful heart"
        case .unworthy: "For when you feel not enough"
        default: "For when you feel \(rawValue)"
        }
    }
}

enum MoodVerse {
    /// Picks a verse for `mood`, stable for a given day and `offset`, so
    /// reopening the app shows the same verse until the user asks for another.
    static func entry(for mood: Mood,
                      in verses: [VerseIndexEntry],
                      on date: Date,
                      offset: Int,
                      calendar: Calendar = .current) -> VerseIndexEntry? {
        let tagged = verses.filter { $0.topics.contains(mood.topic) }
        let tierOne = tagged.filter { $0.tier == 1 }
        let pool = tierOne.count >= 10 ? tierOne : tagged
        guard !pool.isEmpty else { return nil }
        let epoch = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0))
        let days = calendar.dateComponents([.day], from: epoch, to: calendar.startOfDay(for: date)).day ?? 0
        let moodIndex = Mood.allCases.firstIndex(of: mood) ?? 0
        let start = days &* 7919 &+ moodIndex &* 131
        let index = ((start &+ offset) % pool.count + pool.count) % pool.count
        return pool[index]
    }
}
