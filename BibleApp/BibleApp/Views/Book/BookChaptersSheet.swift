import SwiftUI
import BibleFeedKit

/// A book's chapters. The top takes the book's cover color with the cover,
/// what's read and Continue. Scrolling folds that top into a slim bar, runs
/// through the grid of chapter numbers, and then opens the grid out into
/// rows with each chapter's opening line. Scrolling back folds it up again.
struct BookChaptersSheet: View {
    let book: BibleBook
    let state: UserState
    var currentChapter: Int?
    var todayChapter: Int?
    /// Shows the translation menu, for the sheet opened from the reader.
    var showsTranslation = false
    let onPick: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var scroll = SheetScroll()
    @State private var heroHeight: CGFloat = 270
    @State private var openings: [String] = []
    @ScaledMetric(relativeTo: .callout) private var rowHeight: CGFloat = 84

    private let compactHeight: CGFloat = 64

    private var translation: Translation { state.preferredTranslation }
    private var count: Int { max(book.chapterCount(in: translation), 1) }
    private var readCount: Int { state.readCount(of: book.id) }
    private var shelfColor: UInt32 { BibleLibrary.shelf(containing: book.id)?.color ?? 0x7E2F2B }
    private var cover: Color { BibleLibrary.coverColor(for: book.id) }
    private let cream = Color(red: 0.984, green: 0.953, blue: 0.894)

    var body: some View {
        GeometryReader { geo in
            let morph = ChapterMorph(count: count, width: geo.size.width,
                                     viewport: max(geo.size.height - compactHeight, 1),
                                     collapse: max(heroHeight - compactHeight, 1), row: rowHeight)
            ZStack(alignment: .top) {
                PaperBackdrop(scroll: scroll, heroHeight: heroHeight, compactHeight: compactHeight)
                chapters(morph)
                    .padding(.top, compactHeight)
                CollapsingHero(scroll: scroll, collapse: morph.collapse, compactHeight: compactHeight,
                               height: $heroHeight) {
                    hero
                } compact: {
                    compactBar
                }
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
        .presentationContentInteraction(.scrolls)
        .presentationBackground(Color.theme.background)
        .onAppear { loadOpenings() }
        .onChange(of: translation) { loadOpenings() }
    }

    private func loadOpenings() {
        openings = BibleText.chapters(of: book.id, in: translation).map { BibleText.openingLine(of: $0) }
    }

    private func open(_ chapter: Int) {
        onPick(chapter)
        dismiss()
    }

    // MARK: - Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .center, spacing: Spacing.m) {
                BookSpine(book: book, chapterCount: count,
                          progress: Double(readCount) / Double(count),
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
                Button { open(start.chapter) } label: {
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

    /// The hero folded down: a small cover, the name and the start button.
    private var compactBar: some View {
        HStack(spacing: Spacing.sm) {
            BookSpine(book: book, width: 28, height: 40)
            Text(book.name)
                .font(.system(.title3, design: .serif).weight(.semibold))
                .foregroundStyle(cream)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            if let start = startChapter {
                Button { open(start.chapter) } label: {
                    Text(start.short)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(cover)
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .background(cream, in: Capsule())
                        .frame(minHeight: 44)
                        .contentShape(Capsule())
                }
                .buttonStyle(PressableStyle())
            }
        }
        .padding(.horizontal, Spacing.ml)
        .padding(.top, Spacing.s)
    }

    private var stats: some View {
        let percent = Int((Double(readCount) / Double(count) * 100).rounded())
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

    private var startChapter: (chapter: Int, title: String, detail: String?, short: String)? {
        if let currentChapter {
            let verse = state.lastReadBook == book.id && state.lastReadChapter == currentChapter && state.lastReadVerse > 1
                ? "· verse \(state.lastReadVerse)" : nil
            return (currentChapter, "Continue at \(currentChapter)", verse, "Continue · \(currentChapter)")
        }
        if let todayChapter { return (todayChapter, "Read chapter \(todayChapter)", "· today's verse", "Read · \(todayChapter)") }
        if readCount == 0 { return (1, "Start at chapter 1", nil, "Start · 1") }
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

    /// Every chapter is drawn from the top of the scroll content and moved
    /// into place by the scroll offset alone, so scrolling never re-renders
    /// the chapters themselves.
    private func chapters(_ morph: ChapterMorph) -> some View {
        ScrollView {
            ZStack(alignment: .topLeading) {
                Color.clear.frame(width: morph.width, height: morph.contentHeight)
                header(morph)
                ForEach(1...count, id: \.self) { chapter in
                    rowLayer(chapter, morph)
                    gridNumber(chapter, morph)
                    listNumber(chapter, morph)
                }
            }
            .onGeometryChange(for: CGFloat.self) { -$0.frame(in: .scrollView).minY } action: { scroll.y = $0 }
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { tap in
                if let chapter = morph.chapter(at: tap.location, scroll: scroll.y) { open(chapter) }
            })
            .accessibilityElement(children: .contain)
            .accessibilityChildren {
                ForEach(1...count, id: \.self) { chapter in
                    Button("Chapter \(chapter)") { open(chapter) }
                        .accessibilityValue(marks(chapter))
                        .accessibilityHint(opening(chapter))
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(ChapterSnap(collapse: morph.collapse, gridTravel: morph.gridTravel, morph: morph.morph))
    }

    private func opening(_ chapter: Int) -> String {
        chapter <= openings.count ? openings[chapter - 1] : ""
    }

    private func marks(_ chapter: Int) -> String {
        [chapter == currentChapter ? "Reading now" : nil,
         state.isRead(book: book.id, chapter: chapter) ? "Read" : nil,
         chapter == todayChapter ? "Has today's verse" : nil].compactMap { $0 }.joined(separator: ", ")
    }

    private func header(_ morph: ChapterMorph) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text("CHAPTERS")
                .font(.caption.weight(.bold))
                .tracking(0.9)
            Spacer()
            Text("1 – \(count)")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
        }
        .foregroundStyle(Color.theme.textSecondary)
        .frame(width: morph.width - 44, height: 20)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .visualEffect { content, proxy in
            let place = morph.place(0, scroll: -proxy.frame(in: .scrollView).minY)
            return content
                .offset(x: 22, y: place.paperTop + 16 - place.gridScroll - proxy.frame(in: .scrollView).minY)
                .opacity(1 - place.morph * 4)
        }
    }

    /// The row's card, opening line and mark: shows as the grid opens out.
    private func rowLayer(_ chapter: Int, _ morph: ChapterMorph) -> some View {
        let isRead = state.isRead(book: book.id, chapter: chapter)
        let shape = UnevenRoundedRectangle(topLeadingRadius: chapter == 1 ? Radius.card : 0,
                                           bottomLeadingRadius: chapter == count ? Radius.card : 0,
                                           bottomTrailingRadius: chapter == count ? Radius.card : 0,
                                           topTrailingRadius: chapter == 1 ? Radius.card : 0,
                                           style: .continuous)
        return HStack(alignment: .top, spacing: Spacing.s) {
            Color.clear.frame(width: 44, height: 1)
            Text(opening(chapter))
                .font(.system(.callout, design: .serif))
                .foregroundStyle(Color.theme.textSecondary)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            if chapter == todayChapter {
                Text("Today")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Color.theme.accent)
            } else if isRead {
                Image(systemName: "checkmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.theme.accent.opacity(0.7))
            }
        }
        .padding(.leading, Spacing.sm)
        .padding(.trailing, 14)
        .padding(.top, 16)
        .frame(width: morph.width - 32, height: morph.row, alignment: .topLeading)
        .background(chapter == currentChapter ? Color.theme.accentSoft.opacity(0.55) : Color.theme.card, in: shape)
        .overlay(alignment: .bottom) {
            if chapter < count {
                Rectangle().fill(Color.theme.separator.opacity(0.45)).frame(height: 1).padding(.leading, 64)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .visualEffect { content, proxy in
            let minY = proxy.frame(in: .scrollView).minY
            let place = morph.place(chapter - 1, scroll: -minY)
            let t = place.t
            return content
                .offset(x: 16 + 16 * (1 - t), y: place.gridY + (place.listY - place.gridY) * t - minY)
                .opacity(min(max((t - 0.3) / 0.6, 0), 1))
        }
    }

    /// The number as the grid shows it, with the read dot, the current
    /// chapter's disc and today's ribbon.
    private func gridNumber(_ chapter: Int, _ morph: ChapterMorph) -> some View {
        let isCurrent = chapter == currentChapter
        let isRead = state.isRead(book: book.id, chapter: chapter)
        return VStack(spacing: 3) {
            Text("\(chapter)")
                .font(.system(size: chapter > 99 ? 19 : 21, design: .serif))
                .monospacedDigit()
                .foregroundStyle(isCurrent ? Color.theme.onAccent
                                 : isRead ? Color.theme.accent : Color.theme.textPrimary)
            Circle()
                .fill(isCurrent ? Color.theme.onAccent.opacity(0.85) : Color.theme.accent.opacity(0.5))
                .frame(width: 5, height: 5)
                .opacity(isRead || isCurrent ? 1 : 0)
        }
        .padding(.top, 4)
        .frame(width: morph.columnWidth, height: 56)
        .background {
            if isCurrent { Circle().fill(Color.theme.accent).frame(width: 48, height: 48) }
        }
        .overlay(alignment: .top) {
            if chapter == todayChapter {
                RibbonShape()
                    .fill(Color(red: 0.914, green: 0.725, blue: 0.286))
                    .frame(width: 7, height: 13)
                    .offset(x: 17, y: 2)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .visualEffect { content, proxy in
            let minY = proxy.frame(in: .scrollView).minY
            let place = morph.place(chapter - 1, scroll: -minY)
            let t = place.t
            let listX = 50 - morph.columnWidth / 2
            return content
                .scaleEffect(1 + 0.14 * t)
                .offset(x: place.gridX + (listX - place.gridX) * t,
                        y: place.gridY + (place.listY - place.gridY) * t - minY)
                .opacity(1 - min(t * 2.2, 1))
        }
    }

    /// The number as the list shows it.
    private func listNumber(_ chapter: Int, _ morph: ChapterMorph) -> some View {
        let tint = chapter == currentChapter || state.isRead(book: book.id, chapter: chapter)
        return Text("\(chapter)")
            .font(.system(size: chapter > 99 ? 20 : 24, weight: .semibold, design: .serif))
            .monospacedDigit()
            .foregroundStyle(tint ? Color.theme.accent : Color.theme.textPrimary)
            .frame(width: 44, height: 30)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .visualEffect { content, proxy in
                let minY = proxy.frame(in: .scrollView).minY
                let place = morph.place(chapter - 1, scroll: -minY)
                let t = place.t
                let gridX = place.gridX + morph.columnWidth / 2 - 22
                return content
                    .scaleEffect(0.875 + 0.125 * t)
                    .offset(x: gridX + (28 - gridX) * t,
                            y: place.gridY + 13 + (place.listY + 12 - place.gridY - 13) * t - minY)
                    .opacity(min(max((t - 0.35) / 0.4, 0), 1))
            }
    }
}

// MARK: - Scroll-driven layout

/// The sheet's scroll offset, read only by the views that follow it.
@Observable
final class SheetScroll {
    var y: CGFloat = 0
}

/// Where each chapter sits for a scroll offset. Scrolling first folds the
/// hero (`collapse`), then runs through the grid when it's taller than the
/// sheet (`gridTravel`), then opens the grid into rows (`morph`), then
/// scrolls the rows. The rows start at the grid row that was on top.
struct ChapterMorph {
    let count: Int
    let width: CGFloat
    let viewport: CGFloat
    let collapse: CGFloat
    let row: CGFloat

    let header: CGFloat = 44
    let cell: CGFloat = 60
    let morph: CGFloat = 240
    let listTop: CGFloat = 12

    var columnWidth: CGFloat { (width - 16) / 6 }
    private var rows: Int { (count + 5) / 6 }
    private var gridHeight: CGFloat { header + CGFloat(rows) * cell + 24 }
    var gridTravel: CGFloat { max(0, gridHeight - viewport) }
    private var firstRow: Int { gridTravel > 0 ? max(0, Int(((gridTravel - header) / cell).rounded())) : 0 }
    private var listShift: CGFloat { CGFloat(firstRow * 6) * row }
    var contentHeight: CGFloat {
        collapse + gridTravel + morph + max(viewport, listTop + CGFloat(count) * row + 40 - listShift)
    }

    struct Place {
        var paperTop: CGFloat
        var gridScroll: CGFloat
        var morph: CGFloat
        var t: CGFloat
        var gridX: CGFloat
        var gridY: CGFloat
        var listY: CGFloat
    }

    /// `index` from 0; `scroll` is the content offset. Y values are from the
    /// top of the scroll view.
    func place(_ index: Int, scroll s: CGFloat) -> Place {
        let paperTop = max(0, collapse - s)
        let grid = min(max(s - collapse, 0), gridTravel)
        let m = min(max((s - collapse - gridTravel) / morph, 0), 1)
        let listScroll = max(0, s - collapse - gridTravel - morph)
        let r = index / 6, c = index % 6
        let lag = CGFloat(max(0, r - firstRow)) * 0.07
        let raw = min(max(m * 1.5 - lag, 0), 1)
        let t = 1 - pow(1 - raw, 3)
        return Place(paperTop: paperTop, gridScroll: grid, morph: m, t: t,
                     gridX: 8 + CGFloat(c) * columnWidth,
                     gridY: paperTop + header + CGFloat(r) * cell - grid,
                     listY: paperTop + listTop + CGFloat(index) * row - listShift - listScroll)
    }

    /// The chapter under a tap, given in scroll-content coordinates.
    func chapter(at point: CGPoint, scroll s: CGFloat) -> Int? {
        let y = point.y - s
        for index in 0..<count {
            let p = place(index, scroll: s)
            let t = p.t
            let x0 = p.gridX + (16 - p.gridX) * t
            let w = columnWidth + (width - 32 - columnWidth) * t
            let y0 = p.gridY + (p.listY - p.gridY) * t
            let h = 56 + (row - 56) * t
            if point.x >= x0, point.x <= x0 + w, y >= y0, y <= y0 + h { return index + 1 }
        }
        return nil
    }
}

/// Settles the scroll at a stage's start or end, never halfway through
/// folding the hero or opening the grid.
struct ChapterSnap: ScrollTargetBehavior {
    let collapse: CGFloat
    let gridTravel: CGFloat
    let morph: CGFloat

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let y = target.rect.minY
        if y > 0, y < collapse {
            target.rect.origin.y = y < collapse / 2 ? 0 : collapse
        } else {
            let start = collapse + gridTravel
            if y > start, y < start + morph {
                target.rect.origin.y = y < start + morph / 2 ? start : start + morph
            }
        }
    }
}

/// The paper the chapters sit on, rising with the scroll until it meets
/// the folded hero.
private struct PaperBackdrop: View {
    let scroll: SheetScroll
    let heroHeight: CGFloat
    let compactHeight: CGFloat

    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26, style: .continuous)
            .fill(Color.theme.background)
            .ignoresSafeArea(edges: .bottom)
            .padding(.top, max(compactHeight, heroHeight - max(scroll.y, 0)))
    }
}

/// The hero over the chapters: shrinks as the scroll rises, fading the full
/// header out and the slim bar in.
private struct CollapsingHero<Expanded: View, Compact: View>: View {
    let scroll: SheetScroll
    let collapse: CGFloat
    let compactHeight: CGFloat
    @Binding var height: CGFloat
    @ViewBuilder let expanded: Expanded
    @ViewBuilder let compact: Compact

    var body: some View {
        let y = max(scroll.y, 0)
        let p = min(y / collapse, 1)
        ZStack(alignment: .top) {
            expanded
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                .offset(y: -y * 0.35)
                .opacity(1 - p * 1.6)
                .allowsHitTesting(p < 0.3)
                .accessibilityHidden(p > 0.5)
            compact
                .frame(height: compactHeight)
                .opacity(min(max((p - 0.55) / 0.45, 0), 1))
                .allowsHitTesting(p > 0.6)
                .accessibilityHidden(p <= 0.5)
        }
        .frame(height: max(compactHeight, height - y), alignment: .top)
        .frame(maxWidth: .infinity)
        .clipped()
    }
}
