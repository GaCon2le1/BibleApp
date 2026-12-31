import AppTrackingTransparency
import GoogleMobileAds
import UIKit

/// One ATT decision precedes all Google Mobile Ads loading paths.
@MainActor
@Observable
final class AdsCoordinator {
    private let gate = AdPresentationGate()
    private var appOpenAd: AppOpenAdManager
    private var interstitialAd: InterstitialAdManager
    private var isOnboardingComplete = false
    private var requesting = false
    private var started = false
    private var personalized = false

    init() {
        appOpenAd = AppOpenAdManager(gate: gate)
        interstitialAd = InterstitialAdManager(gate: gate)
    }

    func prepareForAdvertising() async {
        #if DEBUG
        if BibleAppApp.isRunningUITests && ProcessInfo.processInfo.environment["RIBBON_PREVIEW_ATT"] != "1" {
            return
        }
        #endif
        guard !requesting else { return }

        var status = ATTrackingManager.trackingAuthorizationStatus
        if FeatureFlags.trackingAuthorization, status == .notDetermined {
            // Let the transition out of onboarding or the notification prompt settle.
            do { try await Task.sleep(for: .milliseconds(650)) } catch { return }
            guard !requesting, !Task.isCancelled, UIApplication.shared.applicationState == .active,
                  !PrayerReminder.shared.busy else { return }
            requesting = true
            status = await ATTrackingManager.requestTrackingAuthorization()
            requesting = false
            // A dismissed or interrupted prompt can leave the decision unresolved.
            // Retry only on a later eligible activation, never in a tight loop.
            guard status != .notDetermined else { return }
        }
        guard FeatureFlags.advertisements, !BibleAppApp.isRunningUITests,
              UIApplication.shared.applicationState == .active else { return }
        let allowed = FeatureFlags.trackingAuthorization && status == .authorized
        if started, personalized == allowed { return }
        let configuration = MobileAds.shared.requestConfiguration
        configuration.publisherPrivacyPersonalizationState = allowed ? .default : .disabled
        configuration.setPublisherFirstPartyIDEnabled(allowed)
        if started {
            // Drop ads cached under the previous privacy setting.
            appOpenAd = AppOpenAdManager(gate: gate)
            interstitialAd = InterstitialAdManager(gate: gate)
        } else {
            requesting = true
            _ = await MobileAds.shared.start()
            requesting = false
            started = true
        }
        personalized = allowed
        appOpenAd.loadAd()
        interstitialAd.loadAd()
    }

    private var canPresent: Bool {
        guard started, isOnboardingComplete, FeatureFlags.advertisements,
              UIApplication.shared.applicationState == .active else { return false }
        let status = ATTrackingManager.trackingAuthorizationStatus
        if FeatureFlags.trackingAuthorization && status == .notDetermined { return false }
        return !personalized || status == .authorized
    }

    func setOnboardingComplete(_ complete: Bool) {
        isOnboardingComplete = complete
    }

    /// Called when the app becomes active, either at cold start or after
    /// returning from the background. Skipped while an episode is playing,
    /// since an ad with sound would cut into it.
    func showAppOpenAdIfEligible() {
        guard canPresent, !AudioPlayer.shared.showsMiniPlayer, AudioPlayer.shared.clip == nil,
              let rootViewController = RootViewController.current() else { return }
        appOpenAd.showIfEligible(from: rootViewController)
    }

    /// Called every time the user switches tabs in the root nav bar.
    /// Skipped while an episode is playing.
    func tabDidChange() {
        guard canPresent, !AudioPlayer.shared.showsMiniPlayer, AudioPlayer.shared.clip == nil,
              let rootViewController = RootViewController.current() else { return }
        interstitialAd.showIfEligible(from: rootViewController)
    }
}
