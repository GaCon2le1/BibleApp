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
    /// Width of the text column, for setting the opening drop cap.
    @State private var columnWidth: CGFloat = 0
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
                .onGeometryChange(for: CGFloat.self) { $0.size.width - 56 } action: { columnWidth = $0 }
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
        .overlay(alignment: .top) { progressLine }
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

    /// How far into the chapter the reader is, as a hairline under the bar.
    private var progressLine: some View {
        let share = verses.isEmpty ? 0 : min(1, CGFloat(didMarkRead ? verses.count : furthest) / CGFloat(verses.count))
        return GeometryReader { proxy in
            Capsule()
                .fill(Color.theme.accent.opacity(0.7))
                .frame(width: proxy.size.width * share, height: 2)
                .animation(.smooth(duration: 0.35), value: share)
        }
        .frame(height: 2)
        .accessibilityHidden(true)
    }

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

    private var shelfTitle: String? {
        BibleLibrary.shelves(for: translation).first { $0.books.contains { $0.id == bookID } }?.title
    }

    /// The book's own spine beside the chapter name, then a thin gold rule,
    /// so the page opens like the book pulled from the shelf.
    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .bottom, spacing: Spacing.m) {
                if let book {
                    let count = book.chapterCount(in: translation)
                    ShelfSpine(book: book, chapterCount: count)
                        .scaleEffect(0.5)
                        .frame(width: ShelfSpine.spineWidth(chapters: count) * 0.5,
                               height: ShelfSpine.spineHeight(for: book) * 0.5)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    if let shelfTitle {
                        Text(shelfTitle.uppercased())
                            .font(.caption.weight(.bold))
                            .tracking(0.9)
                            .foregroundStyle(Color.theme.accent)
                    }
                    Text(book?.name ?? "")
                        .font(.system(.body, design: .serif))
                        .foregroundStyle(Color.theme.textSecondary)
                    Text(bookID == "PSA" ? "Psalm \(chapter)" : "Chapter \(chapter)")
                        .font(.system(size: 34, weight: .semibold, design: .serif))
                        .foregroundStyle(Color.theme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            GoldRule()
                .padding(.top, Spacing.m)
        }
        .padding(.top, Spacing.m)
        .padding(.bottom, Spacing.ml)
    }

    @ViewBuilder
    private func paragraph(_ range: Range<Int>) -> some View {
        if range.lowerBound == 0, columnWidth > 0, let first = verses.first, first.count > 1,
           first.first?.isLetter == true {
            dropCapParagraph(range, first: first)
        } else {
            plainParagraph(range)
        }
    }

    private func plainParagraph(_ range: Range<Int>) -> some View {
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

    /// The chapter's first paragraph as in a printed Bible: a red initial two
    /// lines tall, the words beside it measured to fill exactly those lines,
    /// the rest running on full width below.
    private func dropCapParagraph(_ range: Range<Int>, first: String) -> some View {
        let body = UIFont.serif(size: fontSize)
        let spacing = fontSize * 0.42
        let pitch = body.lineHeight + spacing
        let capSize = (pitch + body.capHeight) / UIFont.serif(size: 100, weight: .semibold).capHeight * 100
        let capFont = UIFont.serif(size: capSize, weight: .semibold)
        let initial = String(first.prefix(1))
        let capWidth = ceil((initial as NSString).size(withAttributes: [.font: capFont]).width)
        let gap: CGFloat = 6
        let rest = String(first.dropFirst())
        let split = DropCap.split(rest, width: columnWidth - capWidth - gap, font: body, spacing: spacing, lines: 2)
        // Top of the initial's capital level with the first line's capitals.
        let lift = (capFont.ascender - capFont.capHeight) - (body.ascender - body.capHeight)
        return VStack(alignment: .leading, spacing: spacing) {
            HStack(alignment: .top, spacing: gap) {
                Text(initial)
                    .font(.system(size: capSize, weight: .semibold, design: .serif))
                    .foregroundStyle(Color.theme.accent)
                    .fixedSize()
                    .frame(width: capWidth, height: pitch * 2 - spacing, alignment: .topLeading)
                    .offset(y: -lift)
                    .accessibilityHidden(true)
                Text(styled(split.head, verse: 1))
                    .font(.system(size: fontSize, design: .serif))
                    .lineSpacing(spacing)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !split.tail.isEmpty || range.count > 1 {
                Text(attributed(range, firstVerseText: split.tail))
                    .font(.system(size: fontSize, design: .serif))
                    .lineSpacing(spacing)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .foregroundStyle(Color.theme.textPrimary)
        .tint(Color.theme.textPrimary)
        .overlay(alignment: .topLeading) {
            if highlight == 1 {
                RibbonShape()
                    .fill(Color.theme.accent)
                    .frame(width: 5, height: 22)
                    .offset(x: -15, y: 4)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(range.map { verses[$0] }.joined(separator: " "))
    }

    private func styled(_ string: String, verse number: Int) -> AttributedString {
        var text = AttributedString(string)
        text.link = URL(string: "verse://\(number)")
        if number == selected {
            text.backgroundColor = Color.theme.accentSoft
        } else if number == highlight {
            text.backgroundColor = .verseHighlight
        }
        return text
    }

    /// `firstVerseText` replaces verse 1 and drops its number, for the rest
    /// of a paragraph that opens with a drop cap.
    private func attributed(_ range: Range<Int>, firstVerseText: String? = nil) -> AttributedString {
        var result = AttributedString()
        for index in range {
            let number = index + 1
            var label = AttributedString("\(number)\u{2009}")
            label.font = .system(size: fontSize * 0.58, weight: .bold)
            label.foregroundColor = Color.theme.accent
            label.baselineOffset = fontSize * 0.34
            if index == 0, let firstVerseText {
                // Verse 1 already ended beside the drop cap: start on verse 2.
                if firstVerseText.isEmpty { continue }
                result += styled(firstVerseText, verse: number)
            } else {
                result += label
                result += styled(verses[index], verse: number)
            }
            if index + 1 < range.upperBound { result += AttributedString(" ") }
        }
        return result
    }

    /// The chapter closes like a book's section: an ornament, a line saying
    /// it's read, then the next chapter standing on a ledge as on the Bible tab.
    private var footer: some View {
        VStack(spacing: 0) {
            Color.clear
                .frame(height: 1)
                .onAppear {
                    guard !verses.isEmpty, !didMarkRead else { return }
                    didMarkRead = true
                    state.markRead(book: bookID, chapter: chapter)
                }
            Text("\u{2766}")
                .font(.system(size: 22, design: .serif))
                .foregroundStyle(Color.gold)
                .accessibilityHidden(true)
            (Text("You've read ") + Text(book?.title(chapter: chapter) ?? "").foregroundColor(Color.theme.textPrimary))
                .font(.system(.body, design: .serif))
                .foregroundStyle(Color.theme.textSecondary)
                .padding(.top, Spacing.xs)
                .padding(.bottom, Spacing.l)
            if let next = nextChapter, let nextBook = BibleLibrary.book(next.book) {
                Button { go(to: next.book, chapter: next.chapter) } label: {
                    upNext(nextBook, chapter: next.chapter, title: next.title)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Up next, \(next.title)")
                WoodLedge()
            }
            HStack {
                if let previous = previousChapter {
                    Button { go(to: previous.book, chapter: previous.chapter) } label: {
                        Label(previous.title, systemImage: "chevron.left")
                            .labelStyle(TightLabelStyle())
                    }
                    .accessibilityLabel("Previous chapter, \(previous.title)")
                }
                Spacer(minLength: 0)
                Button("All chapters") { isChapterSheetPresented = true }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.theme.textSecondary)
            .buttonStyle(.plain)
            .frame(minHeight: 44)
            .padding(.horizontal, Spacing.xs)
            .padding(.top, Spacing.sm)
        }
        .padding(.top, Spacing.l)
    }

    private func upNext(_ next: BibleBook, chapter: Int, title: String) -> some View {
        let opening = BibleText.verses(of: next.id, chapter: chapter, in: translation).first ?? ""
        return HStack(alignment: .bottom, spacing: Spacing.m) {
            ShelfSpine(book: next, chapterCount: next.chapterCount(in: translation))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("UP NEXT")
                    .font(.caption.weight(.bold))
                    .tracking(0.9)
                    .foregroundStyle(Color.theme.accent)
                Text(title)
                    .font(.system(.title2, design: .serif).weight(.semibold))
                    .foregroundStyle(Color.theme.textPrimary)
                Text(opening)
                    .font(.system(.callout, design: .serif))
                    .foregroundStyle(Color.theme.textSecondary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                HStack {
                    Spacer(minLength: 0)
                    Image(systemName: "play.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Color.theme.onAccent)
                        .frame(width: 48, height: 48)
                        .background(Color.theme.accent, in: Circle())
                        .shadow(color: Color.theme.accent.opacity(0.3), radius: 6, y: 3)
                }
                .padding(.top, Spacing.s)
            }
            .padding(.bottom, Spacing.sm)
        }
        .padding(.horizontal, Spacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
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
        Track.chapterOpen(book: bookID, chapter: chapter)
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

enum DropCap {
    /// Splits `text` where `lines` lines of `width` are full, at a word break.
    static func split(_ text: String, width: CGFloat, font: UIFont, spacing: CGFloat, lines: Int)
        -> (head: String, tail: String) {
        guard width > 40 else { return ("", text) }
        let style = NSMutableParagraphStyle()
        style.lineSpacing = spacing
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .paragraphStyle: style]
        let limit = font.lineHeight * CGFloat(lines) + spacing * CGFloat(lines - 1) + 1
        func fits(_ candidate: String) -> Bool {
            let box = (candidate as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                                           options: [.usesLineFragmentOrigin], attributes: attributes, context: nil)
            return ceil(box.height) <= limit
        }
        if fits(text) { return (text, "") }
        let words = text.split(separator: " ", omittingEmptySubsequences: false)
        var low = 1, high = words.count - 1, best = 1
        while low <= high {
            let mid = (low + high) / 2
            if fits(words[..<mid].joined(separator: " ")) { best = mid; low = mid + 1 } else { high = mid - 1 }
        }
        return (words[..<best].joined(separator: " "), words[best...].joined(separator: " "))
    }
}

extension UIFont {
    static func serif(size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.serif) else { return base }
        return UIFont(descriptor: descriptor, size: size)
    }
}

/// A thin gold rule with a diamond in the middle.
private struct GoldRule: View {
    var body: some View {
        HStack(spacing: Spacing.s) {
            line(.leading)
            Image(systemName: "diamond.fill")
                .font(.system(size: 6))
                .foregroundStyle(Color.gold)
            line(.trailing)
        }
        .accessibilityHidden(true)
    }

    private func line(_ fade: UnitPoint) -> some View {
        LinearGradient(colors: [Color.gold.opacity(0), Color.gold.opacity(0.7)],
                       startPoint: fade, endPoint: fade == .leading ? .trailing : .leading)
            .frame(height: 1)
    }
}

private struct TightLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon.font(.caption.weight(.bold))
            configuration.title
        }
    }
}

extension Color {
    /// The foil gold of the spines' lettering, for ornaments.
    static let gold = Color(light: 0xB8913F, dark: 0xD9BC7A)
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

    @State private var isSharing = false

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
            barButton("doc.on.doc", label: "Copy") { Track.verseCopy(source: "reader"); onCopy() }
            barButton("square.and.arrow.up", label: "Share") { isSharing = true }
                .sheet(isPresented: $isSharing) {
                    ShareVerseSheet(eyebrow: nil, text: text, reference: reference, translation: translation, source: "reader")
                        .presentationDragIndicator(.visible)
                }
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
