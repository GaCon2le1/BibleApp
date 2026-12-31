import SwiftUI
import StoreKit
import BibleFeedKit

/// Choices made in Settings that have no feature behind them yet. They are
/// stored so the screen works; the reminder, verse time and text size get
/// wired up in a later round.
enum SettingsKeys {
    static let appearance = "appearance"
    static let textSize = "textSize"
    static let verseTime = "verseTime"
    static let dailyReminder = "dailyReminder"
}

enum AppearanceChoice: String, CaseIterable, Identifiable {
    case light, dark, auto

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var colorScheme: ColorScheme? {
        switch self {
        case .light: .light
        case .dark: .dark
        case .auto: nil
        }
    }
}

enum TextSizeChoice: String, CaseIterable, Identifiable {
    case standard, large, larger

    var id: String { rawValue }
    var title: String {
        switch self {
        case .standard: "Default"
        case .large: "Large"
        case .larger: "Larger"
        }
    }
}

struct SettingsView: View {
    let state: UserState
    let onAddWidget: () -> Void

    @Environment(\.requestReview) private var requestReview
    @AppStorage(SettingsKeys.appearance) private var appearance = AppearanceChoice.auto.rawValue
    @AppStorage(SettingsKeys.textSize) private var textSize = TextSizeChoice.standard.rawValue
    @AppStorage(SettingsKeys.verseTime) private var verseTime = 7 * 3600.0
    @AppStorage(SettingsKeys.dailyReminder) private var dailyReminder = true
    @State private var notificationsDenied = false
    @Environment(\.scenePhase) private var scenePhase

    private var translation: Binding<Translation> {
        Binding(get: { state.preferredTranslation },
                set: { state.setPreferredTranslation($0) })
    }

    /// Seconds after midnight, shown as a time of day.
    private var verseTimeDate: Binding<Date> {
        Binding(get: { Calendar.current.startOfDay(for: .now).addingTimeInterval(verseTime) },
                set: { verseTime = $0.timeIntervalSince(Calendar.current.startOfDay(for: $0)) })
    }

    var body: some View {
        List {
            Section {
                streakSummary
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                Picker(selection: translation) {
                    ForEach(Translation.allCases, id: \.self) { item in
                        Text(item.displayName).tag(item)
                    }
                } label: {
                    SettingsLabel("Translation", symbol: "text.book.closed")
                }
                .pickerStyle(.navigationLink)

                Button {
                    state.reopenTopicPicker()
                } label: {
                    LabeledContent {
                        Text("\(state.topics.count) chosen")
                    } label: {
                        SettingsLabel("Topics", symbol: "tag")
                    }
                }
                .foregroundStyle(Color.theme.textPrimary)

                Picker(selection: $textSize) {
                    ForEach(TextSizeChoice.allCases) { item in
                        Text(item.title).tag(item.rawValue)
                    }
                } label: {
                    SettingsLabel("Text size", symbol: "textformat.size")
                }
                .pickerStyle(.navigationLink)
            } header: {
                sectionHeader("Reading")
            }
            .listRowBackground(Color.theme.surface.opacity(0.92))

            Section {
                DatePicker(selection: verseTimeDate, displayedComponents: .hourAndMinute) {
                    SettingsLabel("New verse at", symbol: "clock")
                }

                Toggle(isOn: $dailyReminder) {
                    SettingsLabel("Daily reminder", symbol: "bell")
                }
                .tint(Color.theme.sky)

                Button(action: onAddWidget) {
                    NavigationRow { SettingsLabel("Add the widget", symbol: "square.grid.2x2") }
                }
                .foregroundStyle(Color.theme.textPrimary)
            } header: {
                sectionHeader("Daily verse")
            } footer: {
                if dailyReminder && notificationsDenied {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Notifications are turned off for this app, so the reminder can't arrive.")
                        Button("Turn on in iOS Settings") {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.theme.accent)
                    }
                    .font(.footnote)
                }
            }
            .listRowBackground(Color.theme.surface.opacity(0.92))

            Section {
                LabeledContent {
                    Picker("Theme", selection: $appearance) {
                        ForEach(AppearanceChoice.allCases) { item in
                            Text(item.title).tag(item.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                } label: {
                    SettingsLabel("Theme", symbol: "moon")
                }
            } header: {
                sectionHeader("Appearance")
            }
            .listRowBackground(Color.theme.surface.opacity(0.92))

            Section {
                Button {
                    requestReview()
                } label: {
                    NavigationRow { SettingsLabel("Rate the app", symbol: "star") }
                }
                .foregroundStyle(Color.theme.textPrimary)
            } header: {
                sectionHeader("Support")
            } footer: {
                Text(versionText)
                    .frame(maxWidth: .infinity)
                    .padding(.top, Spacing.m)
            }
            .listRowBackground(Color.theme.surface.opacity(0.92))
        }
        .listSectionSpacing(Spacing.l)
        .scrollContentBackground(.hidden)
        .background { AppBackground(style: .sky) }
        .navigationTitle("Settings")
        .task(id: scenePhase) { notificationsDenied = await DailyReminder.isDenied() }
        .onChange(of: dailyReminder) { _, isOn in
            Track.reminderToggle(on: isOn)
            guard isOn else { return }
            Task {
                _ = await DailyReminder.requestPermission()
                notificationsDenied = await DailyReminder.isDenied()
            }
        }
    }

    private var streakSummary: some View {
        HStack(spacing: Spacing.sm + 2) {
            Image(systemName: "flame.fill")
                .font(.title2)
                .foregroundStyle(Color.orange)
                .frame(width: 52, height: 52)
                .background(Color.theme.onSky.opacity(0.14),
                            in: RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(state.streak == 0 ? "Start your streak" : "\(state.streak)-day streak")
                    .font(.system(.title3, design: .serif).weight(.semibold))
                Text("Longest \(state.longestStreak) \(state.longestStreak == 1 ? "day" : "days") · \(state.savedIDs.count) saved")
                    .font(.footnote)
                    .opacity(0.75)
            }
            .foregroundStyle(Color.theme.onSky)
            Spacer(minLength: 0)
        }
        .padding(Spacing.m)
        .background(Color.theme.sky, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.theme.skyHeader)
    }

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return "Version \(version) (\(build))"
    }
}

/// A row label: an SF Symbol in a soft sky square, then the title.
private struct SettingsLabel: View {
    let title: String
    let symbol: String

    init(_ title: String, symbol: String) {
        self.title = title
        self.symbol = symbol
    }

    @ScaledMetric(relativeTo: .body) private var box: CGFloat = 30

    var body: some View {
        Label {
            Text(title)
                .foregroundStyle(Color.theme.textPrimary)
        } icon: {
            Image(systemName: symbol)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.theme.sky)
                .frame(width: box, height: box)
                .background(Color.theme.skySoft, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }
}

/// A plain button row that looks like a navigation row.
private struct NavigationRow<Label: View>: View {
    @ViewBuilder let label: Label

    var body: some View {
        HStack {
            label
            Spacer(minLength: Spacing.s)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.theme.textSecondary.opacity(0.6))
        }
        .contentShape(Rectangle())
    }
}
