import SwiftUI
import SwiftData
import BibleFeedKit

struct DailySessionCard: View {
    let mood: RibbonMood?
    let open: (DailySession) -> Void
    @State private var selection: ListeningPeriod?
    @Environment(\.ribbonMotion) private var motion
    private let audio = AudioPlayer.shared

    var body: some View {
        TimelineView(.everyMinute) { clock in
            let now = clock.date
            let actual = ListeningPeriod.current(at: now)
            let period = selection ?? actual
            let topic = period.topic(on: now, mood: mood?.topic)
            if let session = DailySession(period: period, topic: topic, date: now) {
                let active = audio.playlist == nil && audio.daily?.key == session.key
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 1) {
                        Menu {
                            ForEach(ListeningPeriod.allCases) { slot in
                                Button {
                                    selection = slot == actual ? nil : slot
                                } label: {
                                    let name = "\(slot.rawValue.capitalized) · \(slot.minutes) min"
                                    if slot == period { Label(name, systemImage: "checkmark") } else { Text(name) }
                                }
                                .accessibilityIdentifier("session.period." + slot.rawValue)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "headphones")
                                Text(period.label.uppercased()).tracking(1)
                                Image(systemName: "chevron.down")
                            }
                            .font(.caption.bold()).foregroundStyle(Color.prayerGold)
                            .frame(minHeight: 44)
                        }
                        .accessibilityIdentifier("session.period")
                        .onChange(of: actual) { selection = nil }
                        Text(session.title).font(.ribbonSerif(21, weight: .semibold))
                            .accessibilityIdentifier("session.title")
                        Text(session.recording.episode.subtitle + " · " + session.sound.title)
                            .font(.caption).padding(.top, 4)
                    }
                    Spacer(minLength: 0)
                    Button {
                        if let current = audio.daily, active { open(current) } else { open(session) }
                    } label: {
                        VStack(spacing: 5) {
                            Image(systemName: active ? "waveform" : "play.fill")
                                .font(.title3.bold()).foregroundStyle(Color.prayerBlue)
                                .frame(width: 48, height: 48)
                                .background(Color.prayerGold, in: Circle())
                            Text("\(period.minutes) min").font(.caption.bold())
                        }
                    }
                    .padding(.top, 12)
                    .accessibilityLabel(active ? (audio.dailyEnded ? "Finish with Amen" : "Return to session")
                                                : "Start listening · \(period.minutes) min")
                    .accessibilityIdentifier("session.start")
                }
                .padding(.horizontal, 18).padding(.bottom, 15)
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(Color.prayerIvory)
                .background {
                    PrayerSky(scene: period.scene)
                        .overlay(LinearGradient(colors: [.prayerBlue.opacity(0.94), .prayerBlue.opacity(0.62), .prayerBlue.opacity(0.17)],
                                                startPoint: .leading, endPoint: .trailing))
                        .id(period).transition(.opacity)
                }
                .clipShape(.rect(cornerRadius: 22))
                .animation(motion.fade, value: session.key)
            }
        }
    }
}

struct SessionHeart: View {
    let session: DailySession
    @Environment(\.modelContext) private var context
    @Query private var saved: [SavedSession]

    var body: some View {
        let favorite = saved.first { $0.key == session.key }
        Button {
            if let favorite { context.delete(favorite) }
            else { context.insert(SavedSession(session.key)) }
            do { try context.save() }
            catch { AudioPlayer.shared.alertMessage = "Couldn’t update saved sessions." }
        } label: {
            Image(systemName: favorite == nil ? "heart" : "heart.fill")
                .frame(width: 44, height: 44).contentShape(.rect)
        }
        .accessibilityLabel(favorite == nil ? "Save session" : "Unsave session")
        .accessibilityIdentifier("session.favorite")
    }
}

struct DailySessionPlayer: View {
    let session: DailySession
    let amen: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.ribbonMotion) private var motion
    private let audio = AudioPlayer.shared

    private var part: DailyListening.Segment { session.plan.segment(at: audio.elapsed) }
    private var ended: Bool { audio.dailyEnded }
    private var scene: PrayerScene {
        if ended { return .dawn }
        if part.id == .rest { return session.period == .bedtime ? .night : .sea }
        if part.id == .pray && session.period != .bedtime { return .sky }
        return session.period.scene
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 16) {
                    HStack {
                        Button { dismiss() } label: {
                            Image(systemName: "chevron.down").frame(width: 44, height: 44).contentShape(.rect)
                        }.accessibilityLabel("Minimize")
                            .accessibilityIdentifier("session.minimize")
                        Spacer()
                        Text(session.period.label.uppercased()).font(.caption.bold()).tracking(1)
                        Spacer()
                        if !ended { ListeningTimerButton() }
                        SessionHeart(session: session)
                        Button { close() } label: {
                            Image(systemName: "xmark").frame(width: 44, height: 44).contentShape(.rect)
                        }.accessibilityLabel("End session")
                            .accessibilityIdentifier("session.close")
                    }
                    .font(.title3).frame(minHeight: 46)
                    VStack(spacing: 7) {
                        Text(session.title).font(.ribbonSerif(30, weight: .semibold))
                        Text(session.recording.episode.subtitle).font(.subheadline.weight(.medium))
                    }
                    .shadow(color: .black.opacity(0.7), radius: 5)
                    Spacer(minLength: 48)
                    if audio.dailyFailed {
                        Text("This session couldn’t play.").font(.headline)
                        Button("Try again") { audio.playDaily(session) }
                    } else if ended {
                        Image(systemName: "sun.max.fill").font(.largeTitle).foregroundStyle(Color.prayerGold)
                        Text("Carry this moment with you.").font(.ribbonSerif(27))
                        Button("Amen") { amen(); close() }
                            .font(.headline).foregroundStyle(Color.prayerBlue)
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .background(Color.prayerGold, in: Capsule())
                            .accessibilityIdentifier("session.amen")
                        Button("Listen again") { audio.playDaily(session) }.frame(minHeight: 44)
                    } else {
                        focus
                            .id(part.id).transition(.opacity)
                            .animation(motion.fade, value: part.id)
                        Spacer(minLength: 18)
                        controls
                    }
                }
                .padding(.horizontal, 24).padding(.bottom, 28)
                .frame(maxWidth: 580).frame(minHeight: proxy.size.height)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .foregroundStyle(Color.prayerIvory).multilineTextAlignment(.center)
        .buttonStyle(.plain)
        .preferredColorScheme(.dark)
        .background {
            PrayerLandscape(scene: scene, dimmed: true, active: audio.isPlaying)
                .overlay(Color.prayerBlue.opacity(0.14)).ignoresSafeArea()
        }
        .animation(motion.gentle, value: ended)
        .onChange(of: audio.daily?.id) { if audio.daily?.id != session.id { dismiss() } }
    }

    private func close() {
        if audio.daily?.id == session.id { audio.closeMiniPlayer() }
        dismiss()
    }

    private var focus: some View {
        VStack(spacing: 13) {
            Text(part.id.rawValue.capitalized)
                .font(.headline).foregroundStyle(Color.prayerGold)
                .accessibilityIdentifier("session.stage")
            if part.id == .breathe {
                BreathingLight(seconds: audio.elapsed)
            } else if part.id == .rest {
                Text("Stay here in stillness.").font(.ribbonSerif(28))
                Label(session.sound.title, systemImage: session.sound.symbol).font(.subheadline)
            } else {
                let line = session.plan.captions.line(at: audio.elapsed)
                Text(line?.text ?? session.recording.episode.subtitle)
                    .font(.ribbonSerif(25)).lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity).animation(motion.fade, value: line?.text)
                    .accessibilityIdentifier("session.words")
            }
        }
        .frame(minHeight: 165)
    }

    private var controls: some View {
        let position = audio.elapsed
        let next = session.plan.segments.first { $0.range.lowerBound > position }
        return VStack(spacing: 14) {
            HStack(spacing: 5) {
                ForEach(session.plan.segments) { step in
                    Button { audio.seek(to: step.range.lowerBound) } label: {
                        GeometryReader { proxy in
                            let progress = (position - step.range.lowerBound) / (step.range.upperBound - step.range.lowerBound)
                            Capsule().fill(Color.prayerIvory.opacity(0.22))
                                .overlay(alignment: .leading) {
                                    Capsule().fill(Color.prayerGold).frame(width: proxy.size.width * min(1, max(0, progress)))
                                }
                        }.frame(height: 5).frame(height: 44).contentShape(.rect)
                    }
                    .accessibilityLabel("Jump to " + step.id.rawValue)
                    .accessibilityAddTraits(part.id == step.id ? .isSelected : [])
                    .accessibilityIdentifier("session.jump." + step.id.rawValue)
                }
            }
            HStack {
                Text(PlaybackTime.format(position)).accessibilityIdentifier("session.elapsed")
                Spacer()
                Text("Step \(session.plan.segments.prefix { $0.id != part.id }.count + 1) of 5")
                Spacer()
                Text(PlaybackTime.format(session.plan.duration))
            }
            .font(.caption.monospacedDigit()).padding(.top, -18)
            HStack(spacing: 34) {
                Button { audio.skip(by: -15) } label: {
                    Image(systemName: "gobackward.15").frame(width: 48, height: 48)
                }
                .accessibilityLabel("Back 15 seconds")
                Button { audio.togglePlayPause() } label: {
                    ZStack {
                        Circle().fill(Color.prayerGold)
                        if audio.isBuffering { ProgressView().tint(Color.prayerBlue) }
                        else {
                            Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                                .foregroundStyle(Color.prayerBlue).contentTransition(.opacity)
                        }
                    }.frame(width: 74, height: 74)
                }
                .accessibilityLabel(audio.isPlaying ? "Pause" : "Play")
                .accessibilityIdentifier("session.play")
                Button {
                    if let next { audio.seek(to: next.range.lowerBound) }
                    else { audio.finishDaily() }
                } label: {
                    Image(systemName: "forward.end.fill").frame(width: 48, height: 48)
                }
                .accessibilityLabel(next == nil ? "Finish rest" : "Next step")
                .accessibilityIdentifier("session.next")
            }
            .font(.title)
        }.disabled(audio.duration == 0)
    }
}
