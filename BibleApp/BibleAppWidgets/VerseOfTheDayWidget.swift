import AppIntents
import SwiftUI
import WidgetKit

struct VerseEntry: TimelineEntry {
    let date: Date
    let snapshot: VerseWidgetSnapshot
}

struct VerseProvider: TimelineProvider {
    func placeholder(in context: Context) -> VerseEntry {
        VerseEntry(date: .now, snapshot: .fallback)
    }

    func getSnapshot(in context: Context, completion: @escaping (VerseEntry) -> Void) {
        let now = Date.now
        let snapshot = VerseWidgetStore.schedule().last { $0.day <= now } ?? .fallback
        completion(VerseEntry(date: now, snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VerseEntry>) -> Void) {
        let now = Date.now
        let schedule = VerseWidgetStore.schedule()
        let current = schedule.last { $0.day <= now } ?? .fallback
        let future = schedule.filter { $0.day > now }.map { VerseEntry(date: $0.day, snapshot: $0) }
        let entries = [VerseEntry(date: now, snapshot: current)] + future
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

private enum VerseWidgetTheme: String {
    case dawn, sea, night, paper, olive, dusk

    var background: LinearGradient {
        let colors: [UInt]
        switch self {
        case .dawn: colors = [0xFFFDF9, 0xF9EBD8]
        case .sea: colors = [0xFCFFFB, 0xD5EEE8]
        case .night: colors = [0x242C41, 0x242C41]
        case .paper: colors = [0xFFFBF0, 0xEADBC2]
        case .olive: colors = [0xF8F9EF, 0xDFE5CE]
        case .dusk: colors = [0x493850, 0x32293F]
        }
        return LinearGradient(colors: colors.map(Self.color), startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var ink: Color { Self.color(self == .night || self == .dusk ? 0xFFF8EB : 0x2B261E) }
    var accent: Color { Self.color(self == .night || self == .dusk ? 0xEFC587 : 0x802E2A) }

    private static func color(_ value: UInt) -> Color {
        Color(red: Double(value >> 16) / 255, green: Double((value >> 8) & 255) / 255,
              blue: Double(value & 255) / 255)
    }
}

struct VerseWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetContentMargins) private var margins
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    @AppStorage("ribbon.widgetTheme", store: UserDefaults(suiteName: VerseWidgetStore.groupID))
    private var theme: VerseWidgetTheme = .night
    let entry: VerseEntry

    // In tinted or clear modes iOS may remove the background. Let the system
    // supply the text contrast in those modes and on the Lock Screen.
    private var fullColor: Bool { renderingMode == .fullColor && showsBackground }
    private var accent: Color { fullColor ? theme.accent : .primary }

    var body: some View {
        content
            .id(entry.snapshot.id)
            .transition(.blurReplace)
            .widgetURL(entry.snapshot.url)
            .containerBackground(for: .widget) {
                if family == .systemSmall || family == .systemMedium {
                    theme.background
                } else {
                    Rectangle().fill(.fill.tertiary)
                }
            }
    }

    @ViewBuilder private var content: some View {
        let s = entry.snapshot
        switch family {
        case .accessoryInline:
            Text("\(s.reference) · \(s.text)")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(s.reference).font(.caption.weight(.semibold))
                Text(s.text).font(.caption2).lineLimit(3)
            }
        default:
            homeCard(s, small: family == .systemSmall)
        }
    }

    private func homeCard(_ verse: VerseWidgetSnapshot, small: Bool) -> some View {
        VStack(alignment: .leading, spacing: small ? 6 : 8) {
            Text("VERSE OF THE DAY")
                .font(.system(size: small ? 9 : 11, weight: .bold))
                .tracking(small ? 0.4 : 1.1)
                .foregroundStyle(accent)
                .widgetAccentable()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.trailing, 26)
            Text(verse.text)
                .font(.system(small ? .footnote : .body, design: .serif))
                .lineLimit(5)
                .minimumScaleFactor(0.78)
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            Text(verse.reference)
                .font(.system(small ? .caption2 : .caption, design: .serif, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .layoutPriority(1)
        }
        .foregroundStyle(fullColor ? theme.ink : Color.primary)
        .overlay(alignment: .topTrailing) {
            bookmark(verse, small: small)
                .padding(.top, -margins.top)
                .padding(.trailing, -8)
        }
    }

    /// Reflect pending widget taps immediately, before the main app next runs.
    private func bookmark(_ verse: VerseWidgetSnapshot, small: Bool) -> some View {
        let isSaved = VerseWidgetStore.savedOverrides()[verse.id] ?? verse.isSaved
        return Button(intent: ToggleVerseSavedIntent(verseID: verse.id, saved: !isSaved)) {
            Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                .resizable()
                .frame(width: small ? 12 : 15, height: small ? 23 : 29)
                .foregroundStyle(accent)
                .widgetAccentable()
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 40, height: 40, alignment: .top)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isSaved ? "Remove from saved" : "Save verse")
        .invalidatableContent()
    }
}

struct VerseOfTheDayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "VerseOfTheDay", provider: VerseProvider()) { entry in
            VerseWidgetView(entry: entry)
        }
        .configurationDisplayName("Verse of the Day")
        .description("A new Bible verse every day.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}
