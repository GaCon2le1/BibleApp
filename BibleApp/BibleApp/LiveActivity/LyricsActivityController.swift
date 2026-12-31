import ActivityKit
import Foundation
import Observation
import os
import BibleFeedKit

/// Owns the lyrics Live Activity for the playing episode. Updates are
/// coalesced: while one is being sent, only the newest pending state is kept.
@Observable final class LyricsActivityController {
    static let shared = LyricsActivityController()

    private var activity: Activity<ListeningAttributes>?
    private(set) var lastState: ListeningAttributes.ContentState?
    private var pending: ListeningAttributes.ContentState?
    private var sending: Task<Void, Never>?
    private var ending: Task<Void, Never>?
    private let log = Logger(subsystem: "com.trailbyte.bible", category: "lyrics")

    private init() {}

    /// Shows `episode`'s card, replacing any other. Must run while the app is
    /// in the foreground, which is when the listener starts an episode.
    func start(episode: Episode, state: ListeningAttributes.ContentState) {
        if let activity, activity.attributes.episodeID == episode.id,
           activity.activityState == .active || activity.activityState == .stale {
            update(state)
            return
        }
        end()
        lastState = state
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        do {
            activity = try Activity.request(
                attributes: ListeningAttributes(episodeID: episode.id, episodeTitle: state.prayer == nil ? episode.title : "Prayer"),
                content: ActivityContent(state: state, staleDate: state.prayer?.deadline),
                pushType: nil)
        } catch {
            log.error("Couldn't start the lyrics activity: \(error.localizedDescription)")
        }
    }

    func update(_ state: ListeningAttributes.ContentState) {
        guard state != lastState else { return }
        lastState = state
        guard activity != nil else { return }
        pending = state
        guard sending == nil else { return }
        sending = Task {
            while let next = pending, let activity {
                pending = nil
                await activity.update(ActivityContent(state: next, staleDate: next.prayer?.deadline))
            }
            sending = nil
        }
    }

    func flush() async {
        await sending?.value
        await ending?.value
    }

    func end() {
        lastState = nil
        pending = nil
        guard let previous = activity else { return }
        activity = nil
        ending = Task {
            await previous.end(nil, dismissalPolicy: .immediate)
        }
    }

    /// Ends cards left over from a previous launch, which can no longer
    /// follow any audio.
    func endStray() async {
        for stray in Activity<ListeningAttributes>.activities where stray.id != activity?.id {
            await stray.end(nil, dismissalPolicy: .immediate)
        }
    }
}
