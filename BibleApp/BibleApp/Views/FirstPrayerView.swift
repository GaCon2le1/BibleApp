import SwiftUI
import BibleFeedKit

private struct RibbonWordmark: View {
    @Environment(\.ribbonMotion) private var motion
    @State private var appeared = false

    var body: some View {
        HStack(spacing: 10) {
            AnimatedBookmark()
                .frame(width: 24, height: 40)
            Text("Ribbon")
                .font(.custom("Literata-Regular", size: 32, relativeTo: .largeTitle).weight(.semibold)).tracking(-1.4)
                .lineLimit(1).minimumScaleFactor(0.8)
                .foregroundStyle(Color.ribbonInk)
                .opacity(appeared ? 1 : 0)
                .animation(motion.animation(.easeOut(duration: 0.35).delay(0.12)), value: appeared)
        }
        .onAppear { appeared = true }
    }
}

struct FirstPrayerView: View {
    let state: UserState
    let store: ContentStore
    let completed: (PrayerSession) -> Void

    private enum Step {
        case welcome
        case listening(PrayerSession)
        case reminder(PrayerRecording)
    }

    @Environment(\.ribbonMotion) private var motion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var step = Step.welcome
    @State private var saveFailed = false
    @State private var selection: RibbonMood?
    @State private var reminderTime = Calendar.current.date(bySettingHour: 7, minute: 30, second: 0, of: .now) ?? .now
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    private let audio = AudioPlayer.shared

    private var choices: [PrayerRecording] {
        [Topic.anxiety, .gratitude, .strength, .peace].compactMap { PrayerRecording.catalog[$0] }
    }

    private var recording: PrayerRecording? {
        PrayerRecording.catalog[selection?.topic ?? .gratitude] ?? choices.first
    }

    private var listening: PrayerSession? {
        if case .listening(let session) = step { return session }
        return nil
    }

    private var night: Bool {
        if case .reminder = step { return TodayClock.evening(at: reminderTime) }
        return false
    }

    private var stepAnimation: Animation? {
        motion.isFull && !voiceOver ? .easeInOut(duration: 0.40) : nil
    }

    var body: some View {
        GeometryReader { proxy in
            let fraction = listening == nil ? 0.34 : 0.25
            let height = min(300, max(96, proxy.size.height * fraction))
            ScrollView {
                VStack(spacing: 0) {
                    header
                        .frame(minHeight: height, alignment: .top)
                    switch step {
                    case .welcome:
                        welcome
                    case .listening(let session):
                        IntroPrayerPlayer(session: session, availableHeight: proxy.size.height,
                                          finish: { finish(session) })
                    case .reminder(let recording):
                        FirstPrayerReminder(recording: recording, date: $reminderTime, done: enterApp)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 10)
                .padding(.bottom, 16)
                .frame(maxWidth: 530, minHeight: proxy.size.height)
                .frame(maxWidth: .infinity)
                .background(alignment: .top) {
                    IntroHorizon(mood: selection, listening: listening != nil, night: night)
                        .frame(height: height + proxy.safeAreaInsets.top + 14)
                        .offset(y: -proxy.safeAreaInsets.top)
                }
            }
            .scrollClipDisabled()
            .scrollBounceBehavior(.basedOnSize)
        }
        .foregroundStyle(Color.ribbonInk)
        .background(Color.ribbonCream.ignoresSafeArea())
        .buttonStyle(RibbonPressStyle())
        .environment(\.ribbonMotion, voiceOver ? .reduced : motion)
        .onChange(of: audio.prayerEnded) { _, ended in
            if ended, let session = listening { finish(session) }
        }
        .onDisappear { stop() }
        .alert("Couldn’t save your preferences", isPresented: $saveFailed) {
            Button("Try again", action: enterApp)
            Button("Cancel", role: .cancel) {}
        } message: { Text("Check your available storage and try again.") }
    }

    private var header: some View {
        typeSize.ribbonRow(alignment: .top) {
            if listening != nil {
                Button {
                    stop()
                    withAnimation(stepAnimation) { step = .welcome }
                } label: {
                    Image(systemName: "chevron.backward").frame(width: 44, height: 44)
                        .background(Color.ribbonPaper.opacity(0.8), in: Circle())
                }
                .accessibilityLabel("Back")
                .accessibilityIdentifier("intro.back")
            } else {
                RibbonWordmark()
            }
            if !typeSize.ribbonStacked { Spacer(minLength: 8) }
            if case .welcome = step {
                Button("Skip") { enterApp() }
                    .accessibilityLabel("Skip for now")
                    .accessibilityIdentifier("intro.skip")
                    .modifier(IntroPill())
            } else {
                Button("Done") { enterApp() }
                    .modifier(IntroPill())
                    .disabled(PrayerReminder.shared.busy)
                    .accessibilityIdentifier("intro.done")
            }
        }
    }

    @ViewBuilder private var welcome: some View {
        VStack(spacing: 12) {
            Text("Take a moment\nwith God.")
                .font(.custom("Literata-Regular", size: 30, relativeTo: .title).weight(.semibold)).tracking(-1.1)
                .accessibilityAddTraits(.isHeader)
            Text("Listen to a short prayer.\nOr choose how you feel today.")
                .font(.subheadline).foregroundStyle(Color.ribbonMuted)
        }
        .multilineTextAlignment(.center)
        .ribbonEntrance(2)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 222 : (typeSize.ribbonStacked ? 100 : 70)), spacing: 4)]) {
            ForEach(Array(choices.enumerated()), id: \.element.mood.id) { index, track in
                AnimatedMoodChoice(mood: track.mood, order: index, selected: selection == track.mood) {
                    withAnimation(motion.fade) { selection = selection == track.mood ? nil : track.mood }
                }
            }
        }
        .padding(.top, 18)
        Spacer(minLength: 28)
        if let recording {
            VStack(spacing: 13) {
                Text(recording.title)
                    .font(.ribbonSerif(21, weight: .medium))
                    .contentTransition(.opacity)
                    .accessibilityIdentifier("intro.title")
                Button { start(recording) } label: {
                    Label("Pray now · \(PlaybackTime.format(recording.quickDuration))", systemImage: "play.fill")
                        .contentTransition(motion.isFull && !voiceOver ? .numericText(value: recording.quickDuration) : .opacity)
                }
                .buttonStyle(RibbonActionStyle())
                .accessibilityIdentifier("intro.play")
                Text("Inspired by \(recording.episode.subtitle)")
                    .font(.footnote).foregroundStyle(Color.ribbonMuted)
                    .contentTransition(.opacity)
            }
            .multilineTextAlignment(.center)
            .padding(.bottom, 10)
            .ribbonEntrance(8)
        } else {
            Button("Continue to Today", action: enterApp).buttonStyle(RibbonActionStyle())
        }
    }

    private func start(_ track: PrayerRecording) {
        let date = Date.now
        let session = PrayerSession(PrayerChoice(track, quick: true), date: date,
                                    evening: TodayClock.evening(at: date))
        session.sound = .voice
        audio.playPrayer(session)
        withAnimation(stepAnimation) { step = .listening(session) }
    }

    private func stop() {
        guard let session = listening, audio.prayer?.id == session.id else { return }
        audio.stopPrayer()
    }

    private func finish(_ session: PrayerSession) {
        guard listening?.id == session.id, audio.prayer?.id == session.id, !audio.prayerFailed else { return }
        stop()
        completed(session)
        withAnimation(stepAnimation) { step = .reminder(session.recording) }
    }

    private func enterApp() {
        stop()
        if let selection { state.setMood(selection, on: .now, in: store) }
        do { try state.saveOnboarding() }
        catch { saveFailed = true }
    }
}

private struct IntroPill: ViewModifier {
    func body(content: Content) -> some View {
        content.font(.subheadline.weight(.semibold))
            .padding(.horizontal, 15).frame(minHeight: 44)
            .background(Color.ribbonPaper.opacity(0.78), in: Capsule())
    }
}

