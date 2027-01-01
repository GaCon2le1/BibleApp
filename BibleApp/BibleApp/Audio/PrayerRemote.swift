import BibleFeedKit
import Foundation
import MediaPlayer

extension AudioPlayer {
    /// A delayed button tap must never change the next prayer or a KJV chapter.
    func performPrayerAction(_ command: PrayerActivityState.Action, sessionID: String) {
        guard let prayer, sessionID == prayer.id.uuidString, prayerReady,
              !prayerEnded, !prayerFailed else { return }
        switch command {
        case .play:
            if !isPlaying { resume() }
        case .pause:
            if isPlaying { pause() }
        case .back, .forward:
            guard !resting else { return }
            skip(by: command == .back ? -5 : 5)
        case .pray:
            guard !resting, !prayer.quick, elapsed < prayer.timeline.quick.lowerBound else { return }
            seek(to: prayer.timeline.quick.lowerBound)
            if !isPlaying { resume() }
        case .replay:
            guard !resting, prayer.quick || elapsed >= prayer.timeline.quick.lowerBound else { return }
            seek(to: prayer.timeline.quick.lowerBound)
            if !isPlaying { resume() }
        case .nextLine:
            guard !resting, let silence else { return }
            seek(to: silence.resumeAt)
            if !isPlaying { resume() }
        case .extend:
            guard resting, let left = mixer.remainingTime, left > 0, left <= Double(PrayerActivityState.extendThreshold) else { return }
            sleepTimer(seconds: Int(ceil(left)) + PrayerActivityState.extensionSeconds)
        case .endSounds:
            if resting { sleepTimer(seconds: 0) }
        }
    }

    func prayerState(for session: PrayerSession) -> ListeningAttributes.ContentState {
        let timer = activeMix.remainingTime
        let recordingLeft = max(0, session.range.upperBound - elapsed)
        let remaining = timer.map { activeMix.stopAtPrayerEnd ? min($0, recordingLeft) : $0 } ?? recordingLeft
        let shortcut: PrayerActivityState.Action?
        let phase: String
        let line: String?
        if resting {
            shortcut = nil
            phase = "Sleep prayer"
            line = mixer.sound.title
        } else {
            if silence != nil { shortcut = .nextLine }
            else if session.quick || elapsed >= session.timeline.quick.lowerBound { shortcut = .replay }
            else { shortcut = .pray }
            phase = silence != nil ? "Quiet moment" : session.phase(at: elapsed)
            line = showPrayerWords ? (silence?.prompt ?? currentLine) : nil
        }
        let prayer = PrayerActivityState(
            sessionID: session.id.uuidString, phase: phase,
            reference: showPrayerWords && !resting ? session.recording.episode.subtitle : "",
            symbol: resting ? mixer.sound.symbol : (timer != nil ? "moon.stars.fill" : "waveform"),
            shortcut: shortcut, sleeping: timer != nil, remaining: Int(ceil(remaining)),
            deadline: isPlaying ? Date.now.addingTimeInterval(remaining) : nil)
        return .init(previous: nil, current: line, next: nil, isPlaying: isPlaying, prayer: prayer)
    }

    /// Ambient audio loops independently and has no seekable position.
    func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        let active = trackAvailableForRemoteControl
        let seekable = active && !resting && !smartRest && !chapterSeekUnavailable
        center.nextTrackCommand.isEnabled = active && playlist?.next != nil
        center.previousTrackCommand.isEnabled = active && playlist?.previous != nil
        center.playCommand.isEnabled = active
        center.pauseCommand.isEnabled = active
        center.togglePlayPauseCommand.isEnabled = active
        center.skipBackwardCommand.isEnabled = seekable
        center.skipForwardCommand.isEnabled = seekable
        center.changePlaybackPositionCommand.isEnabled = seekable
        center.skipBackwardCommand.preferredIntervals = prayer == nil ? [15] : [5]
        center.skipForwardCommand.preferredIntervals = prayer == nil ? [30] : [5]
    }

    var trackAvailableForRemoteControl: Bool {
        if playlistUnavailable || playlistEnded { return false }
        if daily != nil { return !dailyFailed && !dailyEnded && duration > 0 }
        if prayer != nil { return prayerReady && !prayerFailed && !prayerEnded }
        return (current != nil || chapter != nil) && !chapterFailed && clip?.ready != false
    }
}
