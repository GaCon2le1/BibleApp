import SwiftUI
import BibleFeedKit

struct RibbonMoodButton: View {
    @Environment(\.ribbonMotion) private var motion
    let mood: RibbonMood
    let selected: Bool
    let action: () -> Void
    var title: String? = nil

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image("Mood" + mood.name)
                    .resizable().scaledToFit().frame(width: 46, height: 46)
                    .scaleEffect(selected && motion.isFull ? 1.08 : 1)
                    .animation(motion.isFull ? .spring(response: 0.32, dampingFraction: 0.58) : nil,
                               value: selected)
                    .accessibilityHidden(true)
                Text(title ?? mood.name)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(selected ? Color.ribbonRed : Color.ribbonInk)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, minHeight: 87)
            .background(selected ? Color(hex: 0xF4E6DC) : .clear, in: .rect(cornerRadius: 15))
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 15).strokeBorder(Color.ribbonRed, lineWidth: 1.4)
                }
            }
            .contentShape(.rect)
            .animation(motion.fade, value: selected)
        }
        .buttonStyle(RibbonPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("mood." + mood.name)
    }
}

struct MoodPickerSheet: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let selected: RibbonMood?
    let choose: (RibbonMood?) -> Void

    var body: some View {
        DailySheet(title: "How are you feeling?") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 208 : 90), spacing: 8)], spacing: 10) {
                ForEach(RibbonMood.all) { mood in
                    RibbonMoodButton(mood: mood, selected: mood == selected, action: { choose(mood) })
                }
            }
            Button("Just the daily verse") { choose(nil) }
                .font(.body.weight(.medium))
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .presentationDetents([.fraction(0.77), .large])
    }
}

struct PrayerSheet: View {
    @Environment(\.ribbonMotion) private var motion
    @Environment(\.dismiss) private var dismiss
    @State private var confirming = false
    private var confirmed: Bool { hasPrayed || confirming }
    let mood: RibbonMood?
    let period: TodayClock.Period
    private var evening: Bool { period.isEvening }
    let words: String?
    let hasPrayed: Bool
    let done: () -> Void

    private var prayer: String {
        if let words { return words }
        let words = mood?.prayer ?? (evening
            ? "Thank You for carrying me through today. Help me release what I cannot finish and rest in Your peace."
            : "Thank You for this new day. Help me notice where someone needs kindness and give me the courage to offer it.")
        return "Lord, " + (words.hasPrefix("I ") ? words : words.prefix(1).lowercased() + words.dropFirst())
    }

    var body: some View {
        DailySheet(title: period.prayerTitle) {
            Color.clear.aspectRatio(2, contentMode: .fit)
                .overlay {
                    GeometryReader { bounds in
                        Image(evening ? "RibbonNight" : "RibbonDawn")
                            .resizable().scaledToFill()
                            .frame(width: bounds.size.width, height: bounds.size.height)
                            .offset(y: bounds.size.width * (evening ? 0.32 : 0.35))
                            .accessibilityHidden(true)
                    }
                }
                .clipShape(.rect(cornerRadius: 20))
                .allowsHitTesting(false)
            Text((mood?.prayerTitle ?? "A quiet moment").uppercased())
                .font(.caption.bold()).tracking(1.3).foregroundStyle(Color.ribbonRed)
            VStack(alignment: .leading, spacing: 14) {
                Text(prayer).accessibilityIdentifier("daily.words")
                Text(evening ? "Stay with me through the night. Amen." : "Walk with me through this day. Amen.")
            }
            .font(.ribbonSerif(21)).tracking(-0.5).lineSpacing(1)
            Button(action: confirm) {
                HStack(spacing: 8) {
                    if confirmed {
                        RibbonDrawnCheck(size: 21)
                        Text("Prayed today")
                    } else {
                        RibbonIcon("check", size: 18)
                        Text("Amen")
                    }
                }
            }
            .buttonStyle(RibbonActionStyle(color: confirmed ? .ribbonSage : .ribbonRed))
            .disabled(confirmed)
        }
        .presentationDetents([.fraction(0.79), .large])
    }

    private func confirm() {
        guard !confirmed else { return }
        withAnimation(motion.animation(.easeOut(duration: 0.38)), completionCriteria: .removed) {
            confirming = true
            done()
        } completion: {
            dismiss()
        }
    }
}

struct DailyContextSheet: View {
    let verse: ScriptureVerse
    let store: ContentStore
    let read: () -> Void
    @State private var context: String?

    var body: some View {
        DailySheet(title: verse.reference) {
            Text(verse.translation.displayName)
                .font(.subheadline.weight(.medium)).foregroundStyle(Color.ribbonRed)
            Text(verse.text)
                .font(.ribbonSerif(21))
            if let context, !context.isEmpty {
                Text(context).font(.body).lineSpacing(4)
            }
            Button("Read chapter", action: read).buttonStyle(RibbonActionStyle())
        }
        .presentationDetents([.medium, .large])
        .task { context = await store.content(for: [verse.id])[verse.id]?.context }
    }
}

private struct DailySheet<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text(title)
                        .font(.ribbonSerif(25, weight: .semibold)).tracking(-0.8)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 4)
                    Button { dismiss() } label: {
                        RibbonIcon("close").frame(width: 44, height: 44)
                            .background(Color.ribbonPaper, in: Circle())
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Close")
                }
                content()
            }
            .padding(22)
        }
        .foregroundStyle(Color.ribbonInk)
        .presentationBackground(Color.ribbonCream)
        .presentationDragIndicator(.visible)
    }
}
