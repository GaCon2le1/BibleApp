import SwiftUI
import BibleFeedKit

/// A book's chapters. The top takes the book's cover color, with progress
/// and Continue; below, each chapter is a row with its opening line, grouped
/// into the Psalms' five books or runs of ten.
struct BookChaptersSheet: View {
    let book: BibleBook
    let state: UserState
    var currentChapter: Int?
    var todayChapter: Int?
    /// Shows the translation menu, for the sheet opened from the reader.
    var showsTranslation = false
    let onPick: (Int) -> Void

    @Environment(\.dismiss) private var dismiss

    private var translation: Translation { state.preferredTranslation }
    private var count: Int { book.chapterCount(in: translation) }
    private var readCount: Int { state.readCount(of: book.id) }
    private var cover: Color { BibleLibrary.coverColor(for: book.id) }
    private let cream = Color(red: 0.984, green: 0.953, blue: 0.894)

    var body: some View {
        VStack(spacing: 0) {
            hero
            chapterList
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26, style: .continuous))
                .background {
                    // The paper runs to the sheet's bottom edge, under the
                    // home indicator, so no cover color shows below the list.
                    UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26, style: .continuous)
                        .fill(Color.theme.background)
                        .ignoresSafeArea(edges: .bottom)
                }
        }
        .background(alignment: .top) {
            LinearGradient(colors: [Color(rgb: BibleLibrary.shelf(containing: book.id)?.color ?? 0x7E2F2B, shade: 0.08), cover,
                                    Color(rgb: BibleLibrary.shelf(containing: book.id)?.color ?? 0x7E2F2B, shade: -0.14)],
                           startPoint: .top, endPoint: .bottom)
                .overlay {
                    RadialGradient(colors: [Color(red: 1, green: 0.86, blue: 0.67).opacity(0.22), .clear],
                                   center: UnitPoint(x: 0.88, y: 0), startRadius: 0, endRadius: 240)
                }
                .ignoresSafeArea()
        }
        .presentationDetents([.fraction(0.72), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.theme.background)
    }

    // MARK: - Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .center, spacing: Spacing.m) {
                BookSpine(book: book, chapterCount: count,
                          progress: Double(readCount) / Double(max(count, 1)),
                          isCurrent: currentChapter != nil,
                          width: 60, height: 86)
                    .shadow(color: .black.opacity(0.3), radius: 10, y: 8)
                VStack(alignment: .leading, spacing: 3) {
                    Text((BibleLibrary.shelf(containing: book.id)?.title ?? "").uppercased())
                        .font(.caption.weight(.bold))
                        .tracking(0.9)
                        .foregroundStyle(Color.coverGold)
                    Text(book.name)
                        .font(.system(.title, design: .serif).weight(.semibold))
                        .foregroundStyle(cream)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(progressLine)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(cream.opacity(0.8))
                        .monospacedDigit()
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                if showsTranslation { translationMenu }
            }
            if let start = startChapter {
                Button {
                    onPick(start.chapter)
                    dismiss()
                } label: {
                    HStack(spacing: 6) {
                        Text(start.title)
                            .font(.headline)
                            .foregroundStyle(cover)
                        if let detail = start.detail {
                            Text(detail)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(cover.opacity(0.7))
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(cream, in: Capsule())
                    .shadow(color: .black.opacity(0.18), radius: 8, y: 5)
                }
                .buttonStyle(PressableStyle())
            }
        }
        .padding(.horizontal, Spacing.ml)
        .padding(.top, Spacing.l + Spacing.xs)
        .padding(.bottom, Spacing.ml)
    }

    private var progressLine: String {
        let percent = Int((Double(readCount) / Double(max(count, 1)) * 100).rounded())
        return readCount == 0 ? "\(count) chapters · \(book.blurb)" : "\(readCount) of \(count) read · \(percent)%"
    }

    private var startChapter: (chapter: Int, title: String, detail: String?)? {
        if let currentChapter {
            let verse = state.lastReadBook == book.id && state.lastReadChapter == currentChapter && state.lastReadVerse > 1
                ? "· verse \(state.lastReadVerse)" : nil
            return (currentChapter, "Continue at \(currentChapter)", verse)
        }
        if let todayChapter { return (todayChapter, "Read chapter \(todayChapter)", "· today's verse") }
        if readCount == 0 { return (1, "Start at chapter 1", nil) }
        return nil
    }

    private var translationMenu: some View {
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
            .foregroundStyle(cream)
            .padding(.horizontal, Spacing.sm)
            .frame(height: 34)
            .background(.white.opacity(0.16), in: Capsule())
            .frame(minHeight: 44)
            .contentShape(Capsule())
        }
        .accessibilityLabel("Translation, \(translation.displayName)")
    }

    // MARK: - Chapters

    private var chapterList: some View {
        let openings = BibleText.chapters(of: book.id, in: translation).map { BibleText.openingLine(of: $0) }
        let focus = currentChapter ?? todayChapter
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                    ForEach(sections, id: \.range.lowerBound) { section in
                        Section {
                            VStack(spacing: 0) {
                                ForEach(Array(section.range), id: \.self) { chapter in
                                    row(chapter, opening: chapter <= openings.count ? openings[chapter - 1] : "")
                                        .id(chapter)
                                    if chapter != section.range.upperBound {
                                        Rectangle()
                                            .fill(Color.theme.separator.opacity(0.45))
                                            .frame(height: 1)
                                            .padding(.leading, 70)
                                    }
                                }
                            }
                            .background(Color.theme.card, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                            .padding(.bottom, Spacing.m)
                        } header: {
                            if let title = section.title {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(title.uppercased())
                                        .font(.caption.weight(.bold))
                                        .tracking(0.9)
                                        .foregroundStyle(Color.theme.textSecondary)
                                    Spacer()
                                    Text("\(section.range.lowerBound) – \(section.range.upperBound)")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(Color.theme.textSecondary)
                                        .monospacedDigit()
                                }
                                .padding(.horizontal, Spacing.xs)
                                .padding(.vertical, Spacing.s)
                                .frame(maxWidth: .infinity)
                                .background(Color.theme.background)
                            }
                        }
                    }
                }
                .padding(.horizontal, Spacing.m)
                .padding(.top, Spacing.m)
                .padding(.bottom, Spacing.xl)
            }
            .scrollIndicators(.hidden)
            .onAppear {
                if let focus, focus > 3 { proxy.scrollTo(focus, anchor: UnitPoint(x: 0.5, y: 0.3)) }
            }
        }
    }

    private func row(_ chapter: Int, opening: String) -> some View {
        let isCurrent = chapter == currentChapter
        let isRead = state.isRead(book: book.id, chapter: chapter)
        let isToday = chapter == todayChapter
        return Button {
            onPick(chapter)
            dismiss()
        } label: {
            HStack(alignment: .center, spacing: Spacing.sm) {
                Text("\(chapter)")
                    .font(.system(size: chapter > 99 ? 17 : 20, weight: .semibold, design: .serif))
                    .monospacedDigit()
                    .foregroundStyle(isCurrent ? Color.theme.onAccent : (isRead ? Color.theme.accent : Color.theme.textPrimary))
                    .frame(width: 42, height: 42)
                    .background {
                        if isCurrent { Circle().fill(Color.theme.accent) }
                    }
                Text(opening)
                    .font(.system(.subheadline, design: .serif))
                    .foregroundStyle(isCurrent ? Color.theme.textPrimary : Color.theme.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isToday {
                    Text("Today")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color(red: 0.55, green: 0.38, blue: 0.05))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.verseHighlight, in: Capsule())
                } else if isRead {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.theme.accent.opacity(0.7))
                }
            }
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.s)
            .background(isCurrent ? Color.theme.accentSoft.opacity(0.55) : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Chapter \(chapter)")
        .accessibilityValue([isCurrent ? "Reading now" : nil, isRead ? "Read" : nil,
                             isToday ? "Has today's verse" : nil].compactMap { $0 }.joined(separator: ", "))
        .accessibilityHint(opening)
    }

    /// The Psalms keep their five ancient books; other long books group by
    /// ten; short books are one list.
    private var sections: [(title: String?, range: ClosedRange<Int>)] {
        let total = max(count, 1)
        if book.id == "PSA", total >= 150 {
            return [("Book I", 1...41), ("Book II", 42...72), ("Book III", 73...89),
                    ("Book IV", 90...106), ("Book V", 107...150)]
        }
        guard total > 12 else { return [(nil, 1...total)] }
        return stride(from: 1, through: total, by: 10).map { start in
            ("Chapters", start...min(start + 9, total))
        }
    }
}
