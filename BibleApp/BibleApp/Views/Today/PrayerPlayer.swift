import SwiftUI
import BibleFeedKit

struct PrayerPlayer: View {
    let session: PrayerSession
    let amen: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.ribbonMotion) private var motion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var panel: PrayerPanel?
    @State private var lastTouch = Date.now
    @State private var focused = false
    @State private var eyesClosed = false
    @State private var scrubbing = false
    private let audio = AudioPlayer.shared

    private var hideAfter: Date? {
        guard motion.isFull, panel == nil, !voiceOver, !eyesClosed, !scrubbing,
              audio.silence == nil, audio.isPlaying, !audio.isBuffering, !audio.resting,
              !audio.prayerEnded, !audio.prayerFailed else { return nil }
        return lastTouch
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    PrayerHeader(session: session).playerControls(hidden: focused)
                    Spacer(minLength: 24)
                    if audio.prayerEnded {
                        ending
                    } else {
                        PrayerCaption(session: session, panel: $panel, close: close, focused: focused)
                            .frame(minHeight: proxy.size.height * 0.25)
                            .offset(y: focused ? proxy.size.height * 0.065 : 0)
                        controls.playerControls(hidden: focused)
                    }
                }
                .padding(.horizontal, 18).padding(.vertical, 8)
                .frame(maxWidth: 560, minHeight: proxy.size.height)
                .frame(maxWidth: .infinity)
                .background {
                    Color.clear.contentShape(.rect).onTapGesture {
                        if hideAfter != nil { withAnimation(motion.fade) { focused = true } }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .simultaneousGesture(TapGesture().onEnded { lastTouch = .now })
            .overlay {
                if focused {
                    Color.clear.contentShape(.rect)
                        .onTapGesture { lastTouch = .now; focused = false }
                        .accessibilityElement().accessibilityLabel("Show controls")
                        .accessibilityIdentifier("prayer.reveal")
                }
            }
        }
        .background {
            PrayerLandscape(scene: session.scene, dimmed: session.dimmed,
                            active: audio.isPlaying && !eyesClosed && panel == nil)
                .ignoresSafeArea()
        }
        .foregroundStyle(Color.prayerIvory)
        .tint(Color.prayerGold)
        .buttonStyle(RibbonPressStyle())
        .preferredColorScheme(.dark)
        .accessibilityHidden(eyesClosed)
        .overlay {
            if eyesClosed { PrayerEyesClosed { eyesClosed = false } }
        }
        .statusBarHidden(eyesClosed || focused)
        .persistentSystemOverlays(eyesClosed ? .hidden : .automatic)
        .task(id: hideAfter) {
            guard hideAfter != nil else {
                withAnimation(motion.fade) { focused = false }
                return
            }
            do { try await Task.sleep(for: .seconds(7)) } catch { return }
            withAnimation(.easeInOut(duration: 0.7)) { focused = true }
        }
        .onChange(of: panel) { _, next in
            // A short recording can otherwise finish while reading the gestures.
            if next == .eyes, audio.isPlaying, audio.prayer?.id == session.id { audio.pause() }
        }
        .sheet(item: $panel) { selected in
            PrayerAudioSheet(session: session, panel: selected) {
                guard audio.prayer?.id == session.id, !audio.prayerEnded, !audio.prayerFailed else { return }
                if !audio.isPlaying { audio.resume() }
                eyesClosed = true
            }
        }
        .onChange(of: audio.prayerEnded || audio.prayerFailed) { _, done in
            if done { eyesClosed = false; panel = nil; focused = false }
        }
        .onChange(of: audio.prayer?.id) { _, id in
            if id != session.id { dismiss() }
        }
    }

    @ViewBuilder private var controls: some View {
        if audio.prayerFailed {
            Button("Try again") { audio.resume() }.buttonStyle(RibbonActionStyle())
        } else {
            if !session.quick && !audio.resting {
                PrayerPrompts(session: session).foregroundStyle(Color.prayerGold)
            }
            PrayerTransport(session: session, scrubbing: $scrubbing)
                .disabled(!audio.prayerReady && !audio.resting)
            if audio.resting {
                Button("Amen") { amen(); close() }.frame(minHeight: 44).font(.headline)
            }
            if FeatureFlags.compactLayout && !audio.resting {
                Button("Eyes closed", systemImage: "eye.closed") { panel = .eyes }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.prayerGold)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("prayer.eyes.direct")
            }
            PrayerAudioControls(panel: $panel).padding(.top, FeatureFlags.compactLayout ? 6 : 24)
        }
    }

    private var ending: some View {
        VStack(spacing: 12) {
            AfterPrayer(session: session, accent: .prayerGold)
            Button {
                amen()
                close()
            } label: {
                Text("Amen").font(.headline).frame(maxWidth: .infinity, minHeight: 54)
                    .foregroundStyle(Color.prayerBlue).background(Color.prayerGold, in: Capsule())
            }
            .accessibilityIdentifier("prayer.amen")
            Button("Listen again", systemImage: "arrow.counterclockwise") { audio.resume() }
                .accessibilityIdentifier("prayer.replay")
                .frame(minHeight: 44)
            Button("End session", action: close).frame(minHeight: 44)
                .accessibilityIdentifier("prayer.end")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 14)
        .background(Color.prayerBlue.opacity(0.65), in: .rect(cornerRadius: 28))
    }

    private func close() {
        if audio.prayer?.id == session.id { audio.stopPrayer() }
        dismiss()
    }
}

private extension View {
    func playerControls(hidden: Bool) -> some View {
        opacity(hidden ? 0 : 1).allowsHitTesting(!hidden).accessibilityHidden(hidden)
    }
}

private struct PrayerHeader: View {
    let session: PrayerSession
    @Environment(\.dismiss) private var dismiss
    private let audio = AudioPlayer.shared

    private var phase: String {
        if audio.resting { return "Sleep prayer" }
        if audio.prayerFailed { return "Playback unavailable" }
        if audio.prayerEnded { return "Prayer complete" }
        if audio.silence != nil { return "A moment of silence" }
        if session.recording.psalm == nil && !session.quick && audio.elapsed >= session.timeline.scripture
            && audio.elapsed < session.timeline.reflection {
            return TodayClock.period(at: session.date, eveningOverride: session.evening).prayerTitle
        }
        return session.phase(at: audio.elapsed)
    }

    var body: some View {
        HStack(spacing: 8) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down").frame(width: 44, height: 44).contentShape(.rect)
            }
            .accessibilityLabel("Minimize prayer")
            .background(.ultraThinMaterial, in: Circle())
            VStack(spacing: 5) {
                Text(phase.uppercased())
                    .font(.caption2.bold()).tracking(1.55).foregroundStyle(Color.prayerGold)
                    .accessibilityIdentifier("prayer.phase")
                Text(audio.resting ? audio.mixer.sound.title : session.recording.title)
                    .font(.ribbonSerif(19, weight: .semibold)).tracking(-0.45)
                    .accessibilityAddTraits(.isHeader)
                if let journey = session.journey, let day = journey.day(for: session.recording.mood.topic) {
                    Text("\(journey.title) · Day \(day) of 7").font(.caption)
                        .accessibilityIdentifier("prayer.day")
                }
            }
            .multilineTextAlignment(.center).frame(maxWidth: .infinity)
            .shadow(color: .black.opacity(0.6), radius: 4, y: 1)
            PrayerHeart(recording: session.recording)
                .background(.ultraThinMaterial, in: Circle())
        }
    }
}

private struct PrayerCaption: View {
    let session: PrayerSession
    @Binding var panel: PrayerPanel?
    let close: () -> Void
    let focused: Bool
    private let audio = AudioPlayer.shared
    @Environment(\.ribbonMotion) private var motion

    private var words: String {
        if audio.resting { return "Rest now. The sound will fade gently." }
        if audio.prayerFailed { return "This recording couldn’t be played." }
        if let gap = audio.silence { return gap.prompt }
        if let line = audio.currentLine { return line }
        return session.quick ? session.timeline.opening : session.timeline.transcript.lines.first?.text ?? ""
    }

    var body: some View {
        VStack(spacing: 10) {
            if let gap = audio.silence {
                BreathingLight(seconds: max(0, audio.elapsed - gap.start))
            } else {
                HStack(spacing: 10) {
                    Rectangle().fill(.linearGradient(colors: [.clear, .prayerGold.opacity(0.6)], startPoint: .leading, endPoint: .trailing))
                        .frame(width: 46, height: 1)
                    Image(systemName: "sparkle")
                    Rectangle().fill(.linearGradient(colors: [.prayerGold.opacity(0.6), .clear], startPoint: .leading, endPoint: .trailing))
                        .frame(width: 46, height: 1)
                }
                .foregroundStyle(Color.prayerGold).accessibilityHidden(true)
            }
            if audio.silence == nil || !audio.isPlaying {
                Text(words)
                    .font(.ribbonSerif(words.count > 96 ? 21 : 26, weight: .medium))
                    .tracking(-0.6).lineSpacing(4).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .shadow(color: .black.opacity(0.55), radius: 5, y: 2)
                    .contentTransition(.opacity).animation(motion.animation(.easeOut(duration: 0.33)), value: words)
                    .accessibilityIdentifier("prayer.words")
            }
            HStack {
                Button { session.dimmed.toggle() } label: {
                    Image(systemName: session.dimmed ? "sun.max" : "moon.stars").frame(width: 44, height: 44).contentShape(.rect)
                }
                .accessibilityLabel(session.dimmed ? "Use daylight" : "Dim for prayer")
                .opacity(0.7).playerControls(hidden: focused)
                Spacer()
                if audio.resting {
                    Text("\(PlaybackTime.format(Double(audio.mixer.secondsLeft))) remaining")
                        .font(.subheadline.monospacedDigit())
                } else if !audio.prayerFailed {
                    Button { panel = .verse } label: {
                        Text(session.recording.episode.subtitle).font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.prayerGold).frame(minHeight: 44).contentShape(.rect)
                    }
                    .accessibilityIdentifier("prayer.verse")
                }
                Spacer()
                Button(action: close) {
                    Image(systemName: "xmark").frame(width: 44, height: 44).contentShape(.rect)
                }
                .accessibilityLabel("End session").accessibilityIdentifier("prayer.end")
                .opacity(0.7).playerControls(hidden: focused)
            }
        }
        .padding(.horizontal, 8)
    }
}

struct BreathingLight: View {
    let seconds: Double
    @Environment(\.ribbonMotion) private var motion

    var body: some View {
        let phase = seconds.truncatingRemainder(dividingBy: 8)
        let radius = motion.isFull ? 0.76 - 0.24 * cos(phase * .pi / 4) : 0.85
        ZStack {
            ForEach(0..<3) { index in
                Circle().stroke(Color.prayerGold.opacity(0.55 - Double(index) * 0.14))
                    .background(.radialGradient(colors: [.prayerGold.opacity(0.12), .clear],
                                                center: .center, startRadius: 1, endRadius: 56), in: Circle())
                    .scaleEffect(radius + 0.16 * Double(index))
            }
            .animation(motion.isFull ? .linear(duration: 0.25) : nil, value: radius)
            Text(phase < 4 ? "Breathe in" : "Breathe out")
                .font(.subheadline.weight(.medium))
        }
        .frame(height: 134)
        .background {
            Circle().fill(.radialGradient(colors: [.prayerBlue.opacity(0.76), .clear],
                                           center: .center, startRadius: 24, endRadius: 100))
                .frame(width: 200, height: 200)
        }
        .padding(.vertical, 14)
    }
}

private struct PrayerPrompts: View {
    let session: PrayerSession
    private let audio = AudioPlayer.shared

    var body: some View {
        if let gap = audio.silence {
            VStack(spacing: 0) {
                Button(audio.isPlaying ? "Stay in silence" : "Continue") {
                    if audio.isPlaying { audio.pause() }
                    else { jump(gap.resumeAt) }
                }
                .frame(minHeight: 44)
                .accessibilityIdentifier("prayer.stay")
                HStack(spacing: 24) {
                    Button("Repeat") { jump(gap.repeatFrom) }.frame(minHeight: 44)
                    if audio.isPlaying { Button("Continue") { jump(gap.resumeAt) }.frame(minHeight: 44) }
                }
                .frame(minHeight: 44)
            }
            .font(.subheadline.weight(.semibold))
        } else if audio.elapsed < session.timeline.quick.lowerBound {
            HStack(spacing: 22) {
                if audio.elapsed < session.timeline.reflection {
                    Button("Reflect") { jump(session.timeline.reflection) }
                        .frame(minHeight: 44)
                }
                Button("Jump to prayer") { jump(session.timeline.quick.lowerBound) }
                    .frame(minHeight: 44)
            }
            .font(.subheadline.weight(.semibold))
        }
    }

    private func jump(_ time: Double) {
        audio.seek(to: time)
        if !audio.isPlaying { audio.resume() }
    }
}
