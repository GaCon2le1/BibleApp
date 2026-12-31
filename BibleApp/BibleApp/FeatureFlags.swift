import Foundation

/// Build-time choices for Ribbon 1.0. Playback and saved data remain independent
/// of the visibility of their library, editor and analytics screens.
nonisolated enum FeatureFlags {
    #if DEBUG
    // The original regression suite exercises the full layout on an isolated store.
    private static let fullLayout = ProcessInfo.processInfo.arguments.contains("-ribbonUITest")
        && ProcessInfo.processInfo.arguments.contains("-ribbonFullLayout")
    #else
    private static let fullLayout = false
    #endif

    static let firstPrayerOnboarding = !fullLayout
    static let compactLayout = !fullLayout
    static let verseFeed = fullLayout
    static let legacyAudioLibrary = fullLayout
    static let dailyJourney = fullLayout
    static let faithJourney = fullLayout
    static let personalPlaylists = fullLayout
    static let listeningRoutine = fullLayout
    static let prayerInsights = fullLayout
    static let standaloneMadeForYou = fullLayout
    static let personalizeTab = fullLayout
    // Only the sample AdMob app and ad unit identifiers are configured.
    #if DEBUG
    static let advertisements = true
    #else
    static let advertisements = false
    #endif
    static let trackingAuthorization = advertisements
}
