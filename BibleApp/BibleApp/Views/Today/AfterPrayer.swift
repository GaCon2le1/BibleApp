import SwiftUI
import SwiftData
import BibleFeedKit

struct AfterPrayer: View {
    let session: PrayerSession
    let accent: Color
    @Environment(ScriptureStore.self) private var scripture
    @State private var draft: JournalEntry?
    @Query private var saved: [JournalEntry]

    init(session: PrayerSession, accent: Color) {
        self.session = session
        self.accent = accent
        let key = session.reflectionKey
        _saved = Query(filter: #Predicate<JournalEntry> { $0.key == key })
    }

    var body: some View {
        VStack(spacing: 14) {
            if let reading = session.recording.psalm {
                Text(reading.prayer).font(.ribbonSerif(18)).lineSpacing(3)
                    .multilineTextAlignment(.center).accessibilityIdentifier("psalm.prayer")
            }
            Text("How is your heart now?").font(.ribbonSerif(24, weight: .semibold))
                .multilineTextAlignment(.center)
            LazyVGrid(columns: [.init(.flexible()), .init(.flexible())], spacing: 8) {
                ForEach(PrayerFeeling.allCases, id: \.self) { feeling in
                    let selected = session.feeling == feeling
                    Button {
                        session.feeling = selected ? nil : feeling
                    } label: {
                        Text(feeling.rawValue).font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(accent.opacity(selected ? 0.22 : 0.07), in: Capsule())
                            .overlay { if selected { Capsule().stroke(accent) } }
                    }
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("feeling." + feeling.rawValue)
                }
            }
            if let verse = scripture.verse(session.timeline.verseID, translation: .kjv) {
                Button(saved.isEmpty ? "Write a reflection" : "View reflection", systemImage: "square.and.pencil") {
                    draft = saved.first ?? JournalEntry(key: session.reflectionKey, verse: verse,
                                                       mood: session.feeling?.rawValue,
                                                       prompt: "What would you like to bring to God today?")
                }
                .font(.headline).foregroundStyle(accent).frame(minHeight: 44)
                .accessibilityIdentifier("prayer.reflect")
            }
        }
        .sheet(item: $draft) { JournalEditor(entry: $0).preferredColorScheme(.light) }
    }
}
