import AVFoundation
import MediaPlayer
import UIKit
import os
import BibleFeedKit

/// Shares one player and one audio session between chapters and reflections. Publishes
/// them to the system Now Playing player — which is what the Lock Screen,
/// Control Center and the Dynamic Island show.
@Observable
final class AudioPlayer {
    static let shared = AudioPlayer()

    private enum Track {
        case episode(Episode)
        case prayer(PrayerSession)
        case scripture(ChapterRecording)
        case daily(DailySession)
    }

    private var track: Track?
    @ObservationIgnored private let history = ListeningLog()
    @ObservationIgnored private var dailyTask: Task<Void, Never>?
    private(set) var dailyEnded = false
    private(set) var dailyFailed = false
    var daily: DailySession? {
        if case .daily(let session) = track { return session }
        return nil
    }
    private(set) var playlist: PlaylistRun?
    private(set) var playlistEnded = false
    private(set) var playlistUnavailable = false
    var playlistFailed: Bool { playlistUnavailable || prayerFailed || dailyFailed || chapterFailed }
    var showsMiniPlayer: Bool { playlist != nil || current != nil || prayer != nil || isFullChapter || daily != nil }
    var playlistPosition: Double { max(0, elapsed - (playbackRange?.lowerBound ?? 0)) }
    var playlistDuration: Double {
        if let range = playbackRange { return range.upperBound - range.lowerBound }
        return duration
    }
    var currentPlaylistTrack: PlaylistTrack? { listeningLink?.playlistTrack }

    private(set) var sleepBoundary: SleepBoundary?
    private(set) var smartRest = false
    private(set) var stoppedAtBoundary = false
    @ObservationIgnored private var clipOffset = 0.0
    @ObservationIgnored private(set) lazy var listeningMixer: PrayerMixer = PrayerMixer(
        player: player, preferenceKey: "listening", canExtend: {}) { [weak self] in
            guard let self else { return }
            if smartRest { endRun() }
            else { pause(); listeningMixer.setTimer(seconds: 0) }
        }

    // Daily sessions already contain a mixed ambience track. Playback outside
    // playlists must not inherit the last bedtime sound or either level.
    @ObservationIgnored private lazy var standaloneMixer: PrayerMixer = PrayerMixer(
        player: player, preferenceKey: "standalone", canExtend: {}) { [weak self] in
            self?.pause()
            self?.standaloneMixer.setTimer(seconds: 0)
        }

    func beginNarration(_ reader: ChapterNarrator) {
        pause()
        stopOtherSources()
        narrator = reader
    }

    func beginPreview(_ player: AVAudioPlayer) {
        pause()
        stopOtherSources()
        previewPlayer = player
    }

    private func stopOtherSources() {
        narrator?.stop()
        narrator = nil
        previewPlayer?.stop()
        previewPlayer = nil
    }

    func playPlaylist(_ run: PlaylistRun, offset: Double = 0) {
        loadTrack(run.current, run: run, offset: offset)
    }

    private func loadTrack(_ target: PlaylistTrack, run: PlaylistRun?, offset: Double) {
        switch target.kind {
        case .prayer, .guided:
            if let recording = target.recording {
                let choice = PrayerChoice(recording, quick: target.kind == .prayer,
                                          resume: run == nil && target.kind == .guided)
                let session = PrayerSession(choice, date: .now, evening: TodayClock.evening(at: .now))
                load(.prayer(session), url: recording.url, remote: false, start: offset, run: run)
                return
            }
        case .daily:
            if let session = DailySession(key: target.key) {
                playDaily(session, run: run, offset: offset)
                return
            }
        case .chapter, .verse:
            if let library = scriptureLibrary, let verse = library.verse(target.key, translation: .kjv),
               let recording = ChapterRecording(verse) {
                let source = ChapterDownloads.shared.source(recording)
                let preview = target.kind == .verse ? VerseClip(verse: verse,
                    count: library.chapter(book: verse.book, number: verse.chapter, translation: .kjv).count) : nil
                load(.scripture(recording), url: source, remote: !source.isFileURL, preview: preview, start: offset, automatic: true, run: run)
                return
            }
        case .episode:
            if let episode = target.episode, let source = EpisodeStore.audioSource(for: episode) {
                load(.episode(episode), url: source.url, remote: source.isRemote, start: offset, automatic: true, run: run)
                return
            }
        }
        clearTrack()
        if run == nil { alertMessage = "This recording is unavailable."; return }
        playlist = run
        playlistUnavailable = true
    }

    // A playlist has its own order and never takes entries from the Bible queue.
    private func advancePlaylist(_ run: PlaylistRun) {
        if let next = run.next {
            if sleepBoundary == .track || listeningMixer.remainingTime == 0 {
                elapsed = playbackRange?.upperBound ?? duration
                pause()
                sleepBoundary = nil
                stoppedAtBoundary = true
                listeningMixer.setTimer(seconds: 0)
                listeningMixer.fadeToBoundary(nil)
            } else { playPlaylist(next) }
        } else if listeningMixer.canRest {
            smartRest = true
            player.pause()
            history.update(nil, playing: false)
            SmartListening.shared.save(nil)
            lyrics.end()
            updateBuffering()
            updateNowPlaying()
        } else { endRun() }
    }

    private func setPlaylist(_ run: PlaylistRun?) {
        standaloneMixer.reset()
        smartRest = false
        stoppedAtBoundary = false
        if run == nil {
            SmartListening.shared.bedtime = false
            sleepBoundary = nil
            listeningMixer.reset()
        } else {
            listeningMixer.pause()
            listeningMixer.fadeToBoundary(nil)
        }
        playlist = run
        playlistEnded = false
        playlistUnavailable = false
    }

    private var listeningLink: ListeningLink? {
        if let daily {
            return ListeningLink(kind: .daily, key: daily.key, title: daily.title)
        }
        if let prayer {
            return ListeningLink(kind: prayer.quick ? .prayer : .guided,
                                 key: prayer.recording.episode.id, title: prayer.recording.title)
        }
        if let clip { return ListeningLink(kind: .verse, key: clip.verse.id, title: clip.verse.reference) }
        if let chapter { return ListeningLink(kind: .chapter, key: chapter.firstVerseID, title: chapter.title) }
        if let current { return ListeningLink(kind: .episode, key: current.id, title: current.title) }
        return nil
    }

    func flushListeningTime() {
        saveBookmark()
        history.update(listeningLink, playing: isPlaying && player.timeControlStatus == .playing && !resting, flush: true)
    }

    func playDaily(_ session: DailySession, run: PlaylistRun? = nil, offset: Double = 0) {
        clearTrack(continuing: run)
        track = .daily(session)
        if run != nil, !SmartListening.shared.bedtime, listeningMixer.matchesScene {
            listeningMixer.choose(session.sound, automatic: true)
        }
        isPlaying = true
        updateBuffering()
        dailyTask = Task { [weak self] in
            do {
                let item = try await session.makeItem(externalAmbience: run != nil)
                guard let self, !Task.isCancelled, daily?.id == session.id else { return }
                duration = session.plan.duration
                observeStatus(of: item)
                player.replaceCurrentItem(with: item)
                if offset > 0 {
                    let target = min(offset, duration - 0.1)
                    let finished = await player.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                                                     toleranceBefore: .zero, toleranceAfter: .zero)
                    guard !Task.isCancelled, daily?.id == session.id, item === player.currentItem else { return }
                    guard finished else { fail(); return }
                    elapsed = target
                }
                if isPlaying { resume() } else { updateNowPlaying() }
            } catch {
                guard let self, !Task.isCancelled, daily?.id == session.id else { return }
                fail()
            }
        }
    }

    private func resetDaily() {
        dailyTask?.cancel()
        dailyTask = nil
        dailyFailed = false
        dailyEnded = false
        history.update(nil, playing: false)
    }

    func finishDaily() {
        guard daily != nil, !dailyEnded, !dailyFailed else { return }
        if let playlist, isPlaying { advancePlaylist(playlist); return }
        player.pause()
        isPlaying = false
        interruption.cancel()
        dailyEnded = true
        standaloneMixer.reset()
        sleepBoundary = nil
        SmartListening.shared.save(nil)
        elapsed = duration
        history.update(nil, playing: false)
        updateBuffering()
        updateNowPlaying()
        deactivateSession()
    }

    var current: Episode? {
        if case .episode(let episode) = track { return episode }
        return nil
    }
    var prayer: PrayerSession? {
        if case .prayer(let session) = track { return session }
        return nil
    }
    @ObservationIgnored private(set) lazy var mixer = PrayerMixer(player: player, canExtend: { [weak self] in
        if self?.resting == true { self?.publishLyrics() }
    }) { [weak self] in
        self?.finishPrayerAudio()
    }
    private(set) var showPrayerWords = BibleAppApp.isRunningUITests ||
        (UserDefaults.standard.object(forKey: "prayer.lockWords") as? Bool ?? true)

    func setShowPrayerWords(_ show: Bool) {
        showPrayerWords = show
        if !BibleAppApp.isRunningUITests { UserDefaults.standard.set(show, forKey: "prayer.lockWords") }
        if prayer != nil {
            updateNowPlaying()
            publishLyrics()
        }
    }

    private(set) var resting = false
    private(set) var prayerEnded = false
    private(set) var prayerFailed = false
    private(set) var prayerReady = true
    private(set) var silence: PrayerTimeline.Silence?
    private var playbackRange: Range<Double>? { prayer?.range ?? clip?.range }

    var chapter: ChapterRecording? {
        if case .scripture(let recording) = track { return recording }
        return nil
    }
    var isFullChapter: Bool { chapter != nil && clip == nil }
    @ObservationIgnored private var scriptureLibrary: ScriptureLibrary?
    var chapterQueue = ChapterQueue() {
        didSet {
            if chapterQueue != oldValue {
                ChapterDownloads.preferences?.set(chapterQueue.ids, forKey: "kjv.queue")
            }
        }
    }
    private(set) var localChapterID: String?

    func configureChapters(_ library: ScriptureLibrary) {
        guard scriptureLibrary == nil else { return }
        scriptureLibrary = library
        ChapterDownloads.shared.configure(library)
        let saved = ChapterDownloads.preferences?.stringArray(forKey: "kjv.queue") ?? []
        chapterQueue = ChapterQueue(saved.filter { id in
            guard let first = library.verse(id, translation: .kjv) else { return false }
            return first.id == id && first.number == 1 && first.translation == .kjv
        })
    }

    var upNext: ChapterRecording? {
        for id in chapterQueue.ids where id != chapter?.firstVerseID || !isFullChapter {
            if let verse = scriptureLibrary?.verse(id, translation: .kjv) { return ChapterRecording(verse) }
        }
        return nil
    }

    @ObservationIgnored private var restoreChapterPosition = true
    var chapterImmersive = false
    private(set) var chapterSleep: ChapterSleep = .off
    @ObservationIgnored private(set) lazy var chapterMixer = PrayerMixer(
        player: player, preferenceKey: "kjv", canExtend: {}) { [weak self] in
            self?.expireChapterTimer()
        }
    private(set) var chapterScene: PrayerScene = {
        if !BibleAppApp.isRunningUITests, let key = UserDefaults.standard.string(forKey: "kjv.scene"),
           let scene = PrayerScene(rawValue: key) { return scene }
        return .night
    }()
    private(set) var chapterSpeed: Float = 1
    private(set) var verseLoop: VerseLoop?
    private(set) var quietSeconds = 0
    private(set) var loopCompleted = false
    var chapterCompleted: Bool {
        isFullChapter && !isPlaying && duration > 0 && elapsed >= duration
    }
    private(set) var timingFailed = false
    @ObservationIgnored private var quietTask: Task<Void, Never>?

    struct VerseClip {
        let verse: ScriptureVerse
        let count: Int
        var range: Range<Double>?
        var ready = false
        var ended = false
    }

    private(set) var clip: VerseClip?
    private(set) var chapterFailed = false
    private(set) var finishedChapter: ChapterRecording?
    private(set) var isPlaying = false
    private(set) var elapsed: Double = 0 {
        didSet {
            refreshVerse()
            if let prayer, !prayer.quick {
                let gap = prayer.timeline.silence(at: elapsed)
                if silence != gap {
                    silence = gap
                    if playlist == nil { mixer.setSilence(gap != nil) }
                }
            }
        }
    }
    /// The reader observes verse changes, while only the scrubber tracks every tick.
    private(set) var spokenVerseNumber: Int?
    private(set) var chapterTimeline: VerseTimeline? {
        didSet { refreshVerse() }
    }
    private(set) var duration: Double = 0
    /// The transcript line being spoken, for the player and lyrics card.
    private(set) var currentLine: String?
    private(set) var hasTranscript = false
    /// True while the player is waiting for data to play.
    private(set) var isBuffering = false
    private(set) var slowConnection = false
    private(set) var reconnecting = false
    @ObservationIgnored private var recovery = ChapterRecovery()
    @ObservationIgnored private var reporting = PlaybackReporting()
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    private var retryPosition: Double?
    var chapterSeekUnavailable: Bool {
        chapter != nil && (retryPosition != nil || !prayerReady || duration == 0 || clip?.ready == false)
    }
    @ObservationIgnored private weak var narrator: ChapterNarrator?
    @ObservationIgnored private weak var previewPlayer: AVAudioPlayer?
    #if DEBUG
    @ObservationIgnored private var simulatedOutages = 0
    #endif
    var alertMessage: String?

    @ObservationIgnored private let player = AVPlayer()
    @ObservationIgnored private var progress = PlaybackProgressStore()
    @ObservationIgnored private let lyrics = LyricsActivityController.shared
    @ObservationIgnored private let artwork = UIImage(named: "AudioArtwork").map(AudioPlayer.makeArtwork)
    @ObservationIgnored private let log = Logger(subsystem: "com.trailbyte.bible", category: "audio")
    @ObservationIgnored private var transcript: Transcript?
    @ObservationIgnored private var timelineTask: Task<Void, Never>?
    @ObservationIgnored private var transcriptTask: Task<Void, Never>?
    @ObservationIgnored private var isStreaming = false
    @ObservationIgnored private var statusObservation: NSKeyValueObservation?
    @ObservationIgnored private var durationObservation: NSKeyValueObservation?
    @ObservationIgnored private var bufferingTimeout: Task<Void, Never>?
    @ObservationIgnored private var timeControlObservation: NSKeyValueObservation?
    @ObservationIgnored private var lastSavedElapsed: Double = 0
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var activation: Task<Void, Never>?
    @ObservationIgnored private var startup: OSSignpostIntervalState?
    @ObservationIgnored private var awaitingReady = false
    nonisolated static let points = OSSignposter(subsystem: "com.trailbyte.bible", category: "Playback")
    @ObservationIgnored private var interruption = PlaybackInterruption()

    private init() {
        Self.registerRemoteCommands()
        observeSystemEvents()
        observeProgress(background: UIApplication.shared.applicationState == .background)
        timeControlObservation = player.observe(\.timeControlStatus, options: [.new]) { _, _ in
            Task { @MainActor in AudioPlayer.shared.updateBuffering() }
        }
    }

    // AVPlayer enforces clip and loop end times independently of UI refresh.
    private func observeProgress(background: Bool) {
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        let interval = CMTime(seconds: background ? 0.5 : 0.1, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                // A callback queued before a seek or chapter switch can carry an old time.
                guard let self, self.isPlaying, !self.resting, !self.smartRest else { return }
                self.tick(self.player.currentTime().seconds)
            }
        }
    }

    // MARK: - Controls

    /// Loads `episode` at its resume position and plays it. If it is already
    /// loaded, just resumes.
    func play(_ episode: Episode) {
        if playlist == nil, current?.id == episode.id {
            resume()
            return
        }
        guard let source = EpisodeStore.audioSource(for: episode) else {
            alertMessage = "Couldn't play this episode."
            return
        }
        load(.episode(episode), url: source.url, remote: source.isRemote)
    }

    func playPrayer(_ session: PrayerSession) {
        PrayerShelf.shared.start(session)
        load(.prayer(session), url: session.recording.url, remote: false, start: session.resumePosition)
        if session.sleepSeconds > 0 { sleepTimer(seconds: session.sleepSeconds) }
    }

    func choosePrayerScene(_ scene: PrayerScene) {
        guard let prayer, !prayerEnded, !prayerFailed else { return }
        prayer.scene = scene
        prayer.dimmed = scene == .night || scene == .rain
        scene.remember()
        if mixer.matchesScene { choosePrayerSound(scene.sound, automatic: true) }
    }

    func choosePrayerSound(_ sound: PrayerSound, automatic: Bool = false) {
        guard let prayer, !prayerEnded, !prayerFailed else { return }
        guard !(resting && sound == .voice) else { return }
        mixer.choose(sound, automatic: automatic)
        if !mixer.unavailable { prayer.sound = automatic ? nil : sound }
        if resting {
            updateNowPlaying()
            publishLyrics()
        }
    }

    func setStopAtPrayerEnd(_ enabled: Bool) {
        guard prayer != nil, !resting else { return }
        mixer.setStopAtPrayerEnd(enabled)
        publishLyrics()
    }

    func sleepTimer(seconds: Int) {
        guard let prayer, !prayerFailed, !prayerEnded else { return }
        if seconds > 0 {
            prayer.dimmed = true
            sleepBoundary = nil
            mixer.fadeToBoundary(nil)
        }
        if seconds == 0, resting { finishPrayerAudio(); return }
        defer {
            if resting { updateNowPlaying() }
            publishLyrics()
        }
        #if DEBUG
        if seconds > 0, BibleAppApp.isRunningUITests, ProcessInfo.processInfo.arguments.contains("-ribbonShortSleepTimer") {
            mixer.setTimer(seconds: 8)
            return
        }
        #endif
        mixer.setTimer(seconds: seconds)
    }

    private func finishPrayerAudio() {
        guard prayer != nil else { return }
        saveProgress()
        player.pause()
        mixer.reset()
        resting = false
        isPlaying = false
        prayerEnded = true
        interruption.cancel()
        silence = nil
        currentLine = nil
        lyrics.end()
        updateBuffering()
        updateNowPlaying()
        deactivateSession()
    }

    func stopPrayer() {
        guard prayer != nil else { return }
        clearTrack()
    }

    private func loadRecording(_ recording: ChapterRecording, preview: VerseClip? = nil, automatic: Bool = false) {
        let source = ChapterDownloads.shared.source(recording)
        load(.scripture(recording), url: source, remote: !source.isFileURL, preview: preview, automatic: automatic)
    }

    func playChapter(_ recording: ChapterRecording, fromBeginning: Bool = false) {
        if playlist == nil, !fromBeginning, chapter == recording, !chapterFailed, clip == nil {
            resume()
            return
        }
        loadRecording(recording, automatic: fromBeginning)
    }

    func playVerse(_ verse: ScriptureVerse, count: Int) {
        guard let recording = ChapterRecording(verse) else { return }
        loadRecording(recording, preview: VerseClip(verse: verse, count: count))
    }

    func stopClip() {
        if playlist == nil, clip != nil { stopChapter() }
    }

    /// Transfer the same AVPlayerItem to the reader, preserving its buffered data.
    func continueChapter() {
        guard let clip, clip.ready, !chapterFailed, let bounds = clip.range,
              let item = player.currentItem else { return }
        self.clip = nil
        standaloneMixer.reset()
        sleepBoundary = nil
        if let chapter { chapterQueue.remove(chapter.firstVerseID) }
        chapterMixer.prepareChapter(scene: chapterScene)
        item.audioTimePitchAlgorithm = .timeDomain
        item.forwardPlaybackEndTime = .invalid
        if clip.ended {
            seek(to: clip.verse.number == clip.count ? 0 : bounds.upperBound)
        }
        resume()
    }

    /// Both requests run in parallel. Do not start the MP3 (or restore chapter
    /// progress) until we have a validated interval and a completed exact seek.
    private func prepareClip() {
        guard let clip, clip.range == nil, !chapterFailed, let item = player.currentItem,
              duration > 0, let timeline = chapterTimeline else { return }
        guard let range = timeline.interval(for: clip.verse.number, count: clip.count,
                                            duration: duration) else { fail(); return }
        self.clip?.range = range
        item.forwardPlaybackEndTime = CMTime(seconds: range.upperBound, preferredTimescale: 1000)
        Task { @MainActor [weak self, weak item] in
            guard let self, let item, item === self.player.currentItem else { return }
            let target = min(range.upperBound - 0.01, range.lowerBound + clipOffset)
            let finished = await player.seek(to: CMTime(seconds: target, preferredTimescale: 1000),
                                             toleranceBefore: .zero, toleranceAfter: .zero)
            guard item === player.currentItem, self.clip != nil, !chapterFailed, retryPosition == nil else { return }
            guard finished else { streamFailed(); return }
            clipOffset = 0
            elapsed = target
            self.clip?.ready = true
            if isPlaying { resume() }
        }
    }

    private func load(_ next: Track, url: URL, remote: Bool, preview: VerseClip? = nil,
                      start: Double = 0, automatic: Bool = false, run: PlaylistRun? = nil) {
        resetRecovery()
        reporting = PlaybackReporting()
        stopOtherSources()
        cancelActivation()
        endStartup()
        startup = Self.points.beginInterval("Playback startup", id: Self.points.makeSignpostID())
        awaitingReady = true
        saveProgress()
        let keepChapterSettings = playlist == nil && run == nil
        setPlaylist(run)
        player.pause()
        resetDaily()
        restoreChapterPosition = !automatic
        if case .scripture = next, preview == nil, isFullChapter, keepChapterSettings {
            // Keep the exact countdown and ambience when advancing to another chapter.
            chapterMixer.pause()
            clearLoop()
            loopCompleted = false
            timingFailed = false
        } else {
            resetChapterPlayback()
        }
        if prayer != nil {
            listeningSince = nil
            mixer.reset()
        }
        resting = false
        transcriptTask?.cancel()
        bufferingTimeout?.cancel()
        bufferingTimeout = nil
        slowConnection = false
        interruption.cancel()
        chapterFailed = false
        finishedChapter = nil
        clip = preview
        clipOffset = preview == nil ? 0 : start
        track = next
        localChapterID = url.isFileURL && !chapterFailed && FileManager.default.fileExists(atPath: url.path) ? chapter?.firstVerseID : nil
        if isFullChapter { chapterMixer.prepareChapter(scene: chapterScene) }
        if run != nil, !SmartListening.shared.bedtime, listeningMixer.matchesScene {
            let sound = prayer?.scene.sound ?? (isFullChapter ? chapterScene.sound : .voice)
            listeningMixer.choose(sound, automatic: true)
        }
        prayerEnded = false
        prayerFailed = false
        prayerReady = prayer?.quick != true && (start == 0 || preview != nil)
        silence = nil
        timelineTask?.cancel()
        chapterTimeline = nil
        isStreaming = remote
        let replacement = Self.points.beginInterval("Replace player item")
        let item = AVPlayerItem(url: url)
        if isFullChapter { item.audioTimePitchAlgorithm = .timeDomain }
        observeStatus(of: item)
        player.replaceCurrentItem(with: item)
        Self.points.endInterval("Replace player item", replacement)
        duration = prayer?.recording.episode.durationSeconds ?? current?.durationSeconds ?? 0
        transcript = nil
        hasTranscript = false
        elapsed = 0
        lastSavedElapsed = 0
        currentLine = nil
        lyrics.end()
        if let prayer {
            mixer.prepare(prayer)
            transcript = prayer.timeline.captions
            hasTranscript = true
            elapsed = min(prayer.range.upperBound - 0.01, prayer.range.lowerBound + start)
            lastSavedElapsed = elapsed
            currentLine = caption(at: elapsed)
            if prayer.quick {
                item.forwardPlaybackEndTime = CMTime(seconds: prayer.range.upperBound, preferredTimescale: 1000)
            }
            if !prayerReady { preparePosition(at: elapsed, item: item) }
        } else if let current {
            let saved = ResumePolicy.startPosition(saved: progress.position(for: current.id), duration: duration)
            if start > 0 { preparePosition(at: start, item: item) }
            else if run == nil, !automatic, saved > 0 { seek(to: saved) }
            loadTranscript(for: current)
        } else if let chapter {
            if start > 0, preview == nil {
                // Keep the intended offset even if the stream dies during the initial seek.
                elapsed = start
                preparePosition(at: start, item: item)
            }
            loadTimeline(for: chapter, source: url)
        }
        resume()
    }

    // Wait for an exact seek before starting the voice, mixer or Live Activity.
    private func preparePosition(at position: Double, item: AVPlayerItem) {
        Task { @MainActor [weak self, weak item] in
            guard let self, let item, item === player.currentItem else { return }
            let done = await player.seek(to: CMTime(seconds: position, preferredTimescale: 1000),
                                         toleranceBefore: .zero, toleranceAfter: .zero)
            guard item === player.currentItem, !prayerFailed, !chapterFailed, retryPosition == nil else { return }
            guard done else { streamFailed(); return }
            elapsed = position
            prayerReady = true
            if isPlaying { resume() }
            else { updateNowPlaying() }
        }
    }

    func closeMiniPlayer() {
        if showsMiniPlayer { clearTrack() }
    }

    func stopChapter() {
        guard chapter != nil else { return }
        clearTrack()
    }

    private func clearTrack(continuing run: PlaylistRun? = nil) {
        resetRecovery()
        reporting = PlaybackReporting()
        stopOtherSources()
        saveProgress()
        setPlaylist(run)
        resetDaily()
        lyrics.end()
        transcriptTask?.cancel()
        transcript = nil
        hasTranscript = false
        currentLine = nil
        lastSavedElapsed = 0
        player.pause()
        resetChapterPlayback()
        if prayer != nil {
            listeningSince = nil
            mixer.reset()
        }
        resting = false
        statusObservation = nil
        durationObservation = nil
        player.replaceCurrentItem(with: nil)
        track = nil
        localChapterID = nil
        prayerReady = true
        prayerEnded = false
        prayerFailed = false
        silence = nil
        clip = nil
        timelineTask?.cancel()
        chapterTimeline = nil
        isPlaying = false
        chapterFailed = false
        finishedChapter = nil
        interruption.cancel()
        elapsed = 0
        duration = 0
        updateBuffering()
        updateNowPlaying()
        deactivateSession()
    }

    func resume() {
        guard track != nil else { return }
        stopOtherSources()
        interruption.cancel()
        if retryPosition != nil {
            guard !reconnecting else { return }
            recovery = ChapterRecovery()
            replaceInterruptedChapter()
            return
        }
        if smartRest {
            beginActivation()
            return
        }
        if let playlist {
            if stoppedAtBoundary, let next = playlist.next { playPlaylist(next); return }
            if playlistEnded, let first = playlist.selecting(0) { playPlaylist(first); return }
            if playlistFailed || dailyEnded || prayerEnded || clip?.ended == true {
                let saved = SmartListening.shared.saved
                let offset = saved?.run?.current == playlist.current && saved?.index == playlist.index &&
                    saved?.title == playlist.title ? saved?.seconds ?? 0 : 0
                playPlaylist(playlist, offset: offset)
                return
            }
        }
        guard track != nil else { return }
        if prayer == nil, !prayerReady {
            isPlaying = true
            updateBuffering()
            return
        }
        if let daily {
            if dailyFailed || dailyEnded { playDaily(daily); return }
            if player.currentItem == nil { isPlaying = true; updateBuffering(); return }
        }
        if let prayer {
            if prayerEnded || prayerFailed {
                let start = prayerFailed ? prayer.resumePosition : 0
                load(.prayer(prayer), url: prayer.recording.url, remote: false, start: start)
                return
            }
            if !prayerReady {
                isPlaying = true
                updateBuffering()
                updateNowPlaying()
                return
            }
        }
        if let clip {
            if chapterFailed {
                playVerse(clip.verse, count: clip.count)
                return
            }
            if clip.ended {
                history.update(nil, playing: false)
                // Replay the buffered item and reuse its validated offsets.
                self.clip = VerseClip(verse: clip.verse, count: clip.count)
                isPlaying = true
                updateBuffering()
                prepareClip()
                return
            }
            if !clip.ready {
                isPlaying = true
                updateBuffering()
                updateNowPlaying()
                return
            }
        }
        if chapterFailed, let chapter {
            playChapter(chapter)
            return
        }
        beginActivation()
    }

    private func startActivatedItem() {
        if smartRest {
            updateBuffering()
            updateNowPlaying()
            return
        }
        loopCompleted = false
        if quietSeconds > 0, let verseLoop {
            cancelQuiet()
            seekWithinTrack(to: verseLoop.range.lowerBound)
        }
        finishedChapter = nil
        if clip == nil, prayer == nil, verseLoop == nil, duration > 0, elapsed >= duration - 0.5 {
            // Finished earlier: play again from the start.
            elapsed = 0
            currentLine = transcript?.line(at: 0)?.text
            player.seek(to: .zero)
        }
        if prayer != nil, playlist == nil {
            mixer.resume()
            if resting {
                guard !mixer.unavailable else { finishPrayerAudio(); return }
                isPlaying = true
                updateNowPlaying()
                publishLyrics()
                return
            }
        }
        player.defaultRate = isFullChapter ? chapterSpeed : 1
        player.play()
        isPlaying = true
        updateBuffering()
        updateNowPlaying()
        startOrUpdateLyrics()
    }

    func pause() {
        cancelRetry()
        if activation != nil { deactivateSession() }
        endStartup()
        interruption.cancel()
        if prayer != nil { mixer.pause() }
        if isFullChapter { suspendChapterMix() }
        player.pause()
        isPlaying = false
        updateBuffering()
        saveProgress()
        updateNowPlaying()
        publishLyrics()
    }

    func togglePlayPause() {
        isPlaying ? pause() : resume()
    }

    func skip(by seconds: Double) {
        seek(to: elapsed + seconds)
    }

    func seek(to seconds: Double) {
        guard seconds.isFinite, !chapterSeekUnavailable else { return }
        if verseLoop != nil {
            let wasWaiting = quietSeconds > 0 && isPlaying
            clearLoop()
            seekWithinTrack(to: seconds)
            if wasWaiting {
                if seconds < duration { resume() } else { pause() }
            }
        } else {
            seekWithinTrack(to: seconds)
        }
    }

    private func seekWithinTrack(to seconds: Double) {
        guard retryPosition == nil, track != nil, !smartRest, !dailyEnded, !dailyFailed, !chapterFailed, duration > 0, seconds.isFinite else { return }
        finishedChapter = nil
        loopCompleted = false
        if let clip, !clip.ready || clip.ended { return }
        guard prayerReady, !prayerFailed, !resting else { return }
        let target = min(max(seconds, playbackRange?.lowerBound ?? 0), playbackRange?.upperBound ?? duration)
        if let prayer {
            prayerEnded = false
            if target >= prayer.range.upperBound {
                player.pause()
                itemDidEnd(player.currentItem.map(ObjectIdentifier.init))
                return
            }
        }
        if daily != nil && target >= duration { finishDaily(); return }
        stoppedAtBoundary = false
        elapsed = target
        updateBoundaryFade()
        if let prayer, playlist == nil { mixer.updateEnding(secondsLeft: prayer.range.upperBound - target) }
        currentLine = caption(at: target)
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero)
        saveProgress()
        updateNowPlaying()
        publishLyrics()
    }

    // MARK: - Playback events

    /// Fetch independently from AVPlayer. A late response catches up to the
    /// current playhead. A full chapter can play without timings, a clip cannot.
    private func loadTimeline(for recording: ChapterRecording, source: URL) {
        timelineTask = Task { [weak self] in
            do {
                let timeline = try await recording.fetchTimeline(for: source)
                guard let self, !Task.isCancelled, chapter == recording, !chapterFailed else { return }
                chapterTimeline = timeline
                prepareClip()
            } catch {
                guard !Task.isCancelled else { return }
                if self?.localChapterID == recording.firstVerseID {
                    ChapterDownloads.shared.playbackFailed(recording.firstVerseID)
                    self?.localChapterID = nil
                }
                self?.timingFailed = true
                if self?.clip != nil { self?.streamFailed() }
                self?.log.warning("Chapter timings unavailable: \(error.localizedDescription)")
            }
        }
    }

    private func refreshVerse() {
        let number = finishedChapter == nil ? chapterTimeline?.verse(at: elapsed) : nil
        if spokenVerseNumber != number { spokenVerseNumber = number }
    }

    /// Loads the transcript without holding up the audio, then starts the
    /// karaoke if the same episode is still loaded.
    private func loadTranscript(for episode: Episode) {
        transcriptTask?.cancel()
        transcriptTask = Task { [weak self] in
            let loaded = await EpisodeStore.transcript(for: episode)
            guard let self, !Task.isCancelled, current?.id == episode.id, let loaded else { return }
            transcript = loaded
            hasTranscript = true
            currentLine = loaded.line(at: elapsed)?.text
            if isPlaying {
                startOrUpdateLyrics()
            }
        }
    }

    private func tick(_ seconds: Double) {
        guard retryPosition == nil, isPlaying, !resting, !smartRest, quietSeconds == 0, seconds.isFinite, clip?.ready != false, prayerReady else { return }
        if let verseLoop, seconds >= verseLoop.range.upperBound { return }
        #if DEBUG
        if BibleAppApp.isRunningUITests, seconds >= 3, isFullChapter, isStreaming {
            let flags = ProcessInfo.processInfo.arguments
            let limit = flags.contains("-ribbonRepeatedChapterFailure") ? 3 :
                (flags.contains("-ribbonTransientChapterFailure") ? 1 : 0)
            if simulatedOutages < limit {
                simulatedOutages += 1
                streamFailed()
                return
            }
        }
        #endif
        recovery.advanced(to: seconds)
        elapsed = seconds
        updateBoundaryFade()
        if let prayer, playlist == nil { mixer.updateEnding(secondsLeft: prayer.range.upperBound - seconds) }
        refreshLine()
        if abs(seconds - lastSavedElapsed) >= 5 {
            saveProgress()
        }
    }

    private func caption(at time: Double) -> String? {
        if let prayer, prayer.timeline.quick.contains(time),
           time < prayer.timeline.quick.lowerBound + 0.4 {
            return prayer.timeline.opening
        }
        if silence != nil { return "A moment of silence" }
        return transcript?.line(at: time)?.text
    }

    /// Publish to the Live Activity only when the caption changes.
    private func refreshLine() {
        let line = caption(at: elapsed)
        guard line != currentLine else { return }
        currentLine = line
        publishLyrics()
    }

    /// Starts the card for the loaded episode if needed, else updates it.
    private func startOrUpdateLyrics() {
        guard let current = current ?? prayer?.recording.episode, transcript != nil else { return }
        lyrics.start(episode: current, state: lyricsState())
    }

    private func publishLyrics() {
        guard transcript != nil else { return }
        lyrics.update(lyricsState())
    }

    private func lyricsState() -> ListeningAttributes.ContentState {
        if let prayer { return prayerState(for: prayer) }
        let window = transcript?.window(at: elapsed)
        return ListeningAttributes.ContentState(previous: window?.previous,
                                                current: window?.current,
                                                next: window?.next,
                                                isPlaying: isPlaying)
    }

    private func itemDidEnd(_ item: ObjectIdentifier?) {
        guard let item, item == player.currentItem.map(ObjectIdentifier.init), !chapterFailed, retryPosition == nil else { return }
        guard !smartRest else { return }
        if prayer != nil, isPlaying, !prayerFailed, !prayerEnded, !resting,
           reporting.complete(sharing: UsageAnalytics.shared.isEnabled) {
            BibleApp.Track.prayerCompleted.record()
        }
        if let playlist, isPlaying, !playlistFailed {
            elapsed = playbackRange?.upperBound ?? duration
            advancePlaylist(playlist)
            return
        }
        if daily != nil { finishDaily(); return }
        if current != nil || clip != nil { standaloneMixer.reset(); sleepBoundary = nil }
        if let prayer {
            guard !resting, !prayerEnded, !prayerFailed else { return }
            elapsed = prayer.range.upperBound
            saveProgress()
            silence = nil
            currentLine = nil
            if isPlaying {
                switch mixer.afterPrayer {
                case .repeatVoice:
                    seek(to: prayer.range.lowerBound)
                    player.play()
                    return
                case .ambience:
                    resting = true
                    mixer.setSilence(true)
                    publishLyrics()
                    updateBuffering()
                    updateNowPlaying()
                    return
                case .finish: break
                }
            }
            finishPrayerAudio()
            return
        }
        if isFullChapter, verseLoop != nil { completePass(); return }
        if isFullChapter { chapterMixer.pause() }
        let wasPlaying = isPlaying
        isPlaying = false
        updateBuffering()
        if let range = clip?.range {
            clip?.ended = true
            SmartListening.shared.save(nil)
            elapsed = range.upperBound
            spokenVerseNumber = nil
            updateNowPlaying()
            return
        }
        elapsed = duration
        spokenVerseNumber = nil
        // Seeking to the end while paused must not start another chapter.
        if isFullChapter, let chapter {
            if wasPlaying { BibleApp.Track.chapterComplete.record() }
            if wasPlaying,
               let id = chapterQueue.upcoming(after: chapter.firstVerseID, sleep: chapterSleep, remaining: chapterMixer.remainingTime),
               let verse = scriptureLibrary?.verse(id, translation: .kjv), let queued = ChapterRecording(verse) {
                loadRecording(queued, automatic: true)
                return
            }
            let advance = wasPlaying && chapterSleep.continuesAfterChapter(
                autoplay: UserDefaults.standard.bool(forKey: "ribbon.reader.autoplay"),
                remaining: chapterMixer.remainingTime)
            if advance, let first = scriptureLibrary?.nextKJVChapter(book: chapter.book, chapter: chapter.chapter),
               let next = ChapterRecording(first) {
                loadRecording(next, automatic: true)
                return
            }
            if chapterSleep != .off { setChapterSleep(.off) }
        }
        finishedChapter = wasPlaying ? chapter : nil
        saveProgress()
        updateNowPlaying()
        lyrics.end()
    }

    private func itemChanged(_ item: AVPlayerItem) {
        guard item === player.currentItem, !chapterFailed, !prayerFailed, retryPosition == nil else { return }
        switch item.status {
        case .readyToPlay:
            if awaitingReady {
                Self.points.emitEvent("Item ready")
                awaitingReady = false
            }
            let seconds = item.duration.seconds
            guard seconds.isFinite, seconds > 0 else { return }
            // Encoders and AVFoundation can round the final sample differently.
            if let prayer, seconds + 0.05 < prayer.timeline.quick.upperBound { fail(); return }
            if playlist == nil, isFullChapter, let chapter, chapterQueue.ids.contains(chapter.firstVerseID) {
                chapterQueue.remove(chapter.firstVerseID)
            }
            let firstDuration = duration == 0
            duration = seconds
            if clip != nil { prepareClip() }
            else if firstDuration, restoreChapterPosition, let chapter, let saved = progress.position(for: chapter.id),
               saved >= 2, saved < seconds - 2 {
                seek(to: saved)
            }
            updateBuffering()
            updateNowPlaying()
        case .failed:
            streamFailed()
        default:
            break
        }
    }

    // Measure playing time on a monotonic clock, independent of the playhead.
    @ObservationIgnored private var listeningSince: ContinuousClock.Instant?

    private func measurePrayer(restart: Bool) {
        let now = ContinuousClock.now
        if let start = listeningSince, let prayer {
            let delta = start.duration(to: now).components
            let seconds = Double(delta.seconds) + Double(delta.attoseconds) / 1e18
            PrayerInsights.shared.record(seconds: seconds, topic: prayer.recording.mood.topic)
        }
        listeningSince = restart ? now : nil
    }

    private func updateBuffering() {
        if !isPlaying {
            endStartup()
        } else if startup != nil, activation == nil, player.timeControlStatus == .playing {
            Self.points.emitEvent("Playing")
            endStartup()
        }
        let audible = isPlaying && player.timeControlStatus == .playing && !resting
        if audible, !reconnecting, prayerReady, clip?.ready != false, prayer != nil || chapter != nil,
           reporting.start(sharing: UsageAnalytics.shared.isEnabled) {
            if prayer != nil { BibleApp.Track.prayerStarted.record() }
            else if chapter != nil { BibleApp.Track.bibleAudioStarted.record() }
        }
        history.update(listeningLink, playing: audible)
        if playlist != nil || daily != nil || current != nil || clip != nil {
            if isPlaying && (smartRest || player.timeControlStatus == .playing) {
                activeMix.resume()
            } else { activeMix.pause() }
        } else if isFullChapter {
            if isPlaying && quietSeconds == 0 && player.timeControlStatus == .playing {
                chapterMixer.resume()
            } else {
                chapterMixer.pause()
            }
        }
        let speaking = prayer != nil && prayerReady && isPlaying && !resting && !prayerEnded &&
            !prayerFailed && player.timeControlStatus == .playing
        if speaking != (listeningSince != nil) { measurePrayer(restart: speaking) }
        let wasBuffering = isBuffering
        isBuffering = isPlaying && (reconnecting || activation != nil || !prayerReady || clip?.ready == false || player.timeControlStatus == .waitingToPlayAtSpecifiedRate
            || ((chapter != nil || daily != nil) && duration == 0))
        // Freeze the Lock Screen clock during a stall and resynchronize on playback.
        if chapter != nil, wasBuffering != isBuffering { updateNowPlaying() }
        guard isBuffering, chapter != nil, !reconnecting else {
            bufferingTimeout?.cancel()
            bufferingTimeout = nil
            slowConnection = false
            return
        }
        guard bufferingTimeout == nil else { return }
        bufferingTimeout = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(3))
                guard !Task.isCancelled, self?.isBuffering == true else { return }
                if self?.isStreaming == true { self?.slowConnection = true }
                try await Task.sleep(for: .seconds(17))
            } catch { return }
            guard !Task.isCancelled, let self, self.isBuffering else { return }
            self.streamFailed()
        }
    }

    private func cancelRetry() {
        retryTask?.cancel()
        retryTask = nil
        reconnecting = false
    }

    private func resetRecovery() {
        cancelRetry()
        retryPosition = nil
        recovery = ChapterRecovery()
    }

    private func streamFailed() {
        guard retryPosition == nil, !chapterFailed else { return }
        guard isStreaming, chapter != nil, isPlaying,
              let delay = recovery.nextDelay(position: elapsed) else { fail(); return }
        retryPosition = elapsed
        cancelActivation()
        timelineTask?.cancel()
        player.pause()
        reconnecting = true
        updateBuffering()
        saveProgress()
        updateNowPlaying()
        retryTask = Task { [weak self, weak item = player.currentItem] in
            let available = try? await ChapterConnection.wait(backoff: delay)
            guard let self, !Task.isCancelled, isPlaying, reconnecting, item === player.currentItem else { return }
            guard available == true else { fail(); return }
            replaceInterruptedChapter()
        }
    }

    /// Replace only the failed AVPlayerItem. The queue, remaining sleep time,
    /// ambience and any verse loop still belong to the same listening session.
    private func replaceInterruptedChapter() {
        guard let chapter, let position = retryPosition else { return }
        cancelRetry()
        retryPosition = nil
        let source = ChapterDownloads.shared.source(chapter)
        isStreaming = !source.isFileURL
        localChapterID = isStreaming ? nil : chapter.firstVerseID
        let item = AVPlayerItem(url: source)
        if isFullChapter { item.audioTimePitchAlgorithm = .timeDomain }
        if let verseLoop {
            item.forwardPlaybackEndTime = CMTime(seconds: verseLoop.range.upperBound, preferredTimescale: 1000)
        }
        if let clip {
            if clip.ready, let range = clip.range { clipOffset = max(0, position - range.lowerBound) }
            self.clip = VerseClip(verse: clip.verse, count: clip.count)
        }
        if position > 0 { restoreChapterPosition = false }
        prayerReady = clip != nil || position == 0
        duration = 0
        timingFailed = false
        observeStatus(of: item)
        player.replaceCurrentItem(with: item)
        if chapterTimeline == nil { loadTimeline(for: chapter, source: source) }
        if !prayerReady { preparePosition(at: position, item: item) }
        resume()
    }

    private func fail() {
        if reporting.fail(sharing: UsageAnalytics.shared.isEnabled) {
            BibleApp.Track.playbackFailed.record()
        }
        resetRecovery()
        prayerReady = true
        if activation != nil { deactivateSession() }
        player.pause()
        isPlaying = false
        updateBuffering()
        if daily != nil {
            dailyFailed = true
            interruption.cancel()
            updateNowPlaying()
            return
        }
        if prayer != nil {
            mixer.reset()
            resting = false
            prayerFailed = true
            interruption.cancel()
            lyrics.end()
            updateNowPlaying()
            return
        }
        if chapter != nil {
            if let localChapterID {
                ChapterDownloads.shared.playbackFailed(localChapterID)
                self.localChapterID = nil
            }
            saveProgress()
            resetChapterPlayback()
            chapterFailed = true
            timelineTask?.cancel()
            chapterTimeline = nil
            interruption.cancel()
            updateNowPlaying()
            return
        }
        if playlist != nil { playlistUnavailable = true; updateNowPlaying(); return }
        alertMessage = isStreaming
            ? "Couldn't play this episode. Check your internet connection."
            : "Couldn't play this episode."
        updateNowPlaying()
    }

    private func handleInterruption(_ type: AVAudioSession.InterruptionType?,
                                    options: AVAudioSession.InterruptionOptions) {
        switch type {
        case .began:
            stopOtherSources()
            cancelRetry()
            cancelActivation()
            // The system has already paused the player.
            if prayer != nil { mixer.pause() }
            if isFullChapter { suspendChapterMix() }
            interruption.begin(playing: isPlaying)
            isPlaying = false
            updateBuffering()
            saveProgress()
            updateNowPlaying()
            publishLyrics()
        case .ended:
            if interruption.end(shouldResume: options.contains(.shouldResume)) { resume() }
        default:
            break
        }
    }

    // MARK: - Setup

    private func endStartup() {
        guard let startup else { return }
        Self.points.endInterval("Playback startup", startup)
        self.startup = nil
    }

    private func cancelActivation() {
        activation?.cancel()
        activation = nil
    }

    // All session calls run in submission order. A pause, interruption or
    // new item invalidates the completion even if setActive is already blocked.
    private func beginActivation() {
        guard activation == nil else { return }
        isPlaying = true
        activation = Task { [weak self, weak item = player.currentItem] in
            guard !Task.isCancelled else { return }
            let success = await PlaybackSession.activate()
            guard let self, !Task.isCancelled else { return }
            activation = nil
            guard isPlaying, item === player.currentItem else { return }
            guard success else {
                pause()
                alertMessage = "Audio is unavailable. Try playing again."
                return
            }
            startActivatedItem()
        }
        updateBuffering()
    }

    private func deactivateSession() {
        cancelActivation()
        PlaybackSession.deactivate()
    }

    private func observeStatus(of item: AVPlayerItem) {
        // Late events must not affect a different chapter after a swipe or retry.
        statusObservation = item.observe(\.status, options: [.new]) { item, _ in
            Task { @MainActor in AudioPlayer.shared.itemChanged(item) }
        }
        durationObservation = item.observe(\.duration, options: [.new]) { item, _ in
            Task { @MainActor in AudioPlayer.shared.itemChanged(item) }
        }
    }

    private func observeSystemEvents() {
        let center = NotificationCenter.default
        center.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification,
                           object: nil, queue: .main) { [weak self] note in
            let item = (note.object as AnyObject?).map(ObjectIdentifier.init)
            MainActor.assumeIsolated { self?.itemDidEnd(item) }
        }
        center.addObserver(forName: AVPlayerItem.failedToPlayToEndTimeNotification,
                           object: nil, queue: .main) { [weak self] note in
            let item = (note.object as AnyObject?).map(ObjectIdentifier.init)
            MainActor.assumeIsolated {
                guard let self, item == self.player.currentItem.map(ObjectIdentifier.init) else { return }
                self.streamFailed()
            }
        }
        center.addObserver(forName: AVAudioSession.interruptionNotification,
                           object: AVAudioSession.sharedInstance(), queue: .main) { [weak self] note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)
                .flatMap(AVAudioSession.InterruptionType.init(rawValue:))
            let options = AVAudioSession.InterruptionOptions(
                rawValue: note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
            MainActor.assumeIsolated { self?.handleInterruption(type, options: options) }
        }
        center.addObserver(forName: AVAudioSession.routeChangeNotification,
                           object: AVAudioSession.sharedInstance(), queue: .main) { [weak self] note in
            let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt)
                .flatMap(AVAudioSession.RouteChangeReason.init(rawValue:))
            guard reason == .oldDeviceUnavailable else { return }
            // Headphones unplugged: stop rather than play out loud.
            MainActor.assumeIsolated {
                self?.stopOtherSources()
                self?.pause()
            }
        }
        center.addObserver(forName: UIApplication.didEnterBackgroundNotification,
                           object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.saveProgress()
                self?.observeProgress(background: true)
            }
        }
        center.addObserver(forName: UIApplication.willEnterForegroundNotification,
                           object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.observeProgress(background: false) }
        }
    }

    /// Lock Screen, Dynamic Island, Control Center and headphone buttons.
    /// Handlers may run off the main thread, so they are built here, outside
    /// the main actor, and hop onto it.
    nonisolated private static func registerRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        func on(_ command: MPRemoteCommand, _ action: @escaping @MainActor @Sendable (AudioPlayer) -> Void) {
            command.addTarget { _ in
                Task { @MainActor in
                    let audio = AudioPlayer.shared
                    if audio.trackAvailableForRemoteControl { action(audio) }
                }
                return .success
            }
        }
        on(center.nextTrackCommand) { audio in
            if let next = audio.playlist?.next { audio.playPlaylist(next) }
        }
        on(center.previousTrackCommand) { audio in
            if let previous = audio.playlist?.previous { audio.playPlaylist(previous) }
        }
        on(center.playCommand) { $0.resume() }
        on(center.pauseCommand) { $0.pause() }
        on(center.togglePlayPauseCommand) { $0.togglePlayPause() }
        center.skipBackwardCommand.preferredIntervals = [15]
        on(center.skipBackwardCommand) { $0.skip(by: $0.prayer == nil ? -15 : -5) }
        center.skipForwardCommand.preferredIntervals = [30]
        on(center.skipForwardCommand) { $0.skip(by: $0.prayer == nil ? 30 : 5) }
        center.changePlaybackPositionCommand.addTarget { event in
            guard let position = (event as? MPChangePlaybackPositionCommandEvent)?.positionTime else {
                return .commandFailed
            }
            Task { @MainActor in
                let audio = AudioPlayer.shared
                guard audio.trackAvailableForRemoteControl, !audio.resting else { return }
                audio.seek(to: position + (audio.playbackRange?.lowerBound ?? 0))
            }
            return .success
        }
    }

    /// Built outside the main actor: iOS calls the request handler on a
    /// background queue.
    nonisolated private static func makeArtwork(_ image: UIImage) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    }

    // MARK: - Private

    private func saveProgress() {
        flushListeningTime()
        if daily != nil || clip != nil { lastSavedElapsed = elapsed; return }
        if let prayer {
            if listeningSince != nil { measurePrayer(restart: player.timeControlStatus == .playing) }
            guard prayerReady, !prayerEnded, !prayerFailed, !resting else { return }
            PrayerShelf.shared.save(prayer, elapsed: elapsed)
            lastSavedElapsed = elapsed
            PrayerInsights.shared.updateWidget()
            return
        }
        guard clip == nil, let id = current?.id ?? chapter?.id, duration > 0 else { return }
        progress.save(elapsed, for: id)
        lastSavedElapsed = elapsed
    }

    /// Only called on state changes; iOS advances the elapsed time on its own
    /// from the playback rate.
    private func updateNowPlaying() {
        configureRemoteCommands()
        let prayerTitle = prayer.map { showPrayerWords ? $0.recording.title : "Prayer" }
        let dailyTitle = daily.map { showPrayerWords ? $0.title : "Daily session" }
        guard let title = dailyTitle ?? prayerTitle ?? clip?.verse.reference ?? current?.title ?? chapter?.title,
              trackAvailableForRemoteControl else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: prayer == nil ? "Bible App" : "Ribbon",
            MPMediaItemPropertyAlbumTitle: prayer?.recording.episode.subtitle ?? current?.subtitle ?? Translation.kjv.displayName,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsed,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying && quietSeconds == 0 && (chapter == nil || !isBuffering) ? (isFullChapter ? chapterSpeed : 1) : 0,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
        ]
        if let range = playbackRange {
            info[MPMediaItemPropertyPlaybackDuration] = range.upperBound - range.lowerBound
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = max(0, elapsed - range.lowerBound)
        }
        if let daily { info[MPMediaItemPropertyAlbumTitle] = daily.period.label }
        if prayer != nil, !showPrayerWords {
            info[MPMediaItemPropertyAlbumTitle] = "Prayer"
        }
        if resting {
            info[MPMediaItemPropertyAlbumTitle] = "Sleep prayer"
            info[MPMediaItemPropertyTitle] = mixer.sound.title
            info[MPMediaItemPropertyPlaybackDuration] = Double(mixer.timerLength)
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = Double(mixer.timerLength - mixer.secondsLeft)
        }
        if smartRest {
            info[MPMediaItemPropertyTitle] = listeningMixer.sound.title
            info[MPMediaItemPropertyPlaybackDuration] = Double(listeningMixer.timerLength)
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = Double(listeningMixer.timerLength - listeningMixer.secondsLeft)
        }
        if let playlist {
            info[MPNowPlayingInfoPropertyPlaybackQueueIndex] = playlist.index
            info[MPNowPlayingInfoPropertyPlaybackQueueCount] = playlist.tracks.count
        }
        if let artwork {
            info[MPMediaItemPropertyArtwork] = artwork
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}

extension AudioPlayer {
    func setChapterSleep(_ mode: ChapterSleep) {
        guard isFullChapter, !chapterFailed else { return }
        var seconds = 0
        if case .minutes(let minutes) = mode {
            guard (1...180).contains(minutes) else { return }
            seconds = minutes * 60
            #if DEBUG
            if BibleAppApp.isRunningUITests, ProcessInfo.processInfo.arguments.contains("-ribbonShortSleepTimer") {
                seconds = 8
            }
            #endif
        }
        if mode == .endOfChapter { stopVerseLoop() }
        sleepBoundary = nil
        chapterMixer.fadeToBoundary(nil)
        chapterSleep = mode
        chapterMixer.setTimer(seconds: seconds)
    }

    private func expireChapterTimer() {
        guard isFullChapter, case .minutes = chapterSleep else { return }
        pause()
        clearLoop()
        setChapterSleep(.off)
    }

    func chapterTimingsReady(_ count: Int) -> Bool {
        isFullChapter && !chapterFailed &&
            chapterTimeline?.interval(for: 1, count: count, duration: duration) != nil
    }

    func playChapterVerse(_ number: Int, total: Int) {
        guard isFullChapter, !chapterFailed, !chapterSeekUnavailable,
              let range = chapterTimeline?.interval(for: number, count: total, duration: duration) else { return }
        seek(to: range.lowerBound)
        if !isPlaying { resume() }
    }

    func setChapterSpeed(_ rate: Float) {
        guard isFullChapter, rate.isFinite, (0.75...2).contains(rate) else { return }
        chapterSpeed = rate
        player.defaultRate = rate
        if isPlaying, !chapterSeekUnavailable, activation == nil, quietSeconds == 0 { player.rate = rate }
        updateNowPlaying()
    }

    func setChapterScene(_ scene: PrayerScene) {
        guard isFullChapter else { return }
        chapterScene = scene
        if !BibleAppApp.isRunningUITests { UserDefaults.standard.set(scene.rawValue, forKey: "kjv.scene") }
        if chapterMixer.matchesScene { chapterMixer.choose(scene.sound, automatic: true) }
    }

    func startVerseLoop(_ verses: ClosedRange<Int>, total: Int, count: Int?, gap: Int) {
        guard isFullChapter, !chapterFailed, !chapterSeekUnavailable, let chapterTimeline, let item = player.currentItem,
              let loop = VerseLoop(timeline: chapterTimeline, verseCount: total, duration: duration,
                                   verses: verses, count: count, gap: gap) else { return }
        if chapterSleep == .endOfChapter { setChapterSleep(.off) }
        cancelQuiet()
        verseLoop = loop
        // End on the audio clock, independently of view refresh or playback speed.
        item.forwardPlaybackEndTime = CMTime(seconds: loop.range.upperBound, preferredTimescale: 1000)
        seekWithinTrack(to: loop.range.lowerBound)
        resume()
    }

    func stopVerseLoop() {
        guard verseLoop != nil else { return }
        let waiting = quietSeconds > 0
        clearLoop()
        if waiting && isPlaying { resume() }
    }

    private func completePass() {
        guard var loop = verseLoop, quietSeconds == 0 else { return }
        player.pause()
        chapterMixer.pause()
        guard isPlaying, loop.advance() else {
            clearLoop()
            pause()
            // A completed loop must never trigger chapter autoplay.
            if loop.range.upperBound == duration {
                elapsed = duration
                spokenVerseNumber = nil
                saveProgress()
                updateNowPlaying()
            } else {
                seekWithinTrack(to: max(loop.range.lowerBound, loop.range.upperBound - 0.025))
                loopCompleted = true
            }
            return
        }
        verseLoop = loop
        if loop.gap == 0 {
            seekWithinTrack(to: loop.range.lowerBound)
            resume()
            return
        }
        elapsed = max(loop.range.lowerBound, loop.range.upperBound - 0.025)
        quietSeconds = loop.gap
        updateBuffering()
        updateNowPlaying()
        quietTask = Task { [weak self] in
            for seconds in (1...loop.gap).reversed() {
                self?.quietSeconds = seconds
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
            guard let self, !Task.isCancelled, self.isPlaying, self.verseLoop == loop else { return }
            self.resume()
        }
    }

    private func cancelQuiet() {
        quietTask?.cancel()
        quietTask = nil
        quietSeconds = 0
    }

    private func clearLoop() {
        cancelQuiet()
        if verseLoop != nil { player.currentItem?.forwardPlaybackEndTime = .invalid }
        verseLoop = nil
    }

    private func suspendChapterMix() {
        chapterMixer.pause()
        if quietSeconds > 0, let verseLoop {
            cancelQuiet()
            seekWithinTrack(to: verseLoop.range.lowerBound)
        }
    }

    private func resetChapterPlayback() {
        clearLoop()
        loopCompleted = false
        timingFailed = false
        chapterSleep = .off
        chapterImmersive = false
        if isFullChapter { chapterMixer.reset() }
    }
}

extension AudioPlayer {
    enum SleepBoundary { case track, playlist }

    var activeMix: PrayerMixer {
        if playlist != nil { return listeningMixer }
        if daily != nil || current != nil || clip != nil { return standaloneMixer }
        return prayer != nil ? mixer : chapterMixer
    }

    var timerText: String? {
        if activeMix.secondsLeft > 0 { return PlaybackTime.format(Double(activeMix.secondsLeft)) }
        if chapterSleep == .endOfChapter || sleepBoundary == .track { return "End of track" }
        if sleepBoundary == .playlist { return "End of playlist" }
        return nil
    }

    func configureSleep(minutes: Int = 0, boundary: SleepBoundary? = nil, fade: Bool) {
        guard (0...180).contains(minutes) else { return }
        SmartListening.shared.fade = fade
        sleepBoundary = boundary
        activeMix.fadeToBoundary(nil)
        if playlist == nil, isFullChapter {
            setChapterSleep(minutes > 0 ? .minutes(minutes) : boundary == nil ? .off : .endOfChapter)
        } else if playlist == nil, prayer != nil {
            if !resting { setStopAtPrayerEnd(boundary != nil) }
            sleepTimer(seconds: minutes * 60)
        } else {
            var seconds = minutes * 60
            #if DEBUG
            if seconds > 0, BibleAppApp.isRunningUITests, ProcessInfo.processInfo.arguments.contains("-ribbonShortSleepTimer") {
                seconds = 8
            }
            #endif
            activeMix.setTimer(seconds: seconds)
            if smartRest && seconds == 0 { endRun() }
        }
        activeMix.refreshLevels()
    }

    private func updateBoundaryFade() {
        let ending = sleepBoundary == .track || chapterSleep == .endOfChapter ||
            (sleepBoundary == .playlist && playlist?.next == nil)
        if ending && playlistDuration > 0 {
            activeMix.fadeToBoundary((playlistDuration - playlistPosition) / Double(isFullChapter ? chapterSpeed : 1))
        }
    }

    func startPlaylist(_ run: PlaylistRun, bedtime: Bool = false, offset: Double = 0) {
        clearTrack()
        SmartListening.shared.bedtime = bedtime
        if bedtime { enableNightMix() }
        playPlaylist(run, offset: offset)
    }

    func enableNightMix() {
        SmartListening.shared.bedtime = true
        if listeningMixer.matchesScene { listeningMixer.choose(.rain, automatic: true) }
        saveBookmark()
    }

    private func endRun() {
        guard let run = playlist else { return }
        let night = SmartListening.shared.bedtime
        clearTrack()
        SmartListening.shared.bedtime = night
        SmartListening.shared.save(nil)
        playlist = run
        playlistEnded = true
    }

    private func saveBookmark() {
        guard let link = listeningLink, let item = link.playlistTrack, !playlistFailed, !smartRest, !resting,
              !playlistEnded, !dailyFailed, !prayerFailed, !chapterFailed, prayerReady, clip?.ready != false,
              playlistDuration > 0, let run = playlist ?? PlaylistRun(title: link.title, tracks: [item]) else { return }
        if playlistPosition < 1, run.index == 0, playlistPosition < playlistDuration - 0.25 {
            // Restart discards the old position without erasing a different unfinished session.
            if let old = SmartListening.shared.saved, old.run?.current == item, old.title == run.title {
                SmartListening.shared.save(nil)
            }
            return
        }
        SmartListening.shared.save(ListeningBookmark(run: run, seconds: playlistPosition, duration: playlistDuration,
                                                    standalone: playlist == nil, bedtime: SmartListening.shared.bedtime))
    }

    func restore(_ mark: ListeningBookmark, restart: Bool) {
        guard let run = mark.run else { SmartListening.shared.save(nil); return }
        let offset = restart ? 0 : mark.seconds
        if mark.standalone {
            loadTrack(run.current, run: nil, offset: offset)
        } else {
            startPlaylist(run, bedtime: mark.bedtime, offset: offset)
        }
    }
}
