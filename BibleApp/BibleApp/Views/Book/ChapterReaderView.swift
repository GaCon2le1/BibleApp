import SwiftUI
import BibleFeedKit

/// A whole chapter set like a printed page: verses run on in paragraphs with
/// small red numbers. A verse opened from Today is highlighted with a ribbon
/// in the margin; tapping a verse offers copy, share and save.
struct ChapterReaderView: View {
    let store: ContentStore
    let state: UserState

    @State private var bookID: String
    @State private var chapter: Int
    @State private var highlight: Int?
    @State private var selected: Int?
    @State private var isChapterSheetPresented = false
    @State private var didCopy = 0
    /// Furthest verse reached in this chapter; saved when the chapter closes,
    /// so scrolling never writes to the store.
    @State private var furthest = 0
    @State private var didMarkRead = false
    @AppStorage(SettingsKeys.textSize) private var textSize = TextSizeChoice.standard.rawValue

    init(store: ContentStore, state: UserState, book: String, chapter: Int, verse: Int?) {
        self.store = store
        self.state = state
        if let verse {
            let spot = BibleText.locate(book: book, chapter: chapter, verse: verse, in: state.preferredTranslation)
            _chapter = State(initialValue: spot.chapter)
            _highlight = State(initialValue: spot.verse)
        } else {
            _chapter = State(initialValue: chapter)
            _highlight = State(initialValue: nil)
        }
        _bookID = State(initialValue: book)
    }

    private var translation: Translation { state.preferredTranslation }
    private var book: BibleBook? { BibleLibrary.book(bookID) }
    private var verses: [String] { BibleText.verses(of: bookID, chapter: chapter, in: translation) }

    private var fontSize: CGFloat {
        switch TextSizeChoice(rawValue: textSize) ?? .standard {
        case .standard: 19
        case .large: 22
        case .larger: 25
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    header
                        .id("top")
                    ForEach(paragraphs, id: \.lowerBound) { range in
                        paragraph(range)
                            .id(range.lowerBound + 1)
                            .padding(.bottom, Spacing.sm)
                            .onAppear { noteReached(verse: range.lowerBound + 1) }
                    }
                    footer
                }
                .padding(.horizontal, 28)
                .padding(.bottom, Spacing.xxl)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .task(id: "\(bookID).\(chapter).\(translation.rawValue)") {
                openChapter()
                furthest = 0
                didMarkRead = false
                try? await Task.sleep(for: .milliseconds(60))
                if let highlight, let target = paragraphs.first(where: { $0.contains(highlight - 1) }) {
                    withAnimation(.smooth) { proxy.scrollTo(target.lowerBound + 1, anchor: UnitPoint(x: 0, y: 0.2)) }
                } else {
                    proxy.scrollTo("top", anchor: .top)
                }
            }
        }
        .background(Color.theme.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { titlePill }
        }
        .safeAreaInset(edge: .bottom) {
            if let selected, selected <= verses.count {
                VerseActionBar(reference: reference(selected), text: verses[selected - 1],
                               translation: translation.rawValue,
                               canSave: savableID(selected) != nil,
                               isSaved: savableID(selected).map { state.savedSet.contains($0) } ?? false,
                               onCopy: { copy(selected) },
                               onSave: { if let id = savableID(selected) { state.toggleSaved(id) } },
                               onClose: { withAnimation(.snappy) { self.selected = nil } })
                    .padding(.horizontal, Spacing.ml)
                    .padding(.bottom, Spacing.s)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .environment(\.openURL, OpenURLAction { url in
            guard url.scheme == "verse", let number = Int(url.host() ?? url.absoluteString.replacingOccurrences(of: "verse:", with: "")) else {
                return .systemAction
            }
            withAnimation(.snappy) { selected = selected == number ? nil : number }
            return .handled
        })
        .sheet(isPresented: $isChapterSheetPresented) {
            if let book {
                BookChaptersSheet(book: book, state: state, currentChapter: chapter,
                                  showsTranslation: true) { picked in
                    go(to: bookID, chapter: picked)
                }
            }
        }
        .onDisappear { saveFurthest() }
        .sensoryFeedback(.selection, trigger: selected)
        .sensoryFeedback(.success, trigger: didCopy)
    }

    // MARK: - Parts

    private var titlePill: some View {
        Button { isChapterSheetPresented = true } label: {
            HStack(spacing: 6) {
                Text(book?.title(chapter: chapter) ?? "")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.theme.textPrimary)
                Text(translation.rawValue)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.theme.textSecondary)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color.theme.textSecondary)
            }
            .padding(.horizontal, 14)
            .frame(height: 36)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(book?.title(chapter: chapter) ?? ""), \(translation.displayName). Choose a chapter")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text((book?.name ?? "").uppercased())
                .font(.caption.weight(.bold))
                .tracking(0.9)
                .foregroundStyle(Color.theme.accent)
            Text(bookID == "PSA" ? "Psalm \(chapter)" : "Chapter \(chapter)")
                .font(.system(size: 34, weight: .semibold, design: .serif))
                .foregroundStyle(Color.theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.top, Spacing.m)
        .padding(.bottom, Spacing.ml)
    }

    private func paragraph(_ range: Range<Int>) -> some View {
        Text(attributed(range))
            .font(.system(size: fontSize, design: .serif))
            .lineSpacing(fontSize * 0.42)
            .foregroundStyle(Color.theme.textPrimary)
            .tint(Color.theme.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .topLeading) {
                if let highlight, range.contains(highlight - 1) {
                    RibbonShape()
                        .fill(Color.theme.accent)
                        .frame(width: 5, height: 22)
                        .offset(x: -15, y: 4)
                        .accessibilityHidden(true)
                }
            }
    }

    private func attributed(_ range: Range<Int>) -> AttributedString {
        var result = AttributedString()
        for index in range {
            let number = index + 1
            var label = AttributedString("\(number)\u{2009}")
            label.font = .system(size: fontSize * 0.58, weight: .bold)
            label.foregroundColor = Color.theme.accent
            label.baselineOffset = fontSize * 0.34
            var text = AttributedString(verses[index])
            text.link = URL(string: "verse://\(number)")
            if number == selected {
                text.backgroundColor = Color.theme.accentSoft
            } else if number == highlight {
                text.backgroundColor = .verseHighlight
            }
            result += label
            result += text
            if index + 1 < range.upperBound { result += AttributedString(" ") }
        }
        return result
    }

    private var footer: some View {
        VStack(spacing: Spacing.m) {
            Color.clear
                .frame(height: 1)
                .onAppear {
                    guard !verses.isEmpty, !didMarkRead else { return }
                    didMarkRead = true
                    state.markRead(book: bookID, chapter: chapter)
                }
            HStack(spacing: Spacing.sm) {
                if let previous = previousChapter {
                    chapterButton(title: previous.title, systemImage: "chevron.left", leading: true) {
                        go(to: previous.book, chapter: previous.chapter)
                    }
                }
                Spacer(minLength: 0)
                if let next = nextChapter {
                    chapterButton(title: next.title, systemImage: "chevron.right", leading: false) {
                        go(to: next.book, chapter: next.chapter)
                    }
                }
            }
        }
        .padding(.top, Spacing.l)
    }

    private func chapterButton(title: String, systemImage: String, leading: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if leading { Image(systemName: systemImage).font(.footnote.weight(.bold)) }
                Text(title).font(.subheadline.weight(.semibold))
                if !leading { Image(systemName: systemImage).font(.footnote.weight(.bold)) }
            }
            .foregroundStyle(leading ? Color.theme.textPrimary : Color.theme.onAccent)
            .padding(.horizontal, Spacing.m)
            .frame(minHeight: 44)
            .background(leading ? Color.theme.cardButton : Color.theme.accent, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Logic

    /// Verses grouped into paragraphs: a break after a sentence once a
    /// paragraph has four verses, and always by eight.
    private var paragraphs: [Range<Int>] {
        var result: [Range<Int>] = []
        var start = 0
        for index in verses.indices {
            let length = index - start + 1
            let endsSentence = verses[index].last.map { ".?!".contains($0) } ?? false
            if (length >= 4 && endsSentence) || length >= 8 || index == verses.count - 1 {
                result.append(start..<(index + 1))
                start = index + 1
            }
        }
        return result
    }

    private var previousChapter: (book: String, chapter: Int, title: String)? {
        if chapter > 1, let book { return (bookID, chapter - 1, book.title(chapter: chapter - 1)) }
        guard let previous = BibleLibrary.book(before: bookID, in: translation) else { return nil }
        let last = previous.chapterCount(in: translation)
        return (previous.id, last, previous.title(chapter: last))
    }

    private var nextChapter: (book: String, chapter: Int, title: String)? {
        if let book, chapter < book.chapterCount(in: translation) {
            return (bookID, chapter + 1, book.title(chapter: chapter + 1))
        }
        guard let next = BibleLibrary.book(after: bookID, in: translation) else { return nil }
        return (next.id, 1, next.title(chapter: 1))
    }

    private func go(to book: String, chapter: Int) {
        saveFurthest()
        selected = nil
        highlight = nil
        bookID = book
        self.chapter = chapter
    }

    private func openChapter() {
        if state.lastReadBook != bookID || state.lastReadChapter != chapter {
            state.setReadingPosition(book: bookID, chapter: chapter, verse: highlight ?? 1)
        }
    }

    private func noteReached(verse: Int) {
        if verse > furthest { furthest = verse }
    }

    /// Stores the furthest verse reached, for Continue reading.
    private func saveFurthest() {
        guard state.lastReadBook == bookID, state.lastReadChapter == chapter,
              furthest > state.lastReadVerse else { return }
        state.setReadingPosition(book: bookID, chapter: chapter, verse: furthest)
    }

    private func reference(_ verse: Int) -> String {
        "\(book?.title(chapter: chapter) ?? ""):\(verse)"
    }

    /// Saved verses come from the app's verse library, so only those verses
    /// can be saved, and only in the shared numbering (not CPDV's).
    private func savableID(_ verse: Int) -> String? {
        guard translation != .cpdv else { return nil }
        let id = "\(bookID).\(chapter).\(verse)"
        return store.entry(for: id) == nil ? nil : id
    }

    private func copy(_ verse: Int) {
        UIPasteboard.general.string = "\(verses[verse - 1]) — \(reference(verse)) (\(translation.rawValue))"
        didCopy += 1
    }
}

/// The bar under a tapped verse.
private struct VerseActionBar: View {
    let reference: String
    let text: String
    let translation: String
    let canSave: Bool
    let isSaved: Bool
    let onCopy: () -> Void
    let onSave: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Text(reference)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.leading, Spacing.ml)
            Spacer(minLength: Spacing.s)
            if canSave {
                barButton(isSaved ? "heart.fill" : "heart", label: isSaved ? "Saved" : "Save", action: onSave)
            }
            barButton("doc.on.doc", label: "Copy", action: onCopy)
            ShareLink(item: "\(text) — \(reference) (\(translation))") {
                Image(systemName: "square.and.arrow.up")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Share")
            barButton("xmark", label: "Close", action: onClose)
                .padding(.trailing, Spacing.s)
        }
        .foregroundStyle(Color.theme.background)
        .frame(height: 56)
        .background(Color.theme.textPrimary, in: Capsule())
        .shadow(color: Color.theme.cardShadow.opacity(0.25), radius: 12, y: 8)
    }

    private func barButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
