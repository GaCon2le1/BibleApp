import AppIntents
import SwiftUI
import WidgetKit

struct VerseEntry: TimelineEntry {
    let date: Date
    let resolved: ResolvedWidgetVerse
    let featured: [WidgetMood]
    let translation: String
    let theme: WidgetTheme
}

struct VerseProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> VerseEntry {
        entry(at: .now, payload: .sample, selection: nil, theme: .dawn)
    }

    func snapshot(for configuration: VerseWidgetConfiguration, in context: Context) async -> VerseEntry {
        let payload = context.isPreview ? .sample : (VerseWidgetStore.loadPayload() ?? .sample)
        return entry(at: .now, payload: payload, selection: VerseWidgetStore.loadSelection(),
                     theme: configuration.theme)
    }

    /// One entry now and one at the start of each upcoming verse day, so the
    /// verse changes at the user's chosen time even if the app stays closed.
    func timeline(for configuration: VerseWidgetConfiguration, in context: Context) async -> Timeline<VerseEntry> {
        let payload = VerseWidgetStore.loadPayload() ?? .sample
        let selection = VerseWidgetStore.loadSelection()
        let now = Date.now
        let starts = [now] + payload.days.map(\.start).filter { $0 > now }
        let entries = starts.map { entry(at: $0, payload: payload, selection: selection, theme: configuration.theme) }
        let refresh = payload.days.last.map { $0.start.addingTimeInterval(24 * 3600) } ?? now.addingTimeInterval(6 * 3600)
        return Timeline(entries: entries, policy: .after(max(refresh, now.addingTimeInterval(3600))))
    }

    private func entry(at date: Date, payload: VerseWidgetPayload,
                       selection: WidgetSelection?, theme: WidgetTheme) -> VerseEntry {
        VerseEntry(date: date,
                   resolved: .resolve(payload, selection: selection, at: date),
                   featured: Array(payload.featured),
                   translation: payload.translation,
                   theme: theme)
    }
}

// MARK: - Views

struct VerseWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: VerseEntry

    private var theme: WidgetTheme { entry.theme }
    private var verse: WidgetVerse { entry.resolved.verse }

    var body: some View {
        content
            .widgetURL(verse.url)
            .containerBackground(for: .widget) {
                if family.isAccessory {
                    Color.clear
                } else {
                    theme.background
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryInline:
            Label("\(verse.reference) · \(verse.text)", systemImage: "bookmark.fill")
        case .accessoryRectangular:
            LockRectangular(verse: verse)
        case .accessoryCircular:
            LockCircular(streak: entry.resolved.streak)
        case .systemLarge:
            LargeVerse(entry: entry)
        case .systemMedium:
            MediumVerse(entry: entry)
        default:
            SmallVerse(entry: entry)
        }
    }
}

/// Eyebrow and ribbon shared by the Home Screen sizes.
private struct VerseHeader: View {
    let title: String
    let theme: WidgetTheme
    var ribbon = CGSize(width: 12, height: 30)

    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 10, weight: .bold))
            .tracking(0.8)
            .foregroundStyle(theme.accent)
            .lineLimit(1)
            .widgetAccentable()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, ribbon.width + 8)
            .overlay(alignment: .topTrailing) {
                RibbonShape()
                    .fill(theme.accent)
                    .frame(width: ribbon.width, height: ribbon.height)
                    .offset(y: -16)
                    .widgetAccentable()
            }
    }
}

private struct SmallVerse: View {
    let entry: VerseEntry

    var body: some View {
        let theme = entry.theme
        VStack(alignment: .leading, spacing: 6) {
            VerseHeader(title: entry.resolved.mood?.title ?? "Today", theme: theme)
            Text(entry.resolved.verse.text)
                .font(.system(size: 15, design: .serif))
                .foregroundStyle(theme.text)
                .lineSpacing(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Text(entry.resolved.verse.reference)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.secondary)
                .lineLimit(1)
                .widgetAccentable()
        }
    }
}

private struct MediumVerse: View {
    let entry: VerseEntry

    var body: some View {
        let theme = entry.theme
        let resolved = entry.resolved
        VStack(alignment: .leading, spacing: 8) {
            VerseHeader(title: resolved.mood?.eyebrow ?? "Verse of the day", theme: theme)
            Text(resolved.verse.text)
                .font(.system(size: 17, design: .serif))
                .foregroundStyle(theme.text)
                .lineSpacing(1.5)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.trailing, 8)
            HStack(spacing: 8) {
                ReferenceLabel(text: "\(resolved.verse.reference) · \(entry.translation)", theme: theme)
                Spacer(minLength: 0)
                WidgetButtons(resolved: resolved, theme: theme)
            }
        }
    }
}

private struct LargeVerse: View {
    let entry: VerseEntry

    var body: some View {
        let theme = entry.theme
        let resolved = entry.resolved
        VStack(alignment: .leading, spacing: 0) {
            VerseHeader(title: resolved.mood?.eyebrow ?? "Verse of the day", theme: theme,
                        ribbon: CGSize(width: 14, height: 36))
            Spacer(minLength: 6)
            Text(resolved.verse.text)
                .font(.system(size: 22, design: .serif))
                .foregroundStyle(theme.text)
                .lineSpacing(2)
                .lineLimit(6)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(.trailing, 8)
            ReferenceLabel(text: "\(resolved.verse.reference) · \(entry.translation)", theme: theme)
                .padding(.top, 10)
            Spacer(minLength: 8)

            if !entry.featured.isEmpty {
                Text("How are you today?")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.secondary)
                HStack(spacing: 0) {
                    ForEach(entry.featured, id: \.raw) { mood in
                        MoodFaceButton(mood: mood, isOn: resolved.mood?.raw == mood.raw, theme: theme)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, 8)
            }

            HStack(spacing: 8) {
                Button(intent: MarkWidgetReadIntent()) {
                    Label(resolved.isRead ? "Read today" : "Mark as read",
                          systemImage: resolved.isRead ? "checkmark.circle.fill" : "checkmark.circle")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(resolved.isRead ? theme.onAccent : theme.accent)
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(resolved.isRead ? theme.accent : theme.control, in: Capsule())
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.plain)
                .widgetAccentable()
                Spacer(minLength: 0)
                WidgetButtons(resolved: resolved, theme: theme)
            }
            .padding(.top, 12)
        }
        .padding(4)
    }
}

private struct ReferenceLabel: View {
    let text: String
    let theme: WidgetTheme

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(theme.secondary)
            .lineLimit(1)
            .widgetAccentable()
    }
}

/// Save, and "another verse" once a mood is picked.
private struct WidgetButtons: View {
    let resolved: ResolvedWidgetVerse
    let theme: WidgetTheme

    var body: some View {
        HStack(spacing: 8) {
            Button(intent: ToggleVerseSavedIntent(verseID: resolved.verse.id, saved: !resolved.isSaved)) {
                round(resolved.isSaved ? "heart.fill" : "heart", isOn: resolved.isSaved)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(resolved.isSaved ? "Remove from Saved" : "Save verse")

            if resolved.canShowAnother {
                Button(intent: NextWidgetVerseIntent()) {
                    round("arrow.clockwise", isOn: false)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Another verse")
            }
        }
        .invalidatableContent()
    }

    private func round(_ symbol: String, isOn: Bool) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(isOn ? theme.onAccent : theme.accent)
            .frame(width: 32, height: 32)
            .background(isOn ? theme.accent : theme.control, in: Circle())
            .widgetAccentable()
    }
}

private struct MoodFaceButton: View {
    let mood: WidgetMood
    let isOn: Bool
    let theme: WidgetTheme

    var body: some View {
        Button(intent: SelectWidgetMoodIntent(mood: mood.raw)) {
            VStack(spacing: 4) {
                Image(mood.face)
                    .resizable()
                    .desaturatedWhenAccented()
                    .scaledToFit()
                    .padding(isOn ? 3 : 0)
                    .frame(width: 36, height: 36)
                    .overlay {
                        if isOn {
                            Circle().strokeBorder(theme.accent, lineWidth: 2).widgetAccentable()
                        }
                    }
                Text(mood.title)
                    .font(.system(size: 10, weight: isOn ? .bold : .medium))
                    .foregroundStyle(isOn ? theme.accent : theme.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(mood.title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct LockRectangular: View {
    let verse: WidgetVerse

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Label(verse.reference.uppercased(), systemImage: "bookmark.fill")
                .font(.system(size: 11, weight: .bold))
                .labelStyle(TightLabelStyle())
                .widgetAccentable()
            Text(verse.text)
                .font(.system(size: 13, design: .serif))
                .lineLimit(3)
                .minimumScaleFactor(0.9)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct LockCircular: View {
    let streak: Int

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            if streak > 0 {
                VStack(spacing: 0) {
                    Image(systemName: "bookmark.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .widgetAccentable()
                    Text("\(streak)")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                    Text(streak == 1 ? "DAY" : "DAYS")
                        .font(.system(size: 7, weight: .bold))
                        .tracking(0.5)
                }
            } else {
                Image(systemName: "bookmark.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .widgetAccentable()
            }
        }
        .accessibilityLabel(streak > 0 ? "\(streak)-day streak" : "Today's verse")
    }
}

private struct TightLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.icon.font(.system(size: 8, weight: .bold))
            configuration.title
        }
    }
}

/// The bookmark ribbon from the Today verse card: a band with a notched end.
struct RibbonShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - rect.width * 0.45))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private extension WidgetFamily {
    var isAccessory: Bool {
        self == .accessoryInline || self == .accessoryRectangular || self == .accessoryCircular
    }
}

private extension Image {
    /// Keeps the mood faces readable in tinted and clear Home Screens.
    @ViewBuilder func desaturatedWhenAccented() -> some View {
        if #available(iOS 18, *) {
            widgetAccentedRenderingMode(.desaturated)
        } else {
            self
        }
    }
}

// MARK: - Widget

struct VerseOfTheDayWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "VerseOfTheDay", intent: VerseWidgetConfiguration.self,
                               provider: VerseProvider()) { entry in
            VerseWidgetView(entry: entry)
        }
        .configurationDisplayName("Verse of the Day")
        .description("Today's verse. Pick a mood right on the large widget.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryRectangular, .accessoryInline, .accessoryCircular])
    }
}

// MARK: - Sample

extension VerseWidgetPayload {
    /// Shown in the widget gallery and before the app has written anything.
    static let sample: VerseWidgetPayload = {
        func mood(_ raw: String, _ eyebrow: String, _ id: String, _ ref: String, _ text: String) -> WidgetMood {
            WidgetMood(raw: raw, title: raw.capitalized, eyebrow: eyebrow,
                       verses: [WidgetVerse(id: id, reference: ref, text: text)])
        }
        return VerseWidgetPayload(
            days: [WidgetDay(start: .distantPast, verse: .fallback)],
            moods: [
                mood("anxious", "For when you feel anxious", "PHP.4.6", "Philippians 4:6",
                     "Be careful for nothing; but in every thing by prayer and supplication with thanksgiving let your requests be made known unto God."),
                mood("grieving", "For when you're grieving", "MAT.5.4", "Matthew 5:4",
                     "Blessed are they that mourn: for they shall be comforted."),
                mood("doubting", "For when you feel doubting", "MRK.9.24", "Mark 9:24",
                     "Lord, I believe; help thou mine unbelief."),
                mood("thankful", "For a thankful heart", "PSA.107.1", "Psalm 107:1",
                     "O give thanks unto the LORD, for he is good: for his mercy endureth for ever."),
                mood("weary", "For when you feel weary", "MAT.11.28", "Matthew 11:28",
                     "Come unto me, all ye that labour and are heavy laden, and I will give you rest."),
                mood("lost", "For when you feel lost", "PRO.3.6", "Proverbs 3:6",
                     "In all thy ways acknowledge him, and he shall direct thy paths."),
            ],
            featuredCount: 6, translation: "KJV", streak: 3, isActiveToday: true,
            savedIDs: [], written: .distantPast)
    }()
}
