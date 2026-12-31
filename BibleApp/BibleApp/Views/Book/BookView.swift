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
                        .padding(.top, Spacing.l)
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
                            // The old shelves go at once and the new ones
                            // slide in from the tab's side, so the two sets
                            // never fade over each other.
                            .transition(.asymmetric(insertion: .opacity.combined(with: .offset(x: showsNew ? 36 : -36)),
                                                    removal: .identity))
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

/// Where reading stopped: the book standing on a wooden ledge with the
/// chapter beside it, right on the background. Today's verse is folded in:
/// a line under the ledge when it's in another chapter, a tag on the title
/// when it's in this one.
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
                WoodLedge()
                if let today, !spot.isStart, !todayHere {
                    Button { onOpen(today.book, today.chapter, today.verse) } label: {
                        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                            RibbonShape()
                                .fill(Color(red: 0.788, green: 0.647, blue: 0.357))
                                .frame(width: 7, height: 12)
                            Text("TODAY'S VERSE")
                                .font(.caption.weight(.bold))
                                .tracking(0.9)
                                .foregroundStyle(Color.theme.textSecondary)
                            Text(today.reference)
                                .font(.system(.callout, design: .serif).weight(.semibold))
                                .foregroundStyle(Color.theme.textPrimary)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.theme.textSecondary.opacity(0.7))
                        }
                        .padding(.horizontal, Spacing.m)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, Spacing.xs)
                    .accessibilityLabel("Today's verse in context, \(today.reference)")
                    // Closes the reading corner off from the bookcase below.
                    Rectangle()
                        .fill(Color.theme.separator.opacity(0.6))
                        .frame(height: 1)
                        .padding(.horizontal, Spacing.m)
                }
            }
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
            HStack(alignment: .bottom, spacing: Spacing.m) {
                ShelfSpine(book: spot.book, chapterCount: count)
                VStack(alignment: .leading, spacing: 3) {
                    Text(spot.isStart ? "START WITH TODAY'S VERSE" : "CONTINUE READING")
                        .font(.caption.weight(.bold))
                        .tracking(0.9)
                        .foregroundStyle(Color.theme.accent)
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
                            .padding(.bottom, 2)
                    }
                    Text(quote)
                        .font(.system(.callout, design: .serif))
                        .foregroundStyle(Color.theme.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 5) {
                            if read > 0 {
                                ProgressCapsule(value: Double(read) / Double(count))
                                    .frame(width: 120, height: 4)
                                Text("\(read) of \(count) read · \(percent)%")
                            } else {
                                Text("Verse \(verse) of \(verses.count)")
                            }
                        }
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color.theme.textSecondary)
                        Spacer(minLength: 0)
                        Image(systemName: "play.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Color.theme.onAccent)
                            .frame(width: 48, height: 48)
                            .background(Color.theme.accent, in: Circle())
                            .shadow(color: Color.theme.accent.opacity(0.3), radius: 6, y: 3)
                            .accessibilityHidden(true)
                    }
                    .padding(.top, Spacing.s)
                }
                .padding(.bottom, Spacing.sm)
            }
            .padding(.horizontal, Spacing.m)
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

/// Every book of one shelf as a list: a small spine, the name, what the
/// book is about and how much of it is read.
private struct ShelfGridView: View {
    let shelfID: String
    let state: UserState
    let onPick: (BibleBook) -> Void

    private var translation: Translation { state.preferredTranslation }

    private var shelf: BibleShelf? {
        BibleLibrary.shelves(for: translation).first { $0.id == shelfID }
    }

    var body: some View {
        ScrollView {
            if let shelf {
                VStack(alignment: .leading, spacing: 0) {
                    Text(shelf.title)
                        .font(.screenTitle)
                        .foregroundStyle(Color.theme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text("\(shelf.books.count) books")
                        .font(.subheadline)
                        .foregroundStyle(Color.theme.textSecondary)
                        .padding(.top, 2)
                        .padding(.bottom, Spacing.ml)
                    LazyVStack(spacing: 0) {
                        BookList(books: shelf.books, state: state, onPick: onPick)
                    }
                }
                .padding(.horizontal, Spacing.ml)
                .padding(.bottom, Spacing.xxl + Spacing.l)
            }
        }
        .scrollIndicators(.hidden)
        .background { AppBackground(style: .dawn) }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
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
        let old = results.filter(\.isOldTestament)
        let new = results.filter { !$0.isOldTestament }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                section("Old Testament", old)
                section("New Testament", new)
            }
            .padding(.horizontal, Spacing.ml)
            .padding(.bottom, Spacing.xxl + Spacing.l)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .background { AppBackground(style: .dawn) }
        .overlay {
            if results.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .navigationTitle("Books")
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search books")
    }

    @ViewBuilder
    private func section(_ title: String, _ books: [BibleBook]) -> some View {
        if !books.isEmpty {
            Text(title.uppercased())
                .font(.caption.weight(.bold))
                .tracking(0.9)
                .foregroundStyle(Color.theme.textSecondary)
                .padding(.leading, Spacing.xs)
                .padding(.top, Spacing.m)
                .padding(.bottom, Spacing.s)
                .accessibilityAddTraits(.isHeader)
            BookList(books: books, state: state, onPick: onPick)
                .padding(.bottom, Spacing.s)
        }
    }
}

/// Books in one rounded card, one row each: a small spine, the name, what
/// the book is about and how much of it is read.
private struct BookList: View {
    let books: [BibleBook]
    let state: UserState
    let onPick: (BibleBook) -> Void

    private var translation: Translation { state.preferredTranslation }

    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(books) { book in
                row(book)
                if book.id != books.last?.id {
                    Rectangle()
                        .fill(Color.theme.separator.opacity(0.45))
                        .frame(height: 1)
                        .padding(.leading, 74)
                }
            }
        }
        .background(Color.theme.card, in: RoundedRectangle(cornerRadius: Radius.card + 2, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: Radius.card + 2, style: .continuous))
        .shadow(color: Color.theme.cardShadow.opacity(0.08), radius: 12, y: 6)
    }

    private func row(_ book: BibleBook) -> some View {
        let count = book.chapterCount(in: translation)
        let read = min(state.readCount(of: book.id), count)
        return Button { onPick(book) } label: {
            HStack(spacing: Spacing.m) {
                // A shelf spine at half size, in a slot of fixed width so
                // the names line up whatever the book's thickness.
                ShelfSpine(book: book, chapterCount: count, isCurrent: state.lastReadBook == book.id)
                    .scaleEffect(0.5, anchor: .center)
                    .frame(width: 44, height: 92)
                VStack(alignment: .leading, spacing: 2) {
                    Text(book.name)
                        .font(.system(.title3, design: .serif).weight(.semibold))
                        .foregroundStyle(Color.theme.textPrimary)
                    Text(book.blurb)
                        .font(.footnote)
                        .foregroundStyle(Color.theme.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    HStack(spacing: 0) {
                        Text("\(count) chapters")
                            .foregroundStyle(Color.theme.textSecondary)
                        if read > 0 {
                            Text(" · \(read) read")
                                .foregroundStyle(Color.theme.accent)
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.top, 2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.theme.textSecondary.opacity(0.7))
            }
            .padding(.vertical, Spacing.sm)
            .padding(.leading, Spacing.m)
            .padding(.trailing, Spacing.m)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows the chapters")
    }
}
