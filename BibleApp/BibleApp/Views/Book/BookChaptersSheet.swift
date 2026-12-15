import SwiftUI
import BibleFeedKit

/// A book's chapters. Red is the chapter open now, pink the ones read, and
/// a gold ribbon marks the chapter holding today's verse.
struct BookChaptersSheet: View {
    let book: BibleBook
    let state: UserState
    var currentChapter: Int?
    var todayChapter: Int?
    /// Shows the translation switch, for the sheet opened from the reader.
    var showsTranslation = false
    let onPick: (Int) -> Void

    @Environment(\.dismiss) private var dismiss

    private var translation: Translation { state.preferredTranslation }
    private var count: Int { book.chapterCount(in: translation) }
    private var readCount: Int { state.readCount(of: book.id) }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: Spacing.s), count: 6)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                if showsTranslation {
                    Picker("Translation", selection: Binding(
                        get: { translation },
                        set: { state.setPreferredTranslation($0) })) {
                            ForEach(Translation.allCases, id: \.self) { item in
                                Text(item.rawValue).tag(item)
                            }
                        }
                        .pickerStyle(.segmented)
                        .padding(.top, Spacing.ml)
                }
                progress
                    .padding(.top, Spacing.ml)
                LazyVGrid(columns: columns, spacing: Spacing.s) {
                    ForEach(1...max(count, 1), id: \.self) { chapter in
                        chapterButton(chapter)
                    }
                }
                .padding(.top, Spacing.m)
                legend
                    .padding(.top, Spacing.m)
            }
            .padding(.horizontal, Spacing.ml)
            .padding(.top, Spacing.l)
            .padding(.bottom, Spacing.xl)
        }
        .scrollIndicators(.hidden)
        .background(Color.theme.background.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.theme.background)
        .presentationCornerRadius(34)
    }

    private var header: some View {
        HStack(alignment: .bottom, spacing: Spacing.m) {
            BookSpine(book: book, chapterCount: count,
                      progress: Double(readCount) / Double(max(count, 1)),
                      isCurrent: state.lastReadBook == book.id,
                      width: 76, height: 108)
            VStack(alignment: .leading, spacing: 2) {
                Text((BibleLibrary.shelf(containing: book.id)?.title ?? "").uppercased())
                    .font(.caption.weight(.bold))
                    .tracking(0.9)
                    .foregroundStyle(Color.theme.accent)
                Text(book.name)
                    .font(.system(.title, design: .serif).weight(.semibold))
                    .foregroundStyle(Color.theme.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(book.blurb)
                    .font(.subheadline)
                    .foregroundStyle(Color.theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, 2)
        }
    }

    private var progress: some View {
        HStack(spacing: Spacing.sm) {
            Capsule()
                .fill(Color.theme.separator.opacity(0.5))
                .frame(height: 5)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule().fill(Color.theme.accent)
                            .frame(width: readCount == 0 ? 0 : max(5, proxy.size.width * Double(readCount) / Double(max(count, 1))))
                    }
                }
            Text("\(readCount) of \(count) read")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.theme.textSecondary)
                .monospacedDigit()
        }
    }

    private func chapterButton(_ chapter: Int) -> some View {
        let isCurrent = chapter == currentChapter
        let isRead = state.isRead(book: book.id, chapter: chapter)
        return Button {
            onPick(chapter)
            dismiss()
        } label: {
            Text("\(chapter)")
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(isCurrent ? Color.theme.onAccent : (isRead ? Color.theme.accent : Color.theme.textPrimary))
                .frame(maxWidth: .infinity, minHeight: 46)
                .background {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(isCurrent ? Color.theme.accent : (isRead ? Color.theme.accentSoft : Color.theme.card))
                        .shadow(color: Color.theme.cardShadow.opacity(isCurrent || isRead ? 0 : 0.05), radius: 2, y: 1)
                }
                .overlay(alignment: .topTrailing) {
                    if chapter == todayChapter {
                        RibbonShape()
                            .fill(Color(red: 0.914, green: 0.725, blue: 0.286))
                            .frame(width: 6, height: 12)
                            .padding(.trailing, 8)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Chapter \(chapter)")
        .accessibilityValue([isCurrent ? "Reading now" : nil, isRead ? "Read" : nil,
                             chapter == todayChapter ? "Has today's verse" : nil].compactMap { $0 }.joined(separator: ", "))
    }

    private var legend: some View {
        HStack(spacing: Spacing.m) {
            legendItem(Color.theme.accent, "Reading now")
            legendItem(Color.theme.accentSoft, "Read")
            if todayChapter != nil {
                legendItem(Color(red: 0.914, green: 0.725, blue: 0.286), "Today's verse")
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(Color.theme.textSecondary)
        .accessibilityHidden(true)
    }

    private func legendItem(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 10, height: 10)
            Text(title)
        }
    }
}
