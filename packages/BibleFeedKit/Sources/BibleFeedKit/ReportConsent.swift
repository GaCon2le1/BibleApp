/// Sending requires a continuous opt-in across the crash and the next launch.
/// Analytics must be off to prevent the SDK adding usage breadcrumbs.
public enum ReportConsent {
    public static func maySend(previousSession: Bool, currentSession: Bool, enabled: Bool, analytics: Bool) -> Bool {
        previousSession && currentSession && enabled && !analytics
    }

    public static func eligibleForNextLaunch(pending: Bool, authorized: Bool, session: Bool) -> Bool {
        session && (!pending || authorized)
    }
}
