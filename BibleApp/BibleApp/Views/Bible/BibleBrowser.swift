import SwiftUI
import BibleFeedKit

struct BibleTranslationChoices: View {
    @Environment(ScriptureStore.self) private var scripture
    let selected: Translation
    let choose: (Translation) -> Void

    var body: some View {
        ForEach(Translation.allCases, id: \.self) { translation in
            Button {
                scripture.select(translation, apply: choose)
            } label: {
                if translation == selected {
                    Label(translation.displayName, systemImage: "checkmark")
                } else if translation == .kjv {
                    Label(translation.displayName, systemImage: "headphones")
                } else {
                    Text(translation.displayName)
                }
            }
        }
    }
}

enum BibleBrowserRoute: Identifiable {
    case search
    case section(String, String)
    case chapters(String)

    var id: String {
        switch self {
        case .search: return "search"
        case let .section(group, testament): return group + testament
        case let .chapters(book): return book
        }
    }

    static func groupTitle(_ group: String, testament: String) -> String {
        switch group {
        case "Pentateuch": "The Law"
        case "Wisdom": "Wisdom & Poetry"
        case "Historical": testament == "Old" ? "History" : "Acts"
        default: group
        }
    }
}

/// One browser serves both the shelf and reader. A book opens its chapter grid,
/// while a direct reference or full-text hit goes straight to that verse.
struct BibleBrowser: View {
    let translation: Translation
    let route: BibleBrowserRoute
    let current: ScriptureVerse?
    let select: (String) -> Void

    @Environment(ScriptureStore.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [ScriptureVerse] = []
    @State private var searching = false
    @State private var unavailable = false

    private var books: [ScriptureBook] { library.books(for: translation) }
    private var term: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Group {
                switch route {
                case .search:
                    search
                case let .section(group, testament):
                    List {
                        bookRows(books.filter { $0.testament == testament && $0.group == group })
                    }
                    .navigationTitle(BibleBrowserRoute.groupTitle(group, testament: testament))
                case let .chapters(id):
                    chapterGrid(id)
                }
            }
            .navigationDestination(for: String.self) { chapterGrid($0) }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .tint(.ribbonRed)
        .presentationDragIndicator(.visible)
        .alert("Chapter unavailable", isPresented: $unavailable) {
            Button("OK", role: .cancel) {}
        }
    }

    private var search: some View {
        let matching = books.filter { term.isEmpty || $0.name.localizedCaseInsensitiveContains(term) }
        let direct = lookup(term)
        return List {
            if let direct {
                Section("Go to") { resultRow(direct) }
            }
            if !matching.isEmpty {
                Section("Books") { bookRows(matching) }
            }
            if searching {
                ProgressView().frame(maxWidth: .infinity)
            } else if !results.isEmpty {
                Section("Verses") {
                    ForEach(results) { verse in resultRow(verse) }
                }
            } else if direct == nil && matching.isEmpty {
                ContentUnavailableView.search(text: term)
            }
        }
        .navigationTitle("Find in \(translation.rawValue)")
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "Book, verse or keyword")
        .task(id: term) {
            results = []
            searching = false
            let needle = term
            guard needle.count >= 2, direct == nil else { return }
            searching = true
            do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
            let matches = await library.search(needle, translation: translation)
            guard !Task.isCancelled else { return }
            results = matches
            searching = false
        }
    }

    private func lookup(_ text: String) -> ScriptureVerse? {
        let parts = text.split(whereSeparator: \.isWhitespace)
        guard parts.count >= 2, let suffix = parts.last else { return nil }
        let bookName = parts.dropLast().joined(separator: " ").lowercased()
        let digits = suffix.split(separator: ":", omittingEmptySubsequences: false)
        guard (1...2).contains(digits.count), let chapter = Int(digits[0]),
              let book = books.first(where: {
                  $0.name.lowercased() == bookName || $0.id.lowercased() == bookName
                      || ($0.id == "PSA" && bookName == "psalm")
              }), (1...book.chapters).contains(chapter) else { return nil }
        let verses = library.chapter(book: book.id, number: chapter, translation: translation)
        guard digits.count == 2 else { return verses.first }
        guard let number = Int(digits[1]) else { return nil }
        return verses.first { $0.number == number && !$0.text.isEmpty }
    }

    private func bookRows(_ entries: [ScriptureBook]) -> some View {
        ForEach(entries, id: \.id) { book in
            NavigationLink(value: book.id) {
                HStack {
                    Text(book.name)
                    Spacer()
                    Text("\(book.chapters)").foregroundStyle(.secondary)
                }
            }
        }
    }

    private func resultRow(_ verse: ScriptureVerse) -> some View {
        Button { select(verse.id) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(verse.reference).font(.headline).foregroundStyle(Color.ribbonRed)
                Text(verse.text).font(.system(.body, design: .serif)).lineLimit(3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    @ViewBuilder
    private func chapterGrid(_ id: String) -> some View {
        if let book = books.first(where: { $0.id == id }) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 58), spacing: 8)], spacing: 8) {
                        ForEach(1...book.chapters, id: \.self) { chapter in
                            let active = current?.book == id && current?.chapter == chapter
                            Button {
                                if let first = library.chapterSummary(book: id, number: chapter,
                                                                              translation: translation)?.first {
                                    select(first.id)
                                } else { unavailable = true }
                            } label: {
                                Text("\(chapter)")
                                    .font(.ribbonSerif(19, weight: .medium))
                                    .frame(maxWidth: .infinity, minHeight: 52)
                                    .foregroundStyle(active ? .white : Color.ribbonInk)
                                    .background(active ? Color.ribbonRed : Color(hex: 0xEDE5D7),
                                                in: .rect(cornerRadius: 10))
                            }
                            .buttonStyle(RibbonPressStyle())
                            .accessibilityLabel("\(book.name) \(chapter)")
                            .accessibilityAddTraits(active ? .isSelected : [])
                            .id(chapter)
                        }
                    }
                    .padding(20)
                }
                .onAppear {
                    if let current, current.book == id {
                        proxy.scrollTo(current.chapter, anchor: .center)
                    }
                }
            }
            .background(Color.ribbonCream)
            .navigationTitle(book.name)
        } else {
            ContentUnavailableView("Book unavailable", systemImage: "book.closed")
        }
    }
}
