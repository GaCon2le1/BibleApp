import AVFoundation
import os

/// Session activation can block while the audio route changes. Keep it off
/// the main thread and serialize activation and deactivation in request order.
enum PlaybackSession {
    nonisolated private static let queue = DispatchQueue(label: "ribbon.audio.session", qos: .userInitiated)

    @MainActor static func activate() async -> Bool {
        await withCheckedContinuation { continuation in
            queue.async {
                let interval = AudioPlayer.points.beginInterval("Activate audio session")
                defer { AudioPlayer.points.endInterval("Activate audio session", interval) }
                do {
                    let session = AVAudioSession.sharedInstance()
                    if session.category != .playback || session.mode != .spokenAudio {
                        try session.setCategory(.playback, mode: .spokenAudio)
                    }
                    try session.setActive(true)
                    continuation.resume(returning: true)
                } catch {
                    continuation.resume(returning: false)
                }
            }
        }
    }

    nonisolated static func deactivate() {
        queue.async {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}
