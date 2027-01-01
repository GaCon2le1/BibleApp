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
    var preferredTranslationRaw: String = Translation.bsb.rawValue
    var lastReadID: String = "PSA.23.2"
    var readingHistory: [String] = []
    var highlightIDs: [String] = []
    var activeJourney: String = "Finding Peace"
    private var progressByJourney: [String: Int]?
    private var notesByVerse: [String: String]?
    private var moodsByDay: [String: String]?
    private var prayerDates: [String] = []
    private var dailyChoiceDate: Date?
    private var chosenVerseID: String?
    private var dailyHistory: [String: [String]]?
    private var dailyReadingDays: [String]?

    var journeyProgress: [String: Int] { progressByJourney ?? [:] }
    var notes: [String: String] { notesByVerse ?? [:] }

    init() {
        if FeatureFlags.compactLayout { preferredTranslationRaw = Translation.kjv.rawValue }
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

    func saveOnboarding(topics: Set<Topic>? = nil) throws {
        guard let context = modelContext else { throw CocoaError(.fileWriteUnknown) }
        let first = !hasCompletedOnboarding
        let previousTopics = topicsRaw
        if let topics { topicsRaw = topics.map(\.rawValue).sorted() }
        hasCompletedOnboarding = true
        do {
            #if DEBUG
            try SharedModelContainer.simulateFailure("-ribbonFailOnboarding")
            #endif
            try context.save()
        } catch {
            // SwiftData may still expose in-memory changes immediately after
            // a failed write. Keep the welcome screen mounted for retry.
            hasCompletedOnboarding = !first
            topicsRaw = previousTopics
            throw error
        }
        if first { Track.onboardingComplete.record() }
    }

    func setPreferredTranslation(_ translation: Translation) {
        guard preferredTranslationRaw != translation.rawValue else { return }
        preferredTranslationRaw = translation.rawValue
        Track.translationChange.record()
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
            Track.verseRemove.record()
        } else {
            savedIDs.append(id)
            Track.verseSave.record()
        }
    }

    func recordRead(_ id: String) {
        lastReadID = id
        readingHistory = [id] + readingHistory.filter { $0 != id }.prefix(99)
        markSeen(id)
    }

    func toggleHighlight(_ id: String) {
        if highlightIDs.contains(id) {
            highlightIDs.removeAll { $0 == id }
        } else {
            highlightIDs.insert(id, at: 0)
        }
    }

    func setNote(_ text: String, for id: String) {
        var updated = notes
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        updated[id] = trimmed.isEmpty ? nil : trimmed
        notesByVerse = updated
    }

    func advanceJourney(_ title: String, through day: Int) {
        var updated = journeyProgress
        updated[title] = max(updated[title, default: 0], min(day, 7))
        progressByJourney = updated
        activeJourney = title
    }

    private func key(for date: Date) -> String {
        DailyJourney.key(for: date)
    }

    func dailyJourney(on date: Date, journalKeys: [String]) -> DailyJourney {
        DailyJourney(on: date, readingDays: Set(dailyReadingDays ?? []),
                     prayerDates: Set(prayerDates), journalKeys: journalKeys)
    }

    /// Choosing a mood also marks a verse seen, so seenIDs and activeDays
    /// cannot tell us whether the person actually read today's passage.
    func finishDailyReading(on date: Date, verseID: String) {
        let day = key(for: date)
        var days = dailyReadingDays ?? []
        guard !days.contains(day) else { return }
        days.append(day)
        dailyReadingDays = days
        markSeen(verseID)
    }

    func mood(on day: Date) -> RibbonMood? {
        guard let name = moodsByDay?[key(for: day)] else { return nil }
        return RibbonMood.all.first { $0.name == name }
    }

    func recordedVerse(on date: Date) -> String? {
        dailyHistory?[key(for: date)]?.last
    }

    func setMood(_ mood: RibbonMood?, on date: Date, in store: ContentStore) {
        if let mood, self.mood(on: date) == mood, chosenVerseID != nil { return }
        let current = dailyVerseID(in: store, on: date)
        var moods = moodsByDay ?? [:]
        moods[key(for: date)] = mood?.name
        moodsByDay = moods
        dailyChoiceDate = date
        chosenVerseID = nil
        if let mood {
            chooseNext(for: mood, on: date, in: store, current: current)
        }
    }

    func chooseNext(for mood: RibbonMood?, on date: Date, in store: ContentStore, current: String) {
        var history = dailyHistory ?? [:]
        let calendar = Calendar(identifier: .gregorian)
        let recent = Set((0...30).flatMap { offset -> [String] in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: date) else { return [] }
            return history[key(for: day)] ?? []
        })
        let readings = store.readings(for: topics)
        guard let id = readings.next(topic: mood?.topic, anchors: mood?.verseIDs ?? [],
                                     excluding: recent, current: current, seen: seenSet) else { return }
        let today = key(for: date)
        var visits = history[today] ?? []
        if !visits.contains(current) { visits.append(current) }
        visits.removeAll { $0 == id }
        visits.append(id)
        history[today] = visits
        dailyHistory = history
        chosenVerseID = id
        dailyChoiceDate = date
        markSeen(id)
    }

    func dailyVerseID(in store: ContentStore, on date: Date) -> String {
        if let dailyChoiceDate, Calendar.current.isDate(dailyChoiceDate, inSameDayAs: date),
           let chosenVerseID { return chosenVerseID }
        return store.readings(for: topics).verse(on: date) ?? "PSA.23.2"
    }

    func hasPrayed(on date: Date, evening: Bool) -> Bool {
        prayerDates.contains(key(for: date) + (evening ? "-pm" : "-am"))
    }

    func finishPrayer(on date: Date, evening: Bool, verseID: String) {
        if !hasPrayed(on: date, evening: evening) {
            prayerDates.append(key(for: date) + (evening ? "-pm" : "-am"))
        }
        markSeen(verseID)
    }
}
