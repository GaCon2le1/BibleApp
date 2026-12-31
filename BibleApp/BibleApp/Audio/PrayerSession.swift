import Foundation
import Observation
import BibleFeedKit

struct PrayerRecording {
    let episode: Episode
    let url: URL
    let timeline: PrayerTimeline
    let mood: RibbonMood

    var psalm: PrayerPsalm?
    var title: String { psalm?.episode.title ?? mood.prayerTitle }
    var favoriteID: String { psalm?.episode.id ?? mood.name }

    static let psalms: [PrayerRecording] = {
        guard let file = Bundle.main.url(forResource: "prayer-psalms", withExtension: "json"),
              let data = try? Data(contentsOf: file),
              let readings = try? JSONDecoder().decode([PrayerPsalm].self, from: data) else { return [] }
        return readings.compactMap { reading in
            guard let mood = RibbonMood.all.first(where: { $0.topic == reading.topic }),
                  let url = Bundle.main.url(forResource: reading.episode.file, withExtension: nil),
                  let timeline = PrayerTimeline(psalm: reading) else { return nil }
            return PrayerRecording(episode: reading.episode, url: url, timeline: timeline, mood: mood, psalm: reading)
        }
    }()

    var quickDuration: Double { (timeline.quick.upperBound - timeline.quick.lowerBound).rounded() }

    // Keep the reviewed cut points paired with their original offline masters,
    // even if the downloadable library later publishes a different edit.
    static let catalog: [Topic: PrayerRecording] = {
        let bundle = Bundle.main
        guard let file = bundle.url(forResource: "episodes", withExtension: "json"),
              let data = try? Data(contentsOf: file),
              let episodes = try? EpisodeCatalog.decode(data) else { return [:] }
        var result: [Topic: PrayerRecording] = [:]
        for mood in RibbonMood.all {
            guard let episode = episodes.first(where: { $0.id == mood.topic.rawValue + "-en" }),
                  let url = bundle.url(forResource: episode.file, withExtension: nil),
                  let name = episode.transcript,
                  let text = bundle.url(forResource: name, withExtension: nil),
                  let bytes = try? Data(contentsOf: text),
                  let timeline = PrayerTimeline(data: bytes, duration: episode.durationSeconds) else { continue }
            result[mood.topic] = PrayerRecording(episode: episode, url: url, timeline: timeline, mood: mood)
        }
        return result
    }()

    static func today(mood: RibbonMood?, evening: Bool, date: Date) -> PrayerRecording? {
        let topic = PrayerInsights.shared.history.recommendation(mood: mood?.topic, evening: evening, date: date)
        return catalog[topic]
    }
}

struct PrayerChoice {
    let recording: PrayerRecording
    let quick: Bool
    let journey: PrayerJourney?
    let position: Double

    init(_ recording: PrayerRecording, quick: Bool, journey: PrayerJourney? = nil, resume: Bool = false) {
        self.recording = recording
        self.quick = quick
        let saved = resume && !quick ? PrayerShelf.shared.bookmark(recording) : nil
        self.journey = journey ?? saved?.journey
        position = saved?.seconds ?? 0
    }
}

@Observable final class PrayerSession: Identifiable {
    let id = UUID()
    let recording: PrayerRecording
    let quick: Bool
    let journey: PrayerJourney?
    let resumePosition: Double
    let date: Date
    let evening: Bool
    var scene: PrayerScene
    var dimmed: Bool
    var reflectionKey: String { ReflectionPrompt.key(for: "prayer." + id.uuidString, on: date) }
    var feeling: PrayerFeeling?
    var sound: PrayerSound?
    var sleepSeconds = 0

    init(_ choice: PrayerChoice, date: Date, evening: Bool) {
        recording = choice.recording
        quick = choice.quick
        journey = choice.journey
        resumePosition = choice.position
        self.date = date
        self.evening = evening
        let initial = PrayerScene.preferred(evening: evening)
        scene = initial
        dimmed = initial == .night || initial == .rain
    }

    func phase(at time: Double) -> String {
        if recording.psalm != nil { return "Pray the Psalms · KJV" }
        if quick { return "A short prayer" }
        if time < timeline.scripture { return "Settle in" }
        if time < timeline.reflection { return "Scripture" }
        if time < timeline.quick.lowerBound { return "Reflect" }
        if time < timeline.quick.upperBound { return "Pray" }
        return "Closing"
    }

    var timeline: PrayerTimeline { recording.timeline }
    var range: Range<Double> { quick ? timeline.quick : 0..<recording.episode.durationSeconds }
    var duration: Double { range.upperBound - range.lowerBound }
}
