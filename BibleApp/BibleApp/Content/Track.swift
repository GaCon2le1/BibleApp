import FirebaseAnalytics
import FirebaseCore
import FirebaseCrashlytics
import BibleFeedKit
import Foundation
import Observation

/// Only fixed event names may cross the Analytics boundary. No prayer, reading
/// selection, mood, search text, or journal content is accepted here.
enum Track: String {
    case onboardingComplete = "onboarding_completed"
    case prayerStarted = "prayer_started"
    case prayerCompleted = "prayer_completed"
    case bibleAudioStarted = "bible_audio_started"
    case playbackFailed = "audio_playback_failed"
    case downloadCompleted = "offline_download_completed"
    case sleepTimerStarted = "sleep_timer_started"
    case verseSave = "verse_save"
    case verseRemove = "verse_remove"
    case chapterOpen = "chapter_open"
    case chapterComplete = "chapter_complete"
    case translationChange = "translation_change"
    case reminderEnable = "reminder_enable"
    case reminderDisable = "reminder_disable"
    case widgetAdded = "widget_added"

    func record() {
        guard UsageAnalytics.shared.isEnabled, !BibleAppApp.isRunningUITests else { return }
        Analytics.logEvent(rawValue, parameters: nil)
    }
}

@MainActor
@Observable
final class UsageAnalytics {
    static let shared = UsageAnalytics()
    private let consentKey = "ribbon.usageAnalytics.optIn.v1"
    private let crashKey = "ribbon.diagnostics.optIn.v1"
    private let eligibleKey = "ribbon.diagnostics.eligible.v1"
    private let diagnostics: any CrashReports
    private let defaults: UserDefaults
    private var diagnosticsSession = false
    private(set) var sharesCrashes: Bool
    private(set) var isEnabled: Bool

    private init() {
        if BibleAppApp.isRunningUITests,
           let token = ProcessInfo.processInfo.environment["RIBBON_PRAYER_TEST_SUITE"],
           let suite = UserDefaults(suiteName: "ribbon.privacy.tests." + token) {
            defaults = suite
        } else {
            defaults = .standard
        }
        diagnostics = BibleAppApp.isRunningUITests ? DisabledReports() : FirebaseReports()
        isEnabled = defaults.bool(forKey: consentKey)
        sharesCrashes = defaults.bool(forKey: crashKey)
        // Analytics automatically forwards breadcrumbs to Crashlytics in the
        // linked SDK. Never accept a conflicting persisted configuration.
        if isEnabled && sharesCrashes {
            isEnabled = false
            sharesCrashes = false
            defaults.set(false, forKey: consentKey)
            defaults.set(false, forKey: crashKey)
            defaults.set(false, forKey: eligibleKey)
        }
    }

    func restoreConsent() {
        guard !BibleAppApp.isRunningUITests else { return }
        let previousEligible = defaults.bool(forKey: eligibleKey)
        diagnosticsSession = sharesCrashes
        if !diagnosticsSession { defaults.set(false, forKey: eligibleKey) }
        guard isEnabled || sharesCrashes else { return }
        configureFirebase()
        if isEnabled { start(resetPreviousData: false) }
        else { denyUsage() }
        // Dispatch only reports from sessions that began and ended opted in.
        // Enabling either switch must never release a backlog from before opt-in.
        diagnostics.resolvePending { [weak self] pending in
            guard let self else { return false }
            let allowed = ReportConsent.maySend(previousSession: previousEligible,
                                                currentSession: diagnosticsSession,
                                                enabled: sharesCrashes, analytics: isEnabled)
            // The SDK deletes asynchronously. If a pre-consent report exists,
            // require a clean launch before a crash can be shared. A crash
            // during the cleanup must not authorize that previous backlog.
            let eligible = ReportConsent.eligibleForNextLaunch(
                pending: pending, authorized: allowed, session: diagnosticsSession)
            defaults.set(eligible, forKey: eligibleKey)
            return allowed
        }
    }

    func setCrashSharing(_ enabled: Bool) {
        guard enabled != sharesCrashes else { return }
        if enabled && isEnabled { setEnabled(false) }
        diagnosticsSession = false
        defaults.set(false, forKey: eligibleKey)
        defaults.set(enabled, forKey: crashKey)
        sharesCrashes = enabled
        // Enabling takes effect at next launch. Revoking invalidates both
        // the current session and any pending consent decision immediately.
        if !enabled, !BibleAppApp.isRunningUITests, FirebaseApp.app() != nil {
            diagnostics.discard()
        }
    }

    func setEnabled(_ enabled: Bool) {
        guard enabled != isEnabled else { return }
        if enabled && sharesCrashes { setCrashSharing(false) }
        defaults.set(enabled, forKey: consentKey)
        isEnabled = enabled
        guard !BibleAppApp.isRunningUITests else { return }
        if enabled {
            if FirebaseApp.app() == nil {
                configureFirebase()
                diagnostics.discard()
            }
            start(resetPreviousData: true)
        } else {
            denyUsage()
            Analytics.resetAnalyticsData()
        }
    }

    private func denyUsage() {
        Analytics.setAnalyticsCollectionEnabled(false)
        Analytics.setConsent([.analyticsStorage: .denied, .adStorage: .denied,
                              .adUserData: .denied, .adPersonalization: .denied])
    }

    private func configureFirebase() {
        if FirebaseApp.app() == nil { FirebaseApp.configure() }
    }

    private func start(resetPreviousData: Bool) {
        if resetPreviousData { Analytics.resetAnalyticsData() }
        Analytics.setConsent([.analyticsStorage: .granted, .adStorage: .denied,
                              .adUserData: .denied, .adPersonalization: .denied])
        Analytics.setAnalyticsCollectionEnabled(true)
    }
}

@MainActor
private protocol CrashReports {
    func resolvePending(allowed: @escaping @MainActor @Sendable (Bool) -> Bool)
    func discard()
}

private struct DisabledReports: CrashReports {
    func resolvePending(allowed: @escaping @MainActor @Sendable (Bool) -> Bool) {}
    func discard() {}
}

private struct FirebaseReports: CrashReports {
    func resolvePending(allowed: @escaping @MainActor @Sendable (Bool) -> Bool) {
        Crashlytics.crashlytics().checkForUnsentReports { pending in
            Task { @MainActor in
                let send = allowed(pending)
                guard pending else { return }
                if send { Crashlytics.crashlytics().sendUnsentReports() }
                else { Crashlytics.crashlytics().deleteUnsentReports() }
            }
        }
    }

    func discard() { Crashlytics.crashlytics().deleteUnsentReports() }
}
