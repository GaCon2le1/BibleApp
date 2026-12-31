import AVFoundation
import BibleFeedKit

extension ListeningPeriod {
    var scene: PrayerScene {
        switch self {
        case .morning: .dawn
        case .midday: .forest
        case .evening: .sea
        case .bedtime: .night
        }
    }

    var label: String { rawValue.capitalized + " session" }
}

struct DailySession: Identifiable {
    let id = UUID()
    let period: ListeningPeriod
    let recording: PrayerRecording
    let plan: DailyListening
    let date: Date
    var key: String { period.rawValue + "." + recording.mood.topic.rawValue }
    var title: String { recording.title }
    var sound: PrayerSound {
        switch recording.mood.topic {
        case .anxiety, .grief, .forgiveness: .rain
        case .peace, .strength, .doubt: .ocean
        case .gratitude, .purpose, .guidance: .forest
        case .love, .worth, .hope: .fire
        }
    }

    init?(period: ListeningPeriod, topic: Topic, date: Date) {
        guard let recording = PrayerRecording.catalog[topic],
              let plan = DailyListening(period: period, timeline: recording.timeline) else { return nil }
        self.period = period
        self.date = date
        self.recording = recording
        self.plan = plan
    }

    init?(key: String) {
        let components = key.split(separator: ".")
        guard components.count == 2, let period = ListeningPeriod(rawValue: String(components[0])),
              let topic = Topic(rawValue: String(components[1])) else { return nil }
        self.init(period: period, topic: topic, date: .now)
    }

    // One seekable item keeps transitions, ambience and the Lock Screen on
    // the same media clock, even when no SwiftUI scene is visible.
    func makeItem(externalAmbience: Bool = false) async throws -> AVPlayerItem {
        guard let bedURL = Bundle.main.url(forResource: "ambience-" + sound.rawValue, withExtension: "caf")
        else { throw CocoaError(.fileNoSuchFile) }
        let master = AVURLAsset(url: recording.url)
        let bed = AVURLAsset(url: bedURL)
        let composition = AVMutableComposition()
        func track() -> AVMutableCompositionTrack? {
            composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
        }
        guard let speech = try await master.loadTracks(withMediaType: .audio).first,
              let ambience = try await bed.loadTracks(withMediaType: .audio).first,
              let voiceTrack = track(), let bedTrack = track() else { throw CocoaError(.fileReadCorruptFile) }
        func time(_ seconds: Double) -> CMTime { CMTime(seconds: seconds, preferredTimescale: 48000) }
        let length = try await ambience.load(.timeRange)
        guard length.duration.seconds >= 1 else { throw CocoaError(.fileReadCorruptFile) }
        try Task.checkCancellation()
        for part in plan.segments {
            guard let source = part.source else { continue }
            let range = CMTimeRange(start: time(source.lowerBound), end: time(source.upperBound))
            try voiceTrack.insertTimeRange(range, of: speech, at: time(part.range.lowerBound))
        }
        let end = time(plan.duration)
        var cursor = CMTime.zero
        while cursor < end {
            let span = min(end - cursor, length.duration)
            try bedTrack.insertTimeRange(CMTimeRange(start: length.start, duration: span), of: ambience, at: cursor)
            cursor = cursor + span
        }
        let levels = AVMutableAudioMixInputParameters(track: bedTrack)
        func fade(_ start: Double, _ seconds: Double, _ from: Float, _ to: Float) {
            levels.setVolumeRamp(fromStartVolume: from, toEndVolume: to,
                                 timeRange: CMTimeRange(start: time(start), duration: time(seconds)))
        }
        fade(0, 2, 0, 0.30)
        fade(14, 2, 0.30, 0.15)
        let rest = plan.segment(at: plan.duration).range.lowerBound
        fade(rest, 2, 0.15, 0.28)
        let tail = min(15, plan.duration - rest - 2)
        fade(plan.duration - tail, tail, 0.28, 0)
        // Keep the time-bearing bed track for the quiet sections, but use the
        // playlist's adjustable background instead of playing two soundscapes.
        if externalAmbience {
            let mute = AVMutableAudioMixInputParameters(track: bedTrack)
            mute.setVolume(0, at: .zero)
            let mix = AVMutableAudioMix()
            mix.inputParameters = [mute]
            let item = AVPlayerItem(asset: composition)
            item.audioMix = mix
            return item
        }
        let mix = AVMutableAudioMix()
        mix.inputParameters = [levels]
        let item = AVPlayerItem(asset: composition)
        item.audioMix = mix
        return item
    }
}
