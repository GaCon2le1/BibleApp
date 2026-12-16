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
    /// One entry per day a mood was picked, as "yyyy-MM-dd=mood". The last
    /// pick of a day wins. Drives the mood icons in the streak week.
    var moodLog: [String] = []
    /// Chapters read to the end in the Bible tab, as "PSA.46".
    var readChapters: [String] = []
    /// Where the reader left off in the Bible tab.
    var lastReadBook: String?
    var lastReadChapter: Int = 0
    var lastReadVerse: Int = 0

    init() {}

    func isRead(book: String, chapter: Int) -> Bool {
        readChapters.contains("\(book).\(chapter)")
    }

    func readCount(of book: String) -> Int {
        readChapters.filter { $0.hasPrefix(book + ".") }.count
    }

    func markRead(book: String, chapter: Int) {
        let key = "\(book).\(chapter)"
        if !readChapters.contains(key) {
            readChapters.append(key)
            Track.chapterComplete(book: book, chapter: chapter)
        }
        markActiveToday()
    }

    func setReadingPosition(book: String, chapter: Int, verse: Int) {
        if lastReadBook != book { lastReadBook = book }
        if lastReadChapter != chapter { lastReadChapter = chapter }
        if lastReadVerse != verse { lastReadVerse = verse }
    }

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
        let key = Self.dayKey(.now)
        moodLog.removeAll { $0.hasPrefix(key + "=") }
        if let raw {
            moodLog.append("\(key)=\(raw)")
            markActiveToday()
            Track.moodSelect(raw)
            ReviewPrompt.noteMoment()
        }
    }

    /// Mood picked on each day, keyed by the start of that day.
    var moodsByDay: [Date: String] {
        var result: [Date: String] = [:]
        for entry in moodLog {
            let parts = entry.split(separator: "=", maxSplits: 1).map(String.init)
            guard parts.count == 2, let day = Self.date(fromKey: parts[0]) else { continue }
            result[day] = parts[1]
        }
        return result
    }

    var isActiveToday: Bool {
        activeDays.contains { Calendar.current.isDateInToday($0) }
    }

    /// Counts today toward the streak. Seeing the verse on Today is enough.
    func markActiveToday() {
        guard !isActiveToday else { return }
        activeDays.append(Calendar.current.startOfDay(for: .now))
    }

    private static func dayKey(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private static func date(fromKey key: String) -> Date? {
        let numbers = key.split(separator: "-").compactMap { Int($0) }
        guard numbers.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: numbers[0], month: numbers[1], day: numbers[2]))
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

    var longestStreak: Int {
        StreakCalculator.longestStreak(activeDays: Set(activeDays))
    }

    func setTopics(_ topics: Set<Topic>) {
        topicsRaw = topics.map(\.rawValue).sorted()
        if !hasCompletedOnboarding { Track.onboardingComplete() }
        hasCompletedOnboarding = true
    }

    func setPreferredTranslation(_ translation: Translation) {
        guard preferredTranslationRaw != translation.rawValue else { return }
        preferredTranslationRaw = translation.rawValue
        Track.translationChange(translation.rawValue)
    }

    /// Marking a card seen is also what counts a day toward the streak.
    func markSeen(_ id: String) {
        if !seenIDs.contains(id) {
            seenIDs.append(id)
        }
        markActiveToday()
    }

    func toggleSaved(_ id: String) {
        if let index = savedIDs.firstIndex(of: id) {
            savedIDs.remove(at: index)
            Track.verseSave(saved: false)
        } else {
            savedIDs.append(id)
            Track.verseSave(saved: true)
            ReviewPrompt.noteMoment()
        }
    }

    func reopenTopicPicker() {
        hasCompletedOnboarding = false
    }
}
