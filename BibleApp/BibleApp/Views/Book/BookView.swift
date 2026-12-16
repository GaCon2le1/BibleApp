import SwiftUI
import BibleFeedKit

/// The Bible tab: continue where you stopped, open today's verse in its
/// chapter, or pick any book from the shelves.
struct BookView: View {
    let store: ContentStore
    let state: UserState

    @Environment(BibleNavigator.self) private var navigator
    @State private var pickedBook: BibleBook?
    /// Old or New Testament shelves; opens on the one being read.
    @State private var showsNew = false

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
                    ContinueReadingCard(state: state, today: todayEntry) { book, chapter, verse in
                        navigator.path.append(.chapter(book: book, chapter: chapter, verse: verse))
                    }
                    TestamentTabs(showsNew: $showsNew)
                        .padding(.top, Spacing.ml)
                    // Each shelf is its own row of the lazy stack, so only
                    // the shelves on screen are drawn.
                    let shelves = BibleLibrary.shelves(for: translation).filter { $0.isOldTestament != showsNew }
                    ForEach(shelves) { shelf in
                        BookcaseShelf(shelf: shelf, translation: translation,
                                      currentBook: state.lastReadBook,
                                      isFirst: shelf.id == shelves.first?.id,
                                      isLast: shelf.id == shelves.last?.id,
                                      onSeeAll: { navigator.path.append(.shelf($0)) },
                                      onPick: { pickedBook = $0 })
                    }
                }
                .padding(.horizontal, Spacing.ml)
                .padding(.bottom, Spacing.xxl + Spacing.l)
            }
            .scrollIndicators(.hidden)
            .statusBarScrim(.dawn)
            .background { AppBackground(style: .dawn) }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                if let id = state.lastReadBook, let book = BibleLibrary.book(id) { showsNew = !book.isOldTestament }
            }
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
}

// MARK: - Continue reading

/// Where reading stopped, with today's verse folded in: a line at the foot
/// when it's in another chapter, a tag on the title when it's in this one.
private struct ContinueReadingCard: View {
    let state: UserState
    /// Today's verse: the place to start before anything is read.
    let today: VerseIndexEntry?
    let onOpen: (String, Int, Int?) -> Void

    private var translation: Translation { state.preferredTranslation }

    private var spot: (book: BibleBook, chapter: Int, verse: Int?, isStart: Bool)? {
        if let id = state.lastReadBook, let book = BibleLibrary.book(id), state.lastReadChapter > 0 {
            return (book, state.lastReadChapter, nil, false)
        }
        if let today, let book = BibleLibrary.book(today.book) {
            return (book, today.chapter, today.verse, true)
        }
        return nil
    }

    var body: some View {
        if let spot {
            let todayChapter = today.map { BibleText.locate(book: $0.book, chapter: $0.chapter, verse: $0.verse, in: translation).chapter }
            let todayHere = !spot.isStart && today?.book == spot.book.id && todayChapter == spot.chapter
            VStack(spacing: 0) {
                main(spot, todayHere: todayHere)
                if let today, !spot.isStart, !todayHere {
                    Rectangle()
                        .fill(Color.theme.separator.opacity(0.45))
                        .frame(height: 1)
                    Button { onOpen(today.book, today.chapter, today.verse) } label: {
                        HStack(spacing: Spacing.sm) {
                            RibbonShape()
                                .fill(Color.theme.accent)
                                .frame(width: 9, height: 15)
                            Text("Today's verse")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.theme.textPrimary)
                            Text(today.reference)
                                .font(.subheadline)
                                .foregroundStyle(Color.theme.textSecondary)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color.theme.textSecondary)
                        }
                        .padding(.horizontal, Spacing.m)
                        .frame(minHeight: 48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Today's verse in context, \(today.reference)")
                }
            }
            .background(Color.theme.card, in: RoundedRectangle(cornerRadius: Radius.card + 2, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: Radius.card + 2, style: .continuous))
            .shadow(color: Color.theme.cardShadow.opacity(0.1), radius: 12, y: 6)
        }
    }

    private func main(_ spot: (book: BibleBook, chapter: Int, verse: Int?, isStart: Bool), todayHere: Bool) -> some View {
        let verses = BibleText.verses(of: spot.book.id, chapter: spot.chapter, in: translation)
        let verse = spot.isStart ? BibleText.locate(book: spot.book.id, chapter: spot.chapter, verse: spot.verse ?? 1, in: translation).verse
                                 : min(max(state.lastReadVerse, 1), max(verses.count, 1))
        let quote = verse <= verses.count ? verses[verse - 1] : ""
        let count = max(spot.book.chapterCount(in: translation), 1)
        let read = min(state.readCount(of: spot.book.id), count)
        let percent = Int((Double(read) / Double(count) * 100).rounded())
        return Button { onOpen(spot.book.id, spot.chapter, spot.verse) } label: {
            HStack(alignment: .center, spacing: Spacing.m) {
                ShelfSpine(book: spot.book, chapterCount: count, compact: true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(spot.isStart ? "START WITH TODAY'S VERSE" : "CONTINUE READING")
                        .font(.caption.weight(.bold))
                        .tracking(0.9)
                        .foregroundStyle(Color.theme.accent)
                    HStack(spacing: Spacing.s) {
                        Text(spot.book.title(chapter: spot.chapter))
                            .font(.system(.title2, design: .serif).weight(.semibold))
                            .foregroundStyle(Color.theme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if todayHere {
                            Text("Today's verse")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Color(light: 0x8A5A10, dark: 0xE9C98A))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Color.verseHighlight, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .fixedSize()
                        }
                    }
                    Text(quote)
                        .font(.system(.subheadline, design: .serif))
                        .foregroundStyle(Color.theme.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    if read > 0 {
                        ProgressCapsule(value: Double(read) / Double(count))
                            .frame(height: 4)
                            .padding(.top, Spacing.s)
                        HStack {
                            Text("\(read) of \(count) read")
                            Spacer()
                            Text("\(percent)%")
                        }
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color.theme.textSecondary)
                    } else {
                        Text("Verse \(verse) of \(verses.count)")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(Color.theme.textSecondary)
                            .padding(.top, Spacing.xs)
                    }
                }
                Image(systemName: "play.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.theme.onAccent)
                    .frame(width: 44, height: 44)
                    .background(Color.theme.accent, in: Circle())
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 14)
            .padding(.leading, 14)
            .padding(.trailing, Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("\(spot.isStart ? "Start with today's verse" : "Continue reading"), \(spot.book.title(chapter: spot.chapter))\(todayHere ? ", has today's verse" : ""), \(read > 0 ? "\(read) of \(count) chapters read" : "verse \(verse) of \(verses.count)")")
    }
}

private struct ProgressCapsule: View {
    let value: Double

    var body: some View {
        Capsule()
            .fill(Color.theme.separator.opacity(0.5))
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule().fill(Color.theme.accent)
                        .frame(width: max(4, proxy.size.width * min(max(value, 0), 1)))
                }
            }
    }
}

// MARK: - Shelves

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
