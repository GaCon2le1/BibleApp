import BibleFeedKit
import Testing

@Test func resumeLoopAndReconnectDoNotDuplicateEvents() {
    var gate = PlaybackReporting()
    #expect(gate.complete(sharing: true) == false)
    #expect(gate.start(sharing: true) == true)
    #expect(gate.start(sharing: true) == false)
    #expect(gate.complete(sharing: true) == true)
    #expect(gate.complete(sharing: true) == false)
}

@Test func joiningAnalyticsDuringPrayerDoesNotBackfill() {
    var gate = PlaybackReporting()
    #expect(gate.start(sharing: false) == false)
    #expect(gate.start(sharing: true) == false)
    #expect(gate.complete(sharing: true) == false)
    gate = PlaybackReporting()
    #expect(gate.start(sharing: true) == true)
    #expect(gate.complete(sharing: false) == false)
    #expect(gate.complete(sharing: true) == false)
}

@Test func terminalPlaybackFailureIsReportedOnce() {
    var gate = PlaybackReporting()
    #expect(gate.fail(sharing: true) == true)
    #expect(gate.fail(sharing: true) == false)
    #expect(gate.start(sharing: true) == false)
    #expect(gate.complete(sharing: true) == false)
    gate = PlaybackReporting()
    #expect(gate.fail(sharing: false) == false)
    #expect(gate.fail(sharing: true) == false)
}
