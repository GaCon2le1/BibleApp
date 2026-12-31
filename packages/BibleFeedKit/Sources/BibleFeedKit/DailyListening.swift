import Foundation

public enum ListeningPeriod: String, CaseIterable, Identifiable, Sendable {
    case morning, midday, evening, bedtime
    public var id: Self { self }

    public static func current(at date: Date, calendar: Calendar = .current) -> Self {
        switch calendar.component(.hour, from: date) {
        case 5..<12: .morning
        case 12..<18: .midday
        case 18..<21: .evening
        default: .bedtime
        }
    }

    public var minutes: Int {
        switch self {
        case .morning: 5
        case .midday: 3
        case .evening: 7
        case .bedtime: 20
        }
    }

    public func topic(on date: Date, mood: Topic?, calendar: Calendar = .current) -> Topic {
        if let mood { return mood }
        let rotation: [Topic] = switch self {
        case .morning: [.hope, .strength, .guidance, .purpose, .gratitude]
        case .midday: [.guidance, .anxiety, .love, .worth, .strength]
        case .evening: [.gratitude, .forgiveness, .love, .hope, .peace]
        case .bedtime: [.peace, .anxiety, .grief, .love, .peace]
        }
        let day = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
        return rotation[(day - 1) % rotation.count]
    }
}

/// Source cuts stay in the master's clock. Session positions include the
/// introductory breaths and a final stretch of ambience with no narration.
public struct DailyListening: Sendable {
    public enum Stage: String, CaseIterable, Identifiable, Sendable {
        case breathe, scripture, reflect, pray, rest
        public var id: Self { self }
    }

    public struct Segment: Identifiable, Sendable {
        public let id: Stage
        public let range: Range<Double>
        public let source: Range<Double>?
    }

    public let segments: [Segment]
    public let duration: Double
    public let captions: Transcript

    public init?(period: ListeningPeriod, timeline t: PrayerTimeline) {
        let total = Double(period.minutes * 60)
        let breathing = 16.0
        let lines = t.transcript.lines
        guard t.scripture < t.reflection, t.reflection < t.quick.lowerBound else { return nil }
        // Use the gap after the second reading for the shorter midday version.
        let breaks = zip(lines, lines.dropFirst()).compactMap { a, b -> Double? in
            guard let end = a.end, b.start - end >= 5 else { return nil }
            return (end + b.start) / 2
        }
        let readingEnd: Double
        if period == .midday {
            guard let gap = breaks.first(where: { t.verseStart < $0 && $0 < t.reflection }) else { return nil }
            readingEnd = gap
        } else { readingEnd = t.reflection }
        let reading = t.scripture..<readingEnd
        let reflectAt = breathing + readingEnd - t.scripture
        let prayLength = t.quick.upperBound - t.quick.lowerBound
        let limit = total - reflectAt - prayLength - 8
        // Never cut through a spoken question or shorten the prayer itself.
        let ends = breaks.filter { t.reflection < $0 && $0 < t.quick.lowerBound } + [t.quick.lowerBound]
        guard let end = ends.last(where: { $0 - t.reflection <= limit }) else { return nil }
        let prayAt = reflectAt + (end - t.reflection)
        let restAt = prayAt + prayLength
        let parts = [
            Segment(id: .breathe, range: 0..<breathing, source: nil),
            Segment(id: .scripture, range: breathing..<reflectAt, source: reading),
            Segment(id: .reflect, range: reflectAt..<prayAt, source: t.reflection..<end),
            Segment(id: .pray, range: prayAt..<restAt, source: t.quick),
            Segment(id: .rest, range: restAt..<total, source: nil)
        ]
        segments = parts
        duration = total
        let words = t.captions.lines
        captions = Transcript(lines: parts.flatMap { part -> [TranscriptLine] in
            guard let source = part.source else { return [] }
            let delta = part.range.lowerBound - source.lowerBound
            return words.filter { source.contains($0.start) }.map {
                TranscriptLine(start: $0.start + delta, end: $0.end.map { $0 + delta }, text: $0.text)
            }
        })
    }

    public func segment(at seconds: Double) -> Segment {
        segments.last(where: { $0.range.lowerBound <= seconds }) ?? segments[0]
    }
}

/// Wall-clock time spent playing. Seeks and the selected playback speed
/// never change this counter. Supply a monotonic clock in seconds.
public struct ListeningClock: Sendable {
    private var since: Double?
    public init() {}

    public mutating func update(playing: Bool, at now: Double) -> Double {
        defer { since = playing ? now : nil }
        guard let since else { return 0 }
        return max(0, now - since)
    }
}
