import SwiftUI
import BibleFeedKit

struct DailyPrayerCard: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let recording: PrayerRecording?
    let period: TodayClock.Period
    private var evening: Bool { period.isEvening }
    let prayed: Bool
    let prepare: () -> Void
    let read: () -> Void
    let openDaily: (DailySession) -> Void
    let play: (PrayerChoice) -> Void
    @Environment(\.ribbonMotion) private var motion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            typeSize.ribbonRow(spacing: 6) {
                HStack(spacing: 6) {
                    RibbonIcon(evening ? "night" : "sun", size: 18)
                        .id(evening)
                        .transition(motion.isFull ? .scale.combined(with: .opacity) : .opacity)
                        .animation(motion.spring, value: evening)
                    Text(period.prayerTitle.uppercased())
                        .font(.caption.bold()).tracking(1.15)
                        .contentTransition(.opacity)
                        .animation(motion.fade, value: period)
                }
                if !typeSize.ribbonStacked { Spacer(minLength: 0) }
                HStack(spacing: 6) {
                    if prayed {
                        Label("Prayed today", systemImage: "checkmark.circle.fill")
                            .labelStyle(.iconOnly).foregroundStyle(Color.ribbonSage)
                    }
                    if let recording {
                        Button(action: prepare) {
                            Image(systemName: "slider.horizontal.3")
                                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                                .frame(width: 45, height: 45)
                                .contentShape(.rect)
                        }
                        .accessibilityLabel("Personalize prayer")
                        .accessibilityIdentifier("prayer.prepare")
                        PrayerHeart(recording: recording, source: "today")
                    }
                }
                .padding(.vertical, typeSize.ribbonStacked ? 0 : -10)
            }
            .foregroundStyle(Color.ribbonRed)
            if let recording {
                VStack(alignment: .leading, spacing: 5) {
                    Text(recording.mood.prayerTitle)
                        .font(.custom("Literata-Regular", size: 25, relativeTo: .title2).weight(.semibold)).tracking(-0.9)
                        .accessibilityAddTraits(.isHeader)
                    Text(recording.episode.subtitle)
                        .font(.subheadline).foregroundStyle(Color.ribbonMuted)
                        .accessibilityIdentifier("prayer.reference")
                    Text(recording.timeline.opening)
                        .font(.ribbonSerif(17))
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(Color.ribbonInk)
                        .padding(.vertical, 9)
                }
                .padding(.top, 9)
                .contentTransition(.opacity)
                .animation(motion.fade, value: recording.episode.id)
                Button { play(PrayerChoice(recording, quick: true)) } label: {
                    Label("Pray now · \(PlaybackTime.format(recording.quickDuration))",
                          systemImage: "play.fill")
                        .contentTransition(motion.isFull ? .numericText(value: recording.quickDuration) : .opacity)
                        .animation(motion.gentle, value: recording.quickDuration)
                }
                .buttonStyle(RibbonActionStyle())
                .overlay {
                    if motion.isFull {
                        PrayerGlint()
                            .id(recording.episode.id)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityIdentifier("prayer.quick")
                .padding(.vertical, 5)
                ViewThatFits(in: .horizontal) {
                    if !typeSize.ribbonStacked {
                        HStack(spacing: 4) {
                            guided(recording)
                            Spacer(minLength: 8)
                            if FeatureFlags.compactLayout {
                                timedSessions(recording)
                                Spacer(minLength: 8)
                            }
                            readPrayer
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    VStack(spacing: typeSize.isAccessibilitySize ? 8 : 0) {
                        guided(recording)
                        if FeatureFlags.compactLayout { timedSessions(recording) }
                        readPrayer
                    }
                        .frame(maxWidth: .infinity)
                }
            } else {
                readPrayer
            }
        }
        .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 9)
        .background(Color.ribbonPaper, in: .rect(cornerRadius: 23))
        .shadow(color: .black.opacity(0.075), radius: 10, y: 5)
    }

    private func timedSessions(_ recording: PrayerRecording) -> some View {
        Menu {
            ForEach(ListeningPeriod.allCases) { period in
                Button("\(period.rawValue.capitalized) · \(period.minutes) min") {
                    guard let session = DailySession(period: period, topic: recording.mood.topic, date: .now) else { return }
                    let audio = AudioPlayer.shared
                    if audio.playlist == nil, let active = audio.daily, active.key == session.key {
                        openDaily(active)
                    } else {
                        openDaily(session)
                    }
                }
                .accessibilityIdentifier("session.period." + period.rawValue)
            }
        } label: {
            Label("Timed", systemImage: "timer")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Color.ribbonSage)
                .frame(minHeight: 44)
        }
        .accessibilityLabel("Choose session length")
        .accessibilityIdentifier("session.period")
    }

    private func guided(_ recording: PrayerRecording) -> some View {
        let saved = PrayerShelf.shared.bookmark(recording)
        return Button { play(PrayerChoice(recording, quick: false, resume: true)) } label: {
            Text(saved.map { "Resume · " + PlaybackTime.format($0.seconds) }
                 ?? (FeatureFlags.compactLayout ? "Guided · " : "Guided reflection · ") + PlaybackTime.format(recording.episode.durationSeconds))
                .font(.subheadline.weight(.semibold)).foregroundStyle(Color.ribbonRed)
                .frame(minHeight: 44).contentShape(.rect)
        }
        .accessibilityIdentifier("prayer.guided")
    }

    private var readPrayer: some View {
        Button(action: read) {
            Label("Read", systemImage: "book")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Color.ribbonSage)
                .frame(minHeight: 44).contentShape(.rect)
        }
        .accessibilityLabel("Read daily prayer")
        .accessibilityIdentifier("daily.prayer")
    }
}

/// Echo the glint on the launch ribbon once when a new prayer is offered.
private struct PrayerGlint: View {
    @State private var passed = false

    var body: some View {
        GeometryReader { proxy in
            LinearGradient(colors: [.clear, .white.opacity(0.19), .clear],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: 88, height: proxy.size.height * 2)
                .rotationEffect(.degrees(22))
                .position(x: passed ? proxy.size.width + 80 : -80, y: proxy.size.height / 2)
        }
        .clipShape(.capsule)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.08).delay(0.18)) { passed = true }
        }
    }
}
