import Foundation
import Testing
import BibleFeedKit

@Suite struct PrayerTimelineTests {
    private let audio = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("../../../../BibleApp/BibleApp/Resources/audio")

    @Test func bundledCaptionsAreReachableAfterSeeking() throws {
        let episodes = try EpisodeCatalog.decode(Data(contentsOf: audio.appendingPathComponent("episodes.json")))
        for episode in episodes {
            let file = try #require(episode.transcript)
            let data = try Data(contentsOf: audio.appendingPathComponent(file))
            let timeline = try #require(PrayerTimeline(data: data, duration: episode.durationSeconds))
            let captions = timeline.captions
            var previousEnd = 0.0
            for line in timeline.transcript.lines {
                let end = try #require(line.end)
                #expect(previousEnd <= line.start && line.start < end && end <= episode.durationSeconds)
                #expect(timeline.transcript.line(at: line.start) == line)
                // A displayed caption can combine adjacent fragments of one sentence.
                for time in [line.start, end.nextDown] {
                    #expect(captions.line(at: time)?.text.contains(line.text) == true,
                            "\(file) at \(time) · \(line.text)")
                }
                previousEnd = end
            }
        }
    }

    @Test func correctedPassagesFollowTheRecording() throws {
        let episodes = try EpisodeCatalog.decode(Data(contentsOf: audio.appendingPathComponent("episodes.json")))
        let samples: [(String, Double, String)] = [
            ("peace-en", 29, "There is no hurry here."),
            ("guidance-en", 29, "There is no hurry here."),
            ("guidance-en", 222, "It does not say the whole map"),
            ("strength-en", 29, "There is no hurry here."),
            ("strength-en", 137, "Soar."),
            ("strength-en", 398.5, "Take one more slow breath."),
            ("grief-en", 111, "It comes in waves"),
            ("love-en", 273, "Who first loved you"),
            ("forgiveness-en", 303, "And is there someone"),
            ("gratitude-en", 95.6, "In every thing."),
            ("gratitude-en", 142.7, "In every thing."),
            ("purpose-en", 92, "They were exiles."),
            ("purpose-en", 96, "They did not want"),
            ("purpose-en", 109.4, "Build houses."),
            ("purpose-en", 121.8, "That changes how we hear")
        ]
        for (id, time, phrase) in samples {
            let episode = try #require(episodes.first { $0.id == id })
            let file = try #require(episode.transcript)
            let data = try Data(contentsOf: audio.appendingPathComponent(file))
            let timeline = try #require(PrayerTimeline(data: data, duration: episode.durationSeconds))
            #expect(timeline.captions.line(at: time)?.text.contains(phrase) == true, "\(id) at \(time)")
        }
    }

    @Test func allBundledPrayersHaveSafeCutsAndGaps() throws {
        let episodes = try EpisodeCatalog.decode(Data(contentsOf: audio.appendingPathComponent("episodes.json")))
        #expect(Set(episodes.map(\.id)) == Set(Topic.allCases.map { $0.rawValue + "-en" }))
        for episode in episodes {
            let name = try #require(episode.transcript)
            let data = try Data(contentsOf: audio.appendingPathComponent(name))
            let t = try #require(PrayerTimeline(data: data, duration: episode.durationSeconds))
            #expect(FileManager.default.fileExists(atPath: audio.appendingPathComponent(episode.file).path))
            if episode.id == "guidance-en" {
                #expect(t.passageIDs == ["PRO.3.5", "PRO.3.6"])
            } else {
                #expect(t.passageIDs == [t.verseID])
            }
            #expect(t.verseStart > t.scripture)
            #expect(t.transcript.line(at: t.verseStart)?.start == t.verseStart)
            #expect(t.opening.hasPrefix("Father,") || t.opening.hasPrefix("Lord,"))
            #expect(t.transcript.line(at: t.reflection)?.text == "Now let us reflect.")
            let before = try #require(t.transcript.line(at: t.quick.lowerBound)?.end)
            #expect(before < t.quick.lowerBound)
            let next = try #require(t.transcript.lines.first { $0.start > t.quick.upperBound })
            #expect(next.start - t.quick.upperBound > 2)
            let gaps = t.transcript.lines.compactMap { line in line.end.flatMap { t.silence(at: $0) } }
            #expect(gaps.count >= 10)
            for gap in gaps {
                #expect(t.silence(at: gap.repeatFrom) == nil)
                #expect(t.silence(at: gap.resumeAt) == nil)
            }
            #expect(PrayerTimeline(data: data, duration: t.quick.upperBound - 1) == nil)
        }
    }

    @Test func captionsJoinVerseWithoutMovingGaps() throws {
        let data = try Data(contentsOf: audio.appendingPathComponent("anxiety-en.transcript.json"))
        let timeline = try #require(PrayerTimeline(data: data, duration: 391.398))
        let words = "Casting all your care upon him; for he careth for you."
        let captions = timeline.captions
        #expect(timeline.verseStart == 46.77)
        #expect(captions.line(at: 46.77)?.text == words)
        #expect(captions.line(at: 49)?.text == words)
        #expect(timeline.transcript.line(at: 49)?.text == "for he careth for you.")
        #expect(timeline.silence(at: 238)?.start == 229.36)
        #expect(timeline.silence(at: 246.75) == nil)
    }

    @Test func repeatIncludesTheWholeQuestion() throws {
        let data = try Data(contentsOf: audio.appendingPathComponent("worth-en.transcript.json"))
        let timeline = try #require(PrayerTimeline(data: data, duration: 369))
        let lines = timeline.transcript.lines
        let opening = try #require(lines.first { $0.text.hasPrefix("What would change") })
        let ending = try #require(lines.first { $0.text.hasSuffix("does not look away?") }?.end)
        let gap = try #require(timeline.silence(at: ending + 1))
        #expect(gap.repeatFrom == opening.start)
        #expect(gap.prompt.hasPrefix("What would change"))
        #expect(gap.prompt.hasSuffix("does not look away?"))
    }

    @Test func reflectionRetainsQuestionAndEndsExactlyAtNextLine() throws {
        let data = try Data(contentsOf: audio.appendingPathComponent("anxiety-en.transcript.json"))
        let t = try #require(PrayerTimeline(data: data, duration: 391.398))
        #expect(t.verseID == "1PE.5.7")
        #expect(t.silence(at: 229.35) == nil)
        let gap = try #require(t.silence(at: 229.36))
        #expect(gap.prompt == "What is the worry that keeps returning?")
        #expect(gap.repeatFrom == 223.64)
        #expect(gap.resumeAt == 246.75)
        #expect(t.silence(at: 246.75) == nil)
        #expect(t.transcript.line(at: 375)?.text == "Remind me that you care for me.")
        #expect(PrayerTimeline(data: Data("{}".utf8), duration: 400) == nil)
    }
}
