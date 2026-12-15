import SwiftUI
import BibleFeedKit

/// The Bible tab: continue where you stopped, open today's verse in its
/// chapter, or pick any book from the shelves.
struct BookView: View {
    let store: ContentStore
    let state: UserState

    @Environment(BibleNavigator.self) private var navigator
    @State private var pickedBook: BibleBook?

    private var translation: Translation { state.preferredTranslation }

    /// Today's verse, or the mood verse when one was picked today.
    private var todayEntry: VerseIndexEntry? {
        if let id = state.todaysMoodVerseID, let entry = store.entry(for: id) { return entry }
        return VerseOfTheDay.entry(in: store.index, on: VerseDay.dayDate())
    }

    var body: some View {
        @Bindable var navigator = navigator
        NavigationStack(path: $navigator.path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    titleRow
                    ContinueReadingCard(state: state, fallback: todayEntry) { book, chapter, verse in
                        navigator.path.append(.chapter(book: book, chapter: chapter, verse: verse))
                    }
                    if let entry = todayEntry, state.lastReadBook != nil {
                        TodayInContextRow(entry: entry) {
                            navigator.path.append(.chapter(book: entry.book, chapter: entry.chapter, verse: entry.verse))
                        }
                        .padding(.top, Spacing.s + 2)
                    }
                    testament(old: true)
                    testament(old: false)
                }
                .padding(.horizontal, Spacing.ml)
                .padding(.bottom, Spacing.xl)
            }
            .scrollIndicators(.hidden)
            .statusBarScrim(.dawn)
            .background { AppBackground(style: .dawn) }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: BibleRoute.self) { route in
                switch route {
                case let .chapter(book, chapter, verse):
                    ChapterReaderView(store: store, state: state, book: book, chapter: chapter, verse: verse)
                case let .shelf(id):
                    ShelfGridView(shelfID: id, state: state) { pickedBook = $0 }
                case .search:
                    BookSearchView(state: state) { pickedBook = $0 }
                }
            }
            .sheet(item: $pickedBook) { book in
                BookChaptersSheet(book: book, state: state,
                                  currentChapter: state.lastReadBook == book.id ? state.lastReadChapter : nil,
                                  todayChapter: todayEntry?.book == book.id
                                      ? BibleText.locate(book: book.id, chapter: todayEntry!.chapter,
                                                         verse: todayEntry!.verse, in: translation).chapter
                                      : nil) { chapter in
                    let verse = todayEntry.flatMap { $0.book == book.id ? $0 : nil }
                    let hasToday = verse.map { BibleText.locate(book: $0.book, chapter: $0.chapter, verse: $0.verse, in: translation).chapter == chapter } ?? false
                    navigator.path.append(.chapter(book: book.id,
                                                   chapter: hasToday ? verse!.chapter : chapter,
                                                   verse: hasToday ? verse!.verse : nil))
                }
            }
        }
    }

    private var titleRow: some View {
        HStack(spacing: Spacing.s) {
            Text("Bible")
                .font(.screenTitle)
                .foregroundStyle(Color.theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button { navigator.path.append(.search) } label: {
                Image(systemName: "magnifyingglass")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.theme.textSecondary)
                    .frame(width: 38, height: 38)
                    .background(Color.theme.card.opacity(0.88), in: Circle())
                    .shadow(color: Color.theme.cardShadow.opacity(0.08), radius: 4, y: 2)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Search books")
            Menu {
                Picker("Translation", selection: Binding(get: { translation },
                                                         set: { state.setPreferredTranslation($0) })) {
                    ForEach(Translation.allCases, id: \.self) { item in
                        Text(item.displayName).tag(item)
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(translation.rawValue)
                    Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                }
                .font(.footnote.weight(.bold))
                .foregroundStyle(Color.theme.accent)
                .padding(.horizontal, Spacing.sm)
                .frame(height: 38)
                .background(Color.theme.card.opacity(0.88), in: Capsule())
                .shadow(color: Color.theme.cardShadow.opacity(0.08), radius: 4, y: 2)
                .frame(minHeight: 44)
                .contentShape(Capsule())
            }
            .accessibilityLabel("Translation, \(translation.displayName)")
        }
        .padding(.top, Spacing.s)
        .padding(.bottom, Spacing.m)
    }

    /// Chapters read per book, counted once per render rather than per cover.
    private var readCounts: [String: Int] {
        state.readChapters.reduce(into: [:]) { counts, key in
            if let book = key.split(separator: ".").first { counts[String(book), default: 0] += 1 }
        }
    }

    @ViewBuilder
    private func testament(old: Bool) -> some View {
        let shelves = BibleLibrary.shelves(for: translation).filter { $0.isOldTestament == old }
        let counts = readCounts
        let count = shelves.reduce(0) { $0 + $1.books.count }
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(old ? "Old Testament" : "New Testament")
                    .font(.system(.title2, design: .serif).weight(.semibold))
                    .foregroundStyle(Color.theme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(count) books")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.theme.textSecondary)
            }
            .padding(.top, Spacing.xl)
            ForEach(shelves) { shelf in
                ShelfRow(shelf: shelf, readCounts: counts, currentBook: state.lastReadBook,
                         translation: translation,
                         onSeeAll: { navigator.path.append(.shelf(shelf.id)) },
                         onPick: { pickedBook = $0 })
            }
        }
    }
}

// MARK: - Continue reading

private struct ContinueReadingCard: View {
    let state: UserState
    /// Today's verse, offered as the place to start before anything is read.
    let fallback: VerseIndexEntry?
    let onOpen: (String, Int, Int?) -> Void

    private var translation: Translation { state.preferredTranslation }

    private var spot: (book: BibleBook, chapter: Int, verse: Int?, isStart: Bool)? {
        if let id = state.lastReadBook, let book = BibleLibrary.book(id), state.lastReadChapter > 0 {
            return (book, state.lastReadChapter, nil, false)
        }
        if let fallback, let book = BibleLibrary.book(fallback.book) {
            return (book, fallback.chapter, fallback.verse, true)
        }
        return nil
    }

    var body: some View {
        if let spot {
            let verses = BibleText.verses(of: spot.book.id, chapter: spot.chapter, in: translation)
            let verse = spot.isStart ? BibleText.locate(book: spot.book.id, chapter: spot.chapter, verse: spot.verse ?? 1, in: translation).verse
                                     : min(max(state.lastReadVerse, 1), max(verses.count, 1))
            let quote = verse <= verses.count ? verses[verse - 1] : ""
            Button { onOpen(spot.book.id, spot.chapter, spot.verse) } label: {
                HStack(alignment: .top, spacing: Spacing.m) {
                    BookSpine(book: spot.book, width: 62, height: 88)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(spot.isStart ? "START WITH TODAY'S VERSE" : "CONTINUE READING")
                            .font(.caption.weight(.bold))
                            .tracking(0.9)
                            .foregroundStyle(Color.theme.accent)
                        Text(spot.book.title(chapter: spot.chapter))
                            .font(.system(.title2, design: .serif).weight(.semibold))
                            .foregroundStyle(Color.theme.textPrimary)
                        Text("\u{201C}\(quote)\u{201D}")
                            .font(.system(.subheadline, design: .serif))
                            .foregroundStyle(Color.theme.textSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        HStack(spacing: Spacing.s) {
                            ProgressCapsule(value: Double(verse) / Double(max(verses.count, 1)))
                            Text("\(verse) / \(verses.count)")
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(Color.theme.textSecondary)
                        }
                        .padding(.top, Spacing.s)
                    }
                    .padding(.trailing, Spacing.ml)
                }
                .padding(Spacing.ml)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.theme.card, in: RoundedRectangle(cornerRadius: Radius.hero, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    RibbonShape()
                        .fill(Color.theme.bookmark)
                        .frame(width: 14, height: 36)
                        .padding(.trailing, 22)
                }
                .shadow(color: Color.theme.cardShadow.opacity(0.09), radius: 13, y: 10)
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("\(spot.isStart ? "Start with today's verse" : "Continue reading"), \(spot.book.title(chapter: spot.chapter)), verse \(verse) of \(verses.count)")
        }
    }
}

private struct ProgressCapsule: View {
    let value: Double

    var body: some View {
        Capsule()
            .fill(Color.theme.separator.opacity(0.5))
            .frame(height: 5)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule().fill(Color.theme.accent)
                        .frame(width: max(5, proxy.size.width * min(max(value, 0), 1)))
                }
            }
    }
}

private struct TodayInContextRow: View {
    let entry: VerseIndexEntry
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: Spacing.sm) {
                RibbonShape()
                    .fill(Color.theme.accent)
                    .frame(width: 9, height: 15)
                    .frame(width: 38, height: 38)
                    .background(Color.verseHighlight, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Today's verse in context")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.theme.textPrimary)
                    Text(entry.reference)
                        .font(.footnote)
                        .foregroundStyle(Color.theme.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.theme.textSecondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, Spacing.sm)
            .background(Color.theme.card.opacity(0.72), in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }
}

// MARK: - Shelves

private struct ShelfRow: View {
    let shelf: BibleShelf
    let readCounts: [String: Int]
    let currentBook: String?
    let translation: Translation
    let onSeeAll: () -> Void
    let onPick: (BibleBook) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text(shelf.title.uppercased())
                    .font(.footnote.weight(.bold))
                    .tracking(0.9)
                    .foregroundStyle(Color.theme.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if shelf.books.count > 3 {
                    Button("See all", action: onSeeAll)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.theme.accent)
                        .frame(minHeight: 44)
                }
            }
            .padding(.top, Spacing.s)
            .frame(minHeight: 44)

            ScrollView(.horizontal) {
                LazyHStack(alignment: .bottom, spacing: Spacing.sm) {
                    ForEach(shelf.books) { book in
                        Button { onPick(book) } label: {
                            spine(book)
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(.horizontal, Spacing.ml)
                .padding(.top, Spacing.s)
                .padding(.bottom, 14)
                .background(alignment: .bottom) { ShelfPlank() }
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -Spacing.ml)
        }
    }

    private func spine(_ book: BibleBook) -> some View {
        let count = book.chapterCount(in: translation)
        let read = readCounts[book.id] ?? 0
        return BookSpine(book: book, chapterCount: count,
                         progress: Double(read) / Double(max(count, 1)),
                         isCurrent: currentBook == book.id,
                         height: count >= 40 ? 132 : 122)
    }
}

/// The light wooden plank the books stand on.
private struct ShelfPlank: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(LinearGradient(colors: [Color(light: 0xE6DCCB, dark: 0x3A342C), Color(light: 0xD8CCB6, dark: 0x2E2924)],
                                 startPoint: .top, endPoint: .bottom))
            .frame(height: 8)
            .shadow(color: Color.theme.cardShadow.opacity(0.1), radius: 5, y: 6)
            .padding(.horizontal, Spacing.sm)
            .padding(.bottom, 6)
            .accessibilityHidden(true)
    }
}

/// Every book of one shelf, three across.
private struct ShelfGridView: View {
    let shelfID: String
    let state: UserState
    let onPick: (BibleBook) -> Void

    private var shelf: BibleShelf? {
        BibleLibrary.shelves(for: state.preferredTranslation).first { $0.id == shelfID }
    }

    var body: some View {
        ScrollView {
            if let shelf {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.m), count: 3),
                          spacing: Spacing.l) {
                    ForEach(shelf.books) { book in
                        let count = book.chapterCount(in: state.preferredTranslation)
                        Button { onPick(book) } label: {
                            BookSpine(book: book, chapterCount: count,
                                      progress: Double(state.readCount(of: book.id)) / Double(max(count, 1)),
                                      isCurrent: state.lastReadBook == book.id,
                                      width: 98, height: 140)
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(Spacing.ml)
            }
        }
        .background(Color.theme.background.ignoresSafeArea())
        .navigationTitle(shelf?.title ?? "")
        .navigationBarTitleDisplayMode(.large)
    }
}

/// Find a book by name.
private struct BookSearchView: View {
    let state: UserState
    let onPick: (BibleBook) -> Void

    @State private var query = ""

    private var results: [BibleBook] {
        let books = BibleLibrary.books.filter { !$0.isDeuterocanon || state.preferredTranslation == .cpdv }
        guard !query.isEmpty else { return books }
        return books.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        List(results) { book in
            Button { onPick(book) } label: {
                HStack(spacing: Spacing.sm) {
                    BookSpine(book: book, width: 30, height: 42)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(book.name)
                            .font(.system(.body, design: .serif).weight(.semibold))
                            .foregroundStyle(Color.theme.textPrimary)
                        Text(book.blurb)
                            .font(.footnote)
                            .foregroundStyle(Color.theme.textSecondary)
                            .lineLimit(1)
                    }
                }
            }
            .listRowBackground(Color.theme.card)
        }
        .scrollContentBackground(.hidden)
        .background(Color.theme.background.ignoresSafeArea())
        .overlay {
            if results.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .navigationTitle("Books")
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search books")
    }
}
