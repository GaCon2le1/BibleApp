import AVFoundation
import BibleFeedKit
import Observation

enum PrayerSound: String, CaseIterable, Identifiable {
    case voice, rain, ocean, forest, fire
    var id: Self { self }
    var title: String {
        switch self {
        case .voice: "Voice only"
        case .rain: "Gentle rain"
        case .ocean: "Ocean waves"
        case .forest: "Forest"
        case .fire: "Fireplace"
        }
    }
    var symbol: String {
        switch self {
        case .voice: "waveform"
        case .rain: "cloud.rain"
        case .ocean: "water.waves"
        case .forest: "tree"
        case .fire: "flame"
        }
    }
}

/// One secondary track shares the existing spoken-audio session. Only user
/// preferences survive a session. The timer belongs to the active prayer.
@Observable final class PrayerMixer {
    private(set) var sound: PrayerSound
    private(set) var matchesScene: Bool
    private(set) var voiceLevel: Double
    private(set) var backgroundLevel: Double
    private(set) var secondsLeft = 0
    private(set) var stopAtPrayerEnd = false
    private(set) var timerLength = 0
    private(set) var unavailable = false
    @ObservationIgnored private var savedSound: PrayerSound?
    private let preferenceKey: String
    private let defaults: UserDefaults?
    private var boundaryGain = 1.0
    private let voice: AVPlayer
    private let expire: () -> Void
    private let canExtend: () -> Void
    @ObservationIgnored private var loop: AVAudioPlayer?
    @ObservationIgnored private var timer: SleepCountdown?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var running = false
    @ObservationIgnored private var endingGain = 1.0
    @ObservationIgnored private var inSilence = false
    @ObservationIgnored private var fading: AVAudioPlayer?
    @ObservationIgnored private var fadeTask: Task<Void, Never>?

    init(player: AVPlayer, preferenceKey: String = "prayer", canExtend: @escaping () -> Void, expire: @escaping () -> Void) {
        self.preferenceKey = preferenceKey
        self.canExtend = canExtend
        voice = player
        self.expire = expire
        let settings: UserDefaults? = BibleAppApp.isRunningUITests ? nil : .standard
        defaults = settings
        let saved = settings?.string(forKey: "\(preferenceKey).sound").flatMap(PrayerSound.init(rawValue:))
        savedSound = saved
        matchesScene = saved == nil
        sound = saved ?? .voice
        voiceLevel = settings?.object(forKey: "\(preferenceKey).voice") as? Double ?? 1
        backgroundLevel = settings?.object(forKey: "\(preferenceKey).ambience") as? Double ?? (preferenceKey == "kjv" ? 0.18 : 0.24)
    }

    var remainingTime: TimeInterval? { timer?.seconds(at: .now) }

    var canRest: Bool {
        (remainingTime ?? 0) > 0 && sound != .voice && backgroundLevel > 0 && !unavailable && loop != nil
    }

    var afterPrayer: SleepCountdown.Next {
        // A failed loop must not unexpectedly repeat the narrator.
        if sound != .voice, loop?.isPlaying != true { return .finish }
        return timer?.afterPrayer(at: .now, hasAmbience: sound != .voice && backgroundLevel > 0) ?? .finish
    }

    func prepare(_ session: PrayerSession) {
        // Resolve the scene before AVPlayer starts, so a previous loop can't leak into this prayer.
        // Prepared sleep sessions and quick loops keep their continuous playback.
        stopAtPrayerEnd = !session.quick && session.sleepSeconds == 0
        let override = session.sound ?? savedSound
        matchesScene = override == nil
        sound = override ?? session.scene.sound
    }

    func prepareChapter(scene: PrayerScene) {
        matchesScene = savedSound == nil
        sound = savedSound ?? scene.sound
    }

    func choose(_ selection: PrayerSound, automatic: Bool = false) {
        if selection != .voice, selection != sound || unavailable {
            guard load(selection) else { return }
        }
        if selection == .voice { retireLoop() }
        unavailable = false
        sound = selection
        matchesScene = automatic
        savedSound = automatic ? nil : selection
        if automatic { defaults?.removeObject(forKey: "\(preferenceKey).sound") }
        else { defaults?.set(selection.rawValue, forKey: "\(preferenceKey).sound") }
    }

    func setVoice(_ value: Double) {
        voiceLevel = min(1, max(0.05, value))
        defaults?.set(voiceLevel, forKey: "\(preferenceKey).voice")
        applyLevels()
    }

    func setBackground(_ value: Double) {
        backgroundLevel = min(1, max(0, value))
        defaults?.set(backgroundLevel, forKey: "\(preferenceKey).ambience")
        applyLevels()
    }

    private func load(_ selection: PrayerSound) -> Bool {
        guard let url = Bundle.main.url(forResource: "ambience-" + selection.rawValue, withExtension: "caf"),
              let track = try? AVAudioPlayer(contentsOf: url) else { unavailable = true; return false }
        track.numberOfLoops = -1
        track.volume = 0
        guard track.prepareToPlay(), !running || track.play() else { unavailable = true; return false }
        retireLoop()
        loop = track
        applyLevels(ramp: 0.8)
        return true
    }

    private func retireLoop() {
        endFade()
        guard let track = loop else { return }
        loop = nil
        guard track.isPlaying else { track.stop(); return }
        fading = track
        track.setVolume(0, fadeDuration: 0.45)
        fadeTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(470)) } catch { return }
            self?.endFade()
        }
    }

    private func endFade() {
        fadeTask?.cancel()
        fadeTask = nil
        fading?.stop()
        fading = nil
    }

    func setSilence(_ quiet: Bool) {
        guard quiet != inSilence else { return }
        inSilence = quiet
        applyLevels(ramp: quiet ? 1.2 : 0.45)
    }

    func updateEnding(secondsLeft: Double) {
        guard timer == nil || stopAtPrayerEnd, loop != nil else { return }
        let gain = min(1, max(0, secondsLeft / 1.2))
        guard gain != endingGain else { return }
        endingGain = gain
        applyLevels(ramp: 0.1)
    }

    func resume() {
        guard !running else { return }
        running = true
        if let loop {
            if !loop.play() { unavailable = true }
        } else if sound != .voice {
            _ = load(sound)
        }
        timer?.resume(at: .now)
        applyLevels(ramp: 0.6)
        startTicker()
    }

    func pause() {
        running = false
        timer?.pause(at: .now)
        ticker?.cancel()
        ticker = nil
        loop?.pause()
        endFade()
    }

    func reset() {
        pause()
        loop?.stop()
        loop = nil
        timer = nil
        inSilence = false
        endingGain = 1
        secondsLeft = 0
        timerLength = 0
        boundaryGain = 1
        unavailable = false
        voice.volume = 1
    }

    func setStopAtPrayerEnd(_ enabled: Bool) {
        stopAtPrayerEnd = enabled
        timer?.stopAtPrayerEnd = enabled
        endingGain = 1
        if timer != nil { applyLevels() }
    }

    func setTimer(seconds: Int) {
        if seconds > 0 { Track.sleepTimerStarted.record() }
        ticker?.cancel()
        endingGain = 1
        timer = seconds > 0 ? SleepCountdown(seconds: seconds, stopAtPrayerEnd: stopAtPrayerEnd) : nil
        secondsLeft = timer?.length ?? 0
        timerLength = secondsLeft
        if running { timer?.resume(at: .now) }
        applyLevels()
        startTicker()
    }

    func fadeToBoundary(_ remaining: Double?) {
        let value = remaining.map { min(1, max(0, $0 / 30)) } ?? 1
        guard boundaryGain != value else { return }
        boundaryGain = value
        applyLevels()
    }

    func refreshLevels() { applyLevels() }

    private func applyLevels(ramp: Double = 0.04) {
        let gain = SmartListening.shared.fade ? (timer?.gain(at: .now, fadeSeconds: 30) ?? boundaryGain) : 1
        voice.volume = Float(voiceLevel * gain)
        let ambience = backgroundLevel * (inSilence ? 1 : 0.72)
        loop?.setVolume(Float(ambience * gain * endingGain), fadeDuration: ramp)
    }

    private func startTicker() {
        guard running, timer != nil else { return }
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                guard let delay = self?.tick() else { return }
                do { try await Task.sleep(for: delay) } catch { return }
            }
        }
    }

    private func tick() -> Duration? {
        guard let timer, running else { return nil }
        let left = timer.seconds(at: .now)
        let seconds = Int(ceil(left))
        let crossedThreshold = secondsLeft > PrayerActivityState.extendThreshold &&
            seconds <= PrayerActivityState.extendThreshold
        if seconds != secondsLeft { secondsLeft = seconds }
        if crossedThreshold && seconds > 0 { canExtend() }
        if left <= 30 && SmartListening.shared.fade { applyLevels() }
        if seconds == 0 {
            expire()
            return nil
        }
        // Only the fade needs high-frequency updates. Wake on the actual
        // deadline even if less than one second remains.
        let interval = left <= 30 && SmartListening.shared.fade ? 0.08 : 1.0
        return .seconds(min(interval, left))
    }
}
