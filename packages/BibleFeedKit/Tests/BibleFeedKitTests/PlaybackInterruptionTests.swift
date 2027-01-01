import Testing
import BibleFeedKit

@Test func resumeRequiresBothSystemPermissionAndUnchangedPlaybackIntent() {
    var state = PlaybackInterruption()
    func end(_ resume: Bool) -> Bool { state.end(shouldResume: resume) }
    state.begin(playing: true)
    state.begin(playing: false)
    #expect(end(true))
    #expect(!end(true))
    state.begin(playing: false)
    #expect(!end(true))
    state.begin(playing: true)
    #expect(!end(false))
    #expect(!end(true))
    state.begin(playing: true)
    state.cancel()
    #expect(!end(true))
}
