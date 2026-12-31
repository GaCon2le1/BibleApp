import BibleFeedKit
import AVFoundation
import Observation

/// Queue just one verse at a time. A new reading position or a dismissal can
/// invalidate the current utterance without advancing the chapter afterwards.
@MainActor @Observable
final class ChapterNarrator: NSObject, AVSpeechSynthesizerDelegate {
    @ObservationIgnored private var synthesizer: AVSpeechSynthesizer?
    @ObservationIgnored private var lines: [ScriptureVerse] = []
    @ObservationIgnored private var position = 0
    private(set) var speakingID: String?

    func start(_ verses: [ScriptureVerse], at id: String) {
        stop()
        guard let index = verses.firstIndex(where: { $0.id == id }) else { return }
        if AudioPlayer.shared.isPlaying { AudioPlayer.shared.pause() }
        let voice = AVSpeechSynthesizer()
        voice.usesApplicationAudioSession = false
        voice.delegate = self
        synthesizer = voice
        lines = verses
        position = index
        readNext()
    }

    func stop() {
        synthesizer?.delegate = nil
        synthesizer?.stopSpeaking(at: .immediate)
        synthesizer = nil
        speakingID = nil
        lines = []
    }

    private func readNext() {
        guard let synthesizer, lines.indices.contains(position) else {
            stop()
            return
        }
        let verse = lines[position]
        let utterance = AVSpeechUtterance(string: verse.text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9
        utterance.postUtteranceDelay = 0.25
        speakingID = verse.id
        synthesizer.speak(utterance)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didFinish utterance: AVSpeechUtterance) {
        let token = ObjectIdentifier(synthesizer)
        Task { @MainActor [weak self] in
            guard let self, let engine = self.synthesizer, ObjectIdentifier(engine) == token else { return }
            position += 1
            readNext()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didCancel utterance: AVSpeechUtterance) {
        let token = ObjectIdentifier(synthesizer)
        Task { @MainActor [weak self] in
            guard let self, let engine = self.synthesizer, ObjectIdentifier(engine) == token else { return }
            stop()
        }
    }
}
