import Foundation
import Testing
import BibleFeedKit

private func timeline(_ starts: [Int], translation: String = "KJV") throws -> VerseTimeline {
    let data = Data("""
        {"translation":"\(translation)","book":"PSA","chapter":23,"startsMs":\(starts)}
        """.utf8)
    return try JSONDecoder().decode(VerseTimeline.self, from: data)
}

@Test func verseTimelineHandlesIntroAndSeekingInEitherDirection() throws {
    let psalm = try timeline([2700, 5860, 11780, 17700, 27300, 35900])
    #expect(psalm.book == "PSA")
    #expect(psalm.chapter == 23)
    #expect(psalm.verse(at: 2.699) == nil)
    #expect(psalm.verse(at: 2.7) == 1)
    #expect(psalm.verse(at: 5.859) == 1)
    #expect(psalm.verse(at: 5.86) == 2)
    #expect(psalm.verse(at: 38) == 6)
    #expect(psalm.verse(at: 23) == 4)
    #expect(psalm.verse(at: 0) == nil)
    #expect(psalm.verse(at: .infinity) == nil)
    #expect(psalm.verse(at: .nan) == nil)
}

@Test func verseTimelineRejectsInvalidOffsetsAndEditions() {
    for starts in [[], [-1], [1, 1], [2, 1]] {
        #expect(throws: DecodingError.self) { try timeline(starts) }
    }
    #expect(throws: DecodingError.self) { try timeline([0], translation: "BSB") }
}

@Test func bundledWaveformsCoverEveryRecordedChapter() throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("../../../..").standardizedFileURL
    let catalog = root.appendingPathComponent("BibleApp/BibleApp/Resources/json/kjv_waveforms.json")
    let offsets = root.appendingPathComponent("workers/kjv-audio/verse-starts.json")
    let decoder = JSONDecoder()
    let waveforms = try decoder.decode([String: Data].self, from: Data(contentsOf: catalog))
    let chapters = try decoder.decode([String: [Int]].self, from: Data(contentsOf: offsets))
    #expect(waveforms.count == 1189)
    #expect(waveforms.count == chapters.count)
    for (chapter, starts) in chapters {
        let waveform = try #require(waveforms["kjv." + chapter])
        let lastVerse = try #require(starts.last)
        #expect((waveform.count - 80) * 200 > lastVerse, "Missing meter data for \(chapter)")
        #expect(Set(waveform.prefix(80)).count > 1, "Flat waveform for \(chapter)")
    }
}

@Test func todayClipExcludesAnnouncementAndNextVerse() throws {
    let recording = try timeline([2700, 5860, 11780])
    #expect(recording.interval(for: 1, count: 3, duration: 20) == 2.7..<5.86)
    #expect(recording.interval(for: 2, count: 3, duration: 20) == 5.86..<11.78)
    #expect(recording.interval(for: 3, count: 3, duration: 20) == 11.78..<20.0)
    #expect(recording.interval(for: 0, count: 3, duration: 20) == nil)
    #expect(recording.interval(for: 4, count: 3, duration: 20) == nil)
    #expect(recording.interval(for: 1, count: 2, duration: 20) == nil)
    #expect(recording.interval(for: 1, count: 3, duration: 11) == nil)
    #expect(recording.interval(for: 3, count: 3, duration: .nan) == nil)
}
