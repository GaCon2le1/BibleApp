import Foundation
import SwiftData
import BibleFeedKit

@Model
final class UserState {
    var seenIDs: [String] = []
    var savedIDs: [String] = []
    var topicsRaw: [String] = []
    var activeDays: [Date] = []
    var hasCompletedOnboarding: Bool = false
    var preferredTranslationRaw: String = Translation.kjv.rawValue
    /// The mood picked on Today and the verse shown for it. Only honored on
    /// the day it was picked; the next day Today starts from the verse of the day.
    var moodRaw: String?
    var moodVerseID: String?
    var moodDate: Date?
    var hasDismissedWidgetPrompt: Bool = false

    init() {}

    /// The verse picked for today's mood, if a mood was picked today.
    var todaysMoodVerseID: String? {
        guard let moodDate, Calendar.current.isDateInToday(moodDate) else { return nil }
        return moodVerseID
    }

    var todaysMood: String? {
        guard let moodDate, Calendar.current.isDateInToday(moodDate) else { return nil }
        return moodRaw
    }

    func setMood(_ raw: String?, verseID: String?) {
        moodRaw = raw
        moodVerseID = verseID
        moodDate = raw == nil ? nil : .now
    }

    var topics: Set<Topic> {
        Set(topicsRaw.compactMap(Topic.init(rawValue:)))
    }

    var preferredTranslation: Translation {
        Translation(rawValue: preferredTranslationRaw) ?? .kjv
    }

    var seenSet: Set<String> { Set(seenIDs) }
    var savedSet: Set<String> { Set(savedIDs) }

    var streak: Int {
        StreakCalculator.currentStreak(activeDays: Set(activeDays), today: .now)
    }

    func setTopics(_ topics: Set<Topic>) {
        topicsRaw = topics.map(\.rawValue).sorted()
        hasCompletedOnboarding = true
    }

    func setPreferredTranslation(_ translation: Translation) {
        preferredTranslationRaw = translation.rawValue
    }

    /// Marking a card seen is also what counts a day toward the streak.
    func markSeen(_ id: String) {
        if !seenIDs.contains(id) {
            seenIDs.append(id)
        }
        let today = Calendar.current.startOfDay(for: .now)
        if !activeDays.contains(where: { Calendar.current.isDate($0, inSameDayAs: today) }) {
            activeDays.append(today)
        }
    }

    func toggleSaved(_ id: String) {
        if let index = savedIDs.firstIndex(of: id) {
            savedIDs.remove(at: index)
        } else {
            savedIDs.append(id)
        }
    }

    func reopenTopicPicker() {
        hasCompletedOnboarding = false
    }
}
