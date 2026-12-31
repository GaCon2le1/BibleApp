import Foundation

/// Markers are authored against one recording, in absolute seconds.
/// Ordinary episodes can still use a transcript without prayer markers.
public struct PrayerTimeline: Sendable {
    private struct Markers: Decodable {
        let verseID: String
        let verseStart: Double?
        let additionalVerseIDs: [String]?
        let scripture, reflection, start, end: Double
    }

    private struct Source: Decodable {
        let prayer: Markers
        let lines: [TranscriptLine]
    }

    public struct Silence: Equatable, Sendable {
        public let start: Double
        public let prompt: String
        public let repeatFrom: Double
        public let resumeAt: Double
    }

    public let verseID: String
    public let scripture: Double
    public let verseStart: Double
    public let passageIDs: [String]
    public let reflection: Double
    public let quick: Range<Double>
    public let transcript: Transcript
    public let opening: String

    public init?(psalm: PrayerPsalm) {
        let length = psalm.episode.durationSeconds
        let text = Transcript(lines: psalm.lines)
        guard let first = text.lines.first, first.start >= 0, first.start < 1,
              let last = text.lines.last, last.end == length, length.isFinite, !psalm.verseID.isEmpty,
              text.lines.allSatisfy({ !$0.text.isEmpty && $0.start < ($0.end ?? 0) }),
              zip(text.lines, text.lines.dropFirst()).allSatisfy({ $0.end == $1.start }) else { return nil }
        verseID = psalm.verseID
        passageIDs = [psalm.verseID]
        scripture = 0
        verseStart = 0
        reflection = length
        quick = 0..<length
        transcript = text
        opening = first.text
    }

    public init?(data: Data, duration: Double) {
        guard let source = try? JSONDecoder().decode(Source.self, from: data) else { return nil }
        let m = source.prayer
        let text = Transcript(lines: source.lines)
        guard !m.verseID.isEmpty, duration.isFinite, 0 < m.scripture, m.scripture < m.reflection,
              m.reflection < m.start, m.start < m.end, m.end <= duration,
              let first = text.lines.first(where: { $0.start >= m.start }),
              first.start - m.start < 1, first.start < m.end,
              let last = text.line(at: m.end), let end = last.end, end <= m.end,
              m.end - end < 2 else { return nil }
        verseID = m.verseID
        passageIDs = [m.verseID] + (m.additionalVerseIDs ?? [])
        scripture = m.scripture
        let start = m.verseStart ?? m.scripture
        guard (m.scripture..<m.reflection).contains(start) else { return nil }
        verseStart = start
        reflection = m.reflection
        quick = m.start..<m.end
        transcript = text
        opening = first.text
    }

    /// Join fragments from the recognizer without changing cut points or the timing
    /// used to identify a question and the silence after it.
    public var captions: Transcript {
        var joined = [TranscriptLine]()
        for line in transcript.lines {
            if let previous = joined.last, let end = previous.end,
               line.start >= end, line.start - end < 0.3,
               previous.text.count + line.text.count < 112,
               let last = previous.text.last, !".!?".contains(last),
               line.text.first?.isLowercase == true {
                joined[joined.count - 1] = TranscriptLine(start: previous.start, end: line.end,
                                                         text: previous.text + " " + line.text)
            } else {
                joined.append(line)
            }
        }
        return Transcript(lines: joined)
    }

    /// A normal sentence break keeps the current caption. Longer gaps invite
    /// personal prayer and can be repeated from the preceding question.
    public func silence(at time: Double) -> Silence? {
        let lines = transcript.lines
        guard let i = transcript.index(at: time), i + 1 < lines.count,
              let end = lines[i].end, end > lines[i].start, time >= end,
              lines[i + 1].start - end >= 5 else { return nil }
        var last = i
        if !lines[i].text.hasSuffix("?"), i > 0, lines[i - 1].text.hasSuffix("?"),
           lines[i].start - lines[i - 1].start < 9 {
            last -= 1
        }
        // Whisper splits some longer questions across two or three captions.
        var first = last
        while first > 0, last - first < 2,
              let previousEnd = lines[first - 1].end, lines[first].start - previousEnd < 2,
              let final = lines[first - 1].text.last, !".!?".contains(final) {
            first -= 1
        }
        let prompt = lines[first...last].map(\.text).joined(separator: " ")
        return Silence(start: end, prompt: prompt, repeatFrom: lines[first].start, resumeAt: lines[i + 1].start)
    }
}
