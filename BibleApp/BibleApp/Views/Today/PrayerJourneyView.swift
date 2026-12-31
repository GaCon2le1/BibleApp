import BibleFeedKit
import SwiftUI

extension PrayerJourney {
    var title: String {
        switch self {
        case .stillness: "From worry to peace"
        case .courage: "Courage to begin"
        case .renewal: "Love after loss"
        }
    }

    var art: String {
        switch self {
        case .stillness: "RibbonSea"
        case .courage: "RibbonDawn"
        case .renewal: "RibbonNight"
        }
    }

    var invitation: String {
        switch self {
        case .stillness: "Bring one worry to prayer and make room for quiet."
        case .courage: "Meet your doubts and find a small step you can take."
        case .renewal: "Remember someone you miss and the love you still carry."
        }
    }

    func status(_ library: PrayerLibrary, on date: Date) -> String {
        let count = library.completed(self)
        if count == topics.count { return "7 days complete" }
        if library.next(self, on: date) == nil { return "Day \(count) complete" }
        return "Day \(count + 1) of 7"
    }
}

struct PrayerJourneyLink: View {
    let date: Date
    let open: () -> Void
    private let shelf = PrayerShelf.shared

    var body: some View {
        let library = shelf.library
        let active = library.active
        Button(action: open) {
            HStack(spacing: 14) {
                Image(systemName: "sun.horizon.fill").font(.title2)
                    .frame(width: 46, height: 46)
                    .background(Color.ribbonPaper, in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(active?.title ?? "7-day prayer journeys")
                        .font(.ribbonSerif(18, weight: .semibold))
                    Text(active.map { $0.status(library, on: date) + " · Prayer journey" }
                         ?? "Choose a path for the week")
                        .font(.footnote).foregroundStyle(Color.ribbonMuted)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                RibbonIcon("next", size: 18)
            }
            .padding(16)
            .background(Color(hex: 0xF0E4D1), in: .rect(cornerRadius: 18))
        }
        .accessibilityIdentifier("prayer.journeys")
    }
}

struct PrayerJourneyBanner: View {
    let journey: PrayerJourney
    let date: Date
    var detail = false
    private let shelf = PrayerShelf.shared

    var body: some View {
        let library = shelf.library
        let count = library.completed(journey)
        let status = journey.status(library, on: date)
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label(status.uppercased(), systemImage: count == 7 ? "checkmark.circle.fill" : "headphones")
                    .font(.caption.bold()).tracking(1)
                Spacer()
                if !detail { Image(systemName: "arrow.up.right").font(.headline) }
            }
            Text(journey.title).font(.ribbonSerif(24, weight: .semibold)).tracking(-0.7)
            Text(journey.invitation).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 5) {
                ForEach(journey.topics, id: \.self) { topic in
                    Capsule().fill(.white.opacity((journey.day(for: topic) ?? 8) <= count ? 1 : 0.32))
                        .frame(height: 5)
                }
            }
            .padding(.top, 9)
            .accessibilityHidden(true)
        }
        .multilineTextAlignment(.leading)
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 166, alignment: .leading)
        .foregroundStyle(Color.white)
        .background {
            GeometryReader { proxy in
                let size = proxy.size
                let horizon = journey == .stillness ? 0.345 : 0.29
                let imageHeight = max(size.height, size.width * 2.1)
                Image(decorative: journey.art).resizable()
                    .frame(width: size.width, height: imageHeight)
                    .offset(y: min(0, size.height / 2 - horizon * imageHeight))
                    .frame(width: size.width, height: size.height, alignment: .top)
                    .clipped()
                    .overlay(LinearGradient(colors: [Color(hex: 0x102A30).opacity(0.86),
                                                     Color(hex: 0x142E39).opacity(0.30)],
                                            startPoint: .leading, endPoint: .trailing))
                    .accessibilityHidden(true)
            }
            .allowsHitTesting(false)
        }
        .clipShape(.rect(cornerRadius: 21))
        .contentShape(.rect(cornerRadius: 21))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(journey.title), \(status). \(journey.invitation)")
    }
}

struct PrayerJourneyDetail: View {
    let journey: PrayerJourney
    let date: Date
    let play: (PrayerChoice) -> Void
    @State private var replay: Topic?
    @Environment(\.ribbonMotion) private var motion
    private let shelf = PrayerShelf.shared

    var body: some View {
        let library = shelf.library
        let count = library.completed(journey)
        let next = library.next(journey, on: date)
        let selected = replay ?? next ?? journey.topics.prefix(count).last
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PrayerJourneyBanner(journey: journey, date: date, detail: true)
                Text(message(count: count, next: next))
                    .font(.subheadline).foregroundStyle(Color.ribbonMuted)
                    .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
                VStack(spacing: 0) {
                    ForEach(journey.topics, id: \.self) { topic in
                        if let recording = PrayerRecording.catalog[topic], let day = journey.day(for: topic) {
                            let completed = day <= count
                            let expanded = topic == selected
                            VStack(spacing: 6) {
                                Button {
                                    withAnimation(motion.gentle) { replay = topic == next ? nil : topic }
                                } label: {
                                    row(recording, day: day, completed: completed, selected: expanded)
                                }
                                .disabled(!completed && topic != next)
                                .accessibilityIdentifier("prayerDay.\(day)")
                                .accessibilityValue(completed ? "Completed" : topic == next ? "Today" : "Upcoming")
                                if expanded {
                                    PrayerPlayButtons(recording: recording, journey: journey, play: play)
                                        .padding(.bottom, 12)
                                }
                                if day < journey.topics.count { Divider() }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .background(Color.ribbonPaper, in: .rect(cornerRadius: 20))
            }
            .padding(18)
            .frame(maxWidth: 650)
            .frame(maxWidth: .infinity)
        }
        .onChange(of: DailyJourney.key(for: date)) { replay = nil }
        .background(Color.ribbonCream)
        .navigationTitle("7-day prayer journey")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func message(count: Int, next: Topic?) -> String {
        if count == 7 { return "You’ve prayed through all seven days. Choose any day to listen again." }
        if next == nil { return "You’ve finished today’s prayer. Day \(count + 1) opens tomorrow. Come back whenever you’re ready." }
        return "Choose a short prayer or guided reflection. Tap Amen at the end to complete the day. Missed days won’t reset your progress."
    }

    private func row(_ recording: PrayerRecording, day: Int, completed: Bool, selected: Bool) -> some View {
        HStack(spacing: 12) {
            Group {
                if completed { Image(systemName: "checkmark") }
                else { Text("\(day)") }
            }
            .font(.subheadline.bold())
            .frame(width: 34, height: 34)
            .foregroundStyle(selected || completed ? Color.white : Color.ribbonMuted)
            .background(completed ? Color.ribbonSage : selected ? Color.ribbonRed : Color.ribbonCream,
                        in: Circle())
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(recording.mood.prayerTitle).font(.ribbonSerif(16, weight: .semibold))
                Text("Day \(day) · \(recording.episode.subtitle)").font(.footnote).foregroundStyle(Color.ribbonMuted)
            }
            Spacer(minLength: 0)
            if selected {
                Image(systemName: "waveform").foregroundStyle(Color.ribbonRed)
            } else if completed {
                Image(systemName: "arrow.counterclockwise").foregroundStyle(Color.ribbonSage)
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, minHeight: 63)
        .contentShape(.rect)
    }
}
