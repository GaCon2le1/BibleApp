import Testing
import BibleFeedKit

@Test func reportsRequireUnbrokenOptIn() {
    for mask in 0..<16 {
        let send = ReportConsent.maySend(previousSession: mask & 1 != 0,
                                         currentSession: mask & 2 != 0,
                                         enabled: mask & 4 != 0, analytics: mask & 8 != 0)
        #expect(send == (mask == 7))
    }
}

@Test func preConsentBacklogRequiresCleanLaunch() {
    #expect(!ReportConsent.eligibleForNextLaunch(pending: true, authorized: false, session: true))
    #expect(ReportConsent.eligibleForNextLaunch(pending: false, authorized: false, session: true))
    #expect(ReportConsent.eligibleForNextLaunch(pending: true, authorized: true, session: true))
    #expect(!ReportConsent.eligibleForNextLaunch(pending: false, authorized: true, session: false))
}
