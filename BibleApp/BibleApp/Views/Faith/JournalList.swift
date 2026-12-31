import SwiftUI
import SwiftData
import BibleFeedKit

struct JournalList: View {
    let openReader: (String, Translation?) -> Void
    @Query(sort: \JournalEntry.createdAt, order: .reverse) private var entries: [JournalEntry]
    @State private var selection: JournalEntry?
    @State private var search = ""

    private var matches: [JournalEntry] {
        let term = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return entries }
        return entries.filter { entry in
            [entry.reference, entry.response, entry.prompt, entry.passage, entry.mood ?? ""]
                .contains { $0.localizedStandardContains(term) }
        }
    }

    var body: some View {
        FaithSheet(title: "Journal") {
            if entries.isEmpty {
                ContentUnavailableView("Your journal is empty", systemImage: "book.pages",
                                       description: Text("Write your first reflection in Today."))
                    .padding(.top, 56)
            } else {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(Color.ribbonMuted)
                    TextField("Search journal", text: $search)
                        .autocorrectionDisabled()
                    if !search.isEmpty {
                        Button { search = "" } label: {
                            Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                        }.accessibilityLabel("Clear search")
                    }
                }
                .padding(.horizontal, 14).frame(minHeight: 48)
                .background(Color.ribbonPaper, in: .rect(cornerRadius: 14))
                .padding(.bottom, 12)
                let results = matches
                if results.isEmpty {
                    ContentUnavailableView.search(text: search)
                } else {
                    LazyVStack(spacing: 14) {
                        ForEach(results) { entry in
                            row(entry)
                        }
                    }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .sheet(item: $selection) { entry in JournalEditor(entry: entry) }
    }

    private func row(_ entry: JournalEntry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { selection = entry } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(entry.createdAt, format: .dateTime.month(.abbreviated).day().year())
                        if let mood = entry.mood { Text("·  " + mood) }
                        Spacer()
                        Image(systemName: "square.and.pencil")
                    }
                    .font(.subheadline.weight(.medium)).foregroundStyle(Color.ribbonSage)
                    Text(entry.prompt).font(.ribbonSerif(19, weight: .semibold))
                    Text(entry.response).font(.body).lineLimit(3)
                        .foregroundStyle(Color.ribbonMuted)
                }
                .contentShape(.rect)
                .multilineTextAlignment(.leading)
            }
            .accessibilityIdentifier("journal.entry")
            Divider().padding(.top, 6)
            Button { openReader(entry.verseID, Translation(rawValue: entry.translation)) } label: {
                HStack {
                    Text(entry.reference)
                    Spacer()
                    RibbonIcon("next", size: 15)
                }
                .font(.subheadline.weight(.semibold)).foregroundStyle(Color.ribbonRed)
                .frame(minHeight: 44).contentShape(.rect)
            }
            .accessibilityHint("Read chapter")
        }
        .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 6)
        .background(Color.ribbonPaper, in: .rect(cornerRadius: 18))
    }
}
