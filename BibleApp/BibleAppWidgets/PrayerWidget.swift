import SwiftUI
import WidgetKit

private struct PrayerEntry: TimelineEntry {
    let date: Date
    let snapshot: PrayerWidgetSnapshot
}

private struct PrayerProvider: TimelineProvider {
    func placeholder(in context: Context) -> PrayerEntry { PrayerEntry(date: .now, snapshot: .init()) }

    func getSnapshot(in context: Context, completion: @escaping (PrayerEntry) -> Void) {
        completion(PrayerEntry(date: .now, snapshot: .shared))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerEntry>) -> Void) {
        let now = Date.now
        let calendar = Calendar.current
        let snapshot = PrayerWidgetSnapshot.shared
        var dates = [now]
        for offset in 0...2 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: now) else { continue }
            for hour in [0, 5, 12, 17, 22] {
                if let date = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day), date > now {
                    dates.append(date)
                }
            }
        }
        completion(Timeline(entries: dates.map { PrayerEntry(date: $0, snapshot: snapshot) }, policy: .atEnd))
    }
}

struct PrayerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: PrayerWidgetSnapshot.kind, provider: PrayerProvider()) { entry in
            PrayerWidgetView(entry: entry)
        }
        .configurationDisplayName("Daily prayer")
        .description("Listen to a short prayer or resume your guided reflection.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct PrayerWidgetView: View {
    let entry: PrayerEntry
    @Environment(\.widgetFamily) private var family
    private var hour: Int { Calendar.current.component(.hour, from: entry.date) }
    private var morning: Bool { (5..<17).contains(hour) }
    private var title: String {
        switch hour {
        case 5..<12: "Morning prayer"
        case 12..<17: "Afternoon prayer"
        case 17..<22: "Evening prayer"
        default: "Night prayer"
        }
    }
    private var resume: Bool { entry.snapshot.canResume }
    private var ink: Color { morning ? Color(red: 0.31, green: 0.18, blue: 0.14) : .white }
    private var startURL: URL { URL(string: "bibleapp://daily-prayer")! }
    private var primary: URL { resume ? URL(string: "bibleapp://resume-prayer")! : startURL }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: morning ? "sunrise.fill" : "moon.stars.fill")
                Spacer()
                HStack(spacing: 4) {
                    ForEach(-6...0, id: \.self) { day in
                        let date = Calendar.current.date(byAdding: .day, value: day, to: entry.date) ?? entry.date
                        let active = entry.snapshot.listenedDays.contains { Calendar.current.isDate(date, inSameDayAs: $0) }
                        Circle().fill(ink.opacity(active ? 1 : 0.18)).frame(width: 6, height: 6)
                    }
                }.privacySensitive().accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            Text(title)
                .font(.system(.title2, design: .serif, weight: .semibold)).minimumScaleFactor(0.72)
            Spacer(minLength: 0)
            HStack {
                Label(resume ? "Resume" : "Pray now", systemImage: "play.fill")
                    .privacySensitive()
                if family == .systemMedium && resume {
                    Spacer()
                    Link("Short prayer", destination: startURL)
                }
            }.font(.subheadline.bold())
        }
        .foregroundStyle(ink)
        .containerBackground(for: .widget) {
            LinearGradient(colors: morning ? [Color(red: 1, green: 0.97, blue: 0.88), Color(red: 0.98, green: 0.79, blue: 0.65)] :
                            [Color(red: 0.09, green: 0.14, blue: 0.21), Color(red: 0.24, green: 0.33, blue: 0.39)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        .widgetURL(primary)
    }
}
