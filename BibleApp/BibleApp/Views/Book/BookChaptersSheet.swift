import SwiftUI
import BibleFeedKit

/// A book's chapters. The top takes the book's cover color with the cover,
/// what's read and Continue; below, a strip of chapter numbers jumps the
/// list, where each chapter shows its opening line.
struct BookChaptersSheet: View {
    let book: BibleBook
    let state: UserState
    var currentChapter: Int?
    var todayChapter: Int?
    /// Shows the translation menu, for the sheet opened from the reader.
    var showsTranslation = false
    let onPick: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    /// The chapter the strip and list are scrolled to.
    @State private var focused: Int?

    private var translation: Translation { state.preferredTranslation }
    private var count: Int { book.chapterCount(in: translation) }
    private var readCount: Int { state.readCount(of: book.id) }
    private var shelfColor: UInt32 { BibleLibrary.shelf(containing: book.id)?.color ?? 0x7E2F2B }
    private var cover: Color { BibleLibrary.coverColor(for: book.id) }
    private let cream = Color(red: 0.984, green: 0.953, blue: 0.894)

    var body: some View {
        VStack(spacing: 0) {
            hero
            chapters
                .background {
                    // The paper runs to the sheet's bottom edge, under the
                    // home indicator, so no cover color shows below the list.
                    UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26, style: .continuous)
                        .fill(Color.theme.background)
                        .ignoresSafeArea(edges: .bottom)
                }
        }
        .background(alignment: .top) {
            LinearGradient(colors: [Color(rgb: shelfColor, shade: 0.08), cover, Color(rgb: shelfColor, shade: -0.14)],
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
        .onAppear { focused = currentChapter ?? todayChapter ?? 1 }
    }

    // MARK: - Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .center, spacing: Spacing.m) {
                BookSpine(book: book, chapterCount: count,
                          progress: Double(readCount) / Double(max(count, 1)),
                          isCurrent: currentChapter != nil,
                          width: 64, height: 92)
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
                    Text(book.blurb)
                        .font(.footnote)
                        .foregroundStyle(cream.opacity(0.82))
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                if showsTranslation { translationMenu }
            }
            stats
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

    private var stats: some View {
        let percent = Int((Double(readCount) / Double(max(count, 1)) * 100).rounded())
        return HStack(spacing: Spacing.ml) {
            stat("\(readCount)", "read")
            stat("\(max(count - readCount, 0))", "to go")
            stat("\(percent)%", "done")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(readCount) of \(count) chapters read, \(percent) percent")
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(.system(.title3, design: .serif).weight(.semibold))
                .monospacedDigit()
            Text(label)
                .font(.caption.weight(.semibold))
                .opacity(0.8)
        }
        .foregroundStyle(cream)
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

    private var chapters: some View {
        let openings = BibleText.chapters(of: book.id, in: translation).map { BibleText.openingLine(of: $0) }
        return ScrollViewReader { proxy in
            VStack(spacing: 0) {
                numberStrip(proxy: proxy)
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(1...max(count, 1), id: \.self) { chapter in
                            row(chapter, opening: chapter <= openings.count ? openings[chapter - 1] : "")
                                .id(chapter)
                            if chapter < count {
                                Rectangle()
                                    .fill(Color.theme.separator.opacity(0.45))
                                    .frame(height: 1)
                                    .padding(.leading, 66)
                            }
                        }
                    }
                    .background(Color.theme.card, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                    .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                    .padding(.horizontal, Spacing.m)
                    .padding(.bottom, Spacing.xl)
                }
                .scrollIndicators(.hidden)
            }
            .onAppear {
                let focus = currentChapter ?? todayChapter ?? 1
                if focus > 2 {
                    proxy.scrollTo(focus, anchor: UnitPoint(x: 0.5, y: 0.2))
                    proxy.scrollTo("strip-\(focus)", anchor: .center)
                }
            }
        }
    }

    /// Chapter numbers in a row: tapping one scrolls the list to it.
    private func numberStrip(proxy: ScrollViewProxy) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 6) {
                ForEach(1...max(count, 1), id: \.self) { chapter in
                    let isOn = chapter == focused
                    Button {
                        focused = chapter
                        withAnimation(.smooth) {
                            proxy.scrollTo(chapter, anchor: .top)
                            proxy.scrollTo("strip-\(chapter)", anchor: .center)
                        }
                    } label: {
                        Text("\(chapter)")
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(isOn ? Color.theme.onAccent : Color.theme.textSecondary)
                            .frame(minWidth: 44, minHeight: 44)
                            .padding(.horizontal, chapter > 99 ? 4 : 0)
                            .background(isOn ? Color.theme.accent : Color.theme.card, in: Capsule())
                            .shadow(color: Color.theme.cardShadow.opacity(isOn ? 0 : 0.05), radius: 2, y: 1)
                    }
                    .buttonStyle(.plain)
                    .id("strip-\(chapter)")
                    .accessibilityLabel("Go to chapter \(chapter)")
                }
            }
            .padding(.horizontal, Spacing.m)
            .padding(.vertical, Spacing.sm)
        }
        .scrollIndicators(.hidden)
        // A horizontal scroll view grows to fill the height it's offered;
        // hold it to one row so the list gets the rest.
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, Spacing.xs)
    }

    private func row(_ chapter: Int, opening: String) -> some View {
        let isCurrent = chapter == currentChapter
        let isRead = state.isRead(book: book.id, chapter: chapter)
        let isToday = chapter == todayChapter
        return Button {
            onPick(chapter)
            dismiss()
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                Text("\(chapter)")
                    .font(.system(size: chapter > 99 ? 20 : 24, weight: .semibold, design: .serif))
                    .monospacedDigit()
                    .foregroundStyle(isCurrent || isRead ? Color.theme.accent : Color.theme.textPrimary)
                    .frame(width: 42, alignment: .leading)
                Text(opening)
                    .font(.system(.callout, design: .serif))
                    .foregroundStyle(Color.theme.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isToday {
                    Text("Today")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Color.theme.accent)
                } else if isRead {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.theme.accent.opacity(0.7))
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, Spacing.m)
            .padding(.vertical, 14)
            .background(isCurrent || isToday ? Color.theme.accentSoft.opacity(0.55) : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Chapter \(chapter)")
        .accessibilityValue([isCurrent ? "Reading now" : nil, isRead ? "Read" : nil,
                             isToday ? "Has today's verse" : nil].compactMap { $0 }.joined(separator: ", "))
        .accessibilityHint(opening)
    }
}
