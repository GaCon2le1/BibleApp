/// Switches for features that are built but kept out of v1.0.
enum FeatureFlags {
    /// Reading-session and listening Live Activities. Hidden in v1.0; radio
    /// uses the system Now Playing card instead.
    static let liveActivities = false
}
