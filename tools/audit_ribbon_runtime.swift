// Compiled by audit_ribbon_data.py against the production BibleFeedKit sources.
import Foundation
import BibleFeedKit

@main struct RuntimeAudit {
    struct TimelinePayload: Encodable {
        let translation = "KJV"
        let book: String
        let chapter: Int
        let startsMs: [Int]
    }

    struct Report: Encodable {
        var errors = [String]()
        var schedules = [String: [String]]()
        var prayerSelections = 0
        var highlights = 0
        var intervals = 0
        var recordings = 0
        var skippedCaptions = [String]()
    }

    static func main() throws {
        let decoder = JSONDecoder()
        let resources = "BibleApp/BibleApp/Resources/"
        func data(_ path: String) throws -> Data {
            try Data(contentsOf: URL(fileURLWithPath: path + ".json"))
        }
        func load<T: Decodable>(_ path: String) throws -> T {
            try decoder.decode(T.self, from: data(path))
        }
        let library = try ScriptureLibrary { name in
            switch name {
            case "bible_books": return try data(resources + "json/" + name)
            case "cpdv_verse_map": return try data("data/curation/" + name)
            default: return try data("data/source/" + name)
            }
        }
        var report = Report()
        let starts: [String: [Int]] = try load("workers/kjv-audio/verse-starts")
        let durations: [String: Double] = try load(CommandLine.arguments[1])
        for book in library.books(for: .kjv) {
            for chapter in 1...book.chapters {
                let key = "\(book.id).\(chapter)"
                let payload = TimelinePayload(book: book.id, chapter: chapter, startsMs: starts[key] ?? [])
                let encoded = try JSONEncoder().encode(payload)
                guard let timeline = try? decoder.decode(VerseTimeline.self, from: encoded),
                      let summary = library.chapterSummary(book: book.id, number: chapter, translation: .kjv),
                      timeline.startsMs.count == summary.count else {
                    report.errors.append("Timeline \(key)")
                    continue
                }
                for (i, ms) in timeline.startsMs.enumerated() {
                    let time = Double(ms) / 1000
                    guard timeline.verse(at: time) == i + 1,
                          timeline.verse(at: time - 0.001) == (i == 0 ? nil : i) else {
                        report.errors.append("Highlight \(key).\(i + 1)")
                        continue
                    }
                    report.highlights += 1
                    if let duration = durations[key] {
                        let end = i + 1 == summary.count ? duration : Double(timeline.startsMs[i + 1]) / 1000
                        guard time < end, timeline.interval(for: i + 1, count: summary.count,
                                                           duration: duration) == time..<end else {
                            report.errors.append("Interval \(key).\(i + 1)")
                            continue
                        }
                        report.intervals += 1
                    }
                }
            }
        }
        let feed: FeedIndex = try load(resources + "json/feed_index")
        let candidates: [String] = try load(resources + "json/daily_candidates")
        let prayers: DailyPrayers = try load(resources + "json/daily_prayers")
        let ids = Set(feed.verses.map(\.id))
        for id in ids {
            for edition in Translation.allCases where library.verse(id, translation: edition)?.text.isEmpty != false {
                report.errors.append("Feed \(edition.rawValue) \(id)")
            }
        }
        let audio = resources + "audio/"
        let episodes = try EpisodeCatalog.decode(data(audio + "episodes"))
        let psalms: [PrayerPsalm] = try load(audio + "prayer-psalms")
        var topics = Set<Topic>()
        func valid(_ timeline: PrayerTimeline) -> Bool {
            timeline.passageIDs.allSatisfy { library.verse($0, translation: .kjv)?.text.isEmpty == false }
        }
        for mood in RibbonMood.all {
            for id in mood.verseIDs where !ids.contains(id) {
                report.errors.append("Mood \(mood.name) \(id)")
            }
            guard let episode = episodes.first(where: { $0.id == mood.topic.rawValue + "-en" }),
                  let file = episode.transcript,
                  let transcript = FileManager.default.contents(atPath: audio + file),
                  let timeline = PrayerTimeline(data: transcript, duration: episode.durationSeconds),
                  valid(timeline) else {
                report.errors.append("Prayer \(mood.name)")
                continue
            }
            topics.insert(mood.topic)
            let captions = timeline.captions
            for (index, line) in timeline.transcript.lines.enumerated() where line.end == line.start {
                let current = captions.line(at: line.start)
                if current?.text.contains(line.text) != true {
                    report.skippedCaptions.append("\(episode.id)#\(index + 1)")
                }
            }
            report.recordings += 1
        }
        for psalm in psalms {
            if let timeline = PrayerTimeline(psalm: psalm), valid(timeline), topics.contains(psalm.topic) {
                report.recordings += 1
            } else {
                report.errors.append("Psalm \(psalm.episode.id)")
            }
        }
        if topics != Set(Topic.allCases) { report.errors.append("Incomplete mood catalog") }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        let start = calendar.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 12))!
        let history = PrayerHistory()
        let profiles: [(String, Set<Topic>)] = [("default", []), ("all", Set(Topic.allCases))]
            + Topic.allCases.map { ($0.rawValue, [$0]) }
        guard ids.count == feed.verses.count else {
            throw CocoaError(.fileReadCorruptFile)
        }
        for (profile, interests) in profiles {
            let plan = DailyReadings(index: feed.verses, candidates: candidates, interests: interests)
            var year = [String]()
            for offset in 0..<365 {
                let date = calendar.date(byAdding: .day, value: offset, to: start)!
                if let id = plan.verse(on: date, calendar: calendar), ids.contains(id) { year.append(id) }
                if profile == "all" { continue }
                let mood = interests.first
                for evening in [false, true] {
                    let topic = history.recommendation(mood: mood, evening: evening, date: date, calendar: calendar)
                    if topics.contains(topic), mood == nil || topic == mood,
                       let text = prayers.text(for: mood, evening: evening, on: date, calendar: calendar),
                       !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        report.prayerSelections += 1
                    } else {
                        report.errors.append("Prayer selection \(profile) day \(offset + 1)")
                    }
                }
            }
            if Set(year).count != 365 { report.errors.append("Today \(profile) \(Set(year).count)/365") }
            report.schedules[profile] = year
        }
        FileHandle.standardOutput.write(try JSONEncoder().encode(report))
    }
}
