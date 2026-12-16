import SwiftUI
import BibleFeedKit

/// One shelf of the wooden bookcase: a bay with its books standing on a
/// board, the shelf's name on a brass plate. Each shelf is its own row so a
/// lazy stack only draws the shelves on screen. Tapping a book pulls it up
/// off the shelf before its chapters open.
struct BookcaseShelf: View {
    let shelf: BibleShelf
    let translation: Translation
    let currentBook: String?
    /// The case's top rail and rounded top corners.
    var isFirst = false
    /// The case's rounded bottom corners.
    var isLast = false
    let onSeeAll: (String) -> Void
    let onPick: (BibleBook) -> Void

    @State private var pulled: String?
    /// The bay's inner width, to tell whether the lying books fit.
    @State private var bayWidth: CGFloat = 330
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            if isFirst {
                LinearGradient(colors: [Wood.edgeHi, Wood.edge], startPoint: .top, endPoint: .bottom)
                    .frame(height: 12)
                    .padding(.horizontal, -9)
            }
            bay(shelf)
            board(shelf)
        }
        .padding(.horizontal, 9)
        .background {
            ZStack {
                Wood.side
                grain.opacity(0.35)
            }
        }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: isFirst ? 10 : 0, bottomLeadingRadius: isLast ? 10 : 0,
                                          bottomTrailingRadius: isLast ? 10 : 0, topTrailingRadius: isFirst ? 10 : 0,
                                          style: .continuous))
        .shadow(color: Color(red: 0.2, green: 0.12, blue: 0.04).opacity(0.12), radius: 10, y: isLast ? 8 : 0)
    }

    // MARK: - Bay

    private func bay(_ shelf: BibleShelf) -> some View {
        let books = shelf.books
        let used = books.reduce(0) { $0 + ShelfSpine.spineWidth(chapters: $1.chapterCount(in: translation)) + 1 }
        return ScrollView(.horizontal) {
            LazyHStack(alignment: .bottom, spacing: 1) {
                ForEach(books) { book in
                    spineButton(book)
                }
                // Only on a shelf with room to spare, so nothing is cut at the edge.
                let room = bayWidth - 28 - used
                if room >= 44 { filler(for: shelf, room: room) }
            }
            .padding(.horizontal, 14)
            .padding(.top, 48)
        }
        .scrollIndicators(.hidden)
        .frame(minHeight: 238, alignment: .bottom)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { bayWidth = $0 }
        .background { wall }
        .overlay {
            // The side posts shade the books where they run into them.
            LinearGradient(stops: [.init(color: .black.opacity(0.16), location: 0), .init(color: .clear, location: 0.05),
                                   .init(color: .clear, location: 0.95), .init(color: .black.opacity(0.16), location: 1)],
                           startPoint: .leading, endPoint: .trailing)
                .allowsHitTesting(false)
        }
        .overlay(alignment: .top) {
            HStack {
                plate(shelf.title)
                Spacer()
                Button { onSeeAll(shelf.id) } label: {
                    Text("See all")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Wood.label)
                        .padding(.leading, Spacing.m)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("See all \(shelf.books.count) books in \(shelf.title)")
            }
            .padding(.leading, 14)
            .padding(.trailing, 6)
        }
    }

    private func spineButton(_ book: BibleBook) -> some View {
        let isPulled = pulled == book.id
        return Button { pull(book) } label: {
            ShelfSpine(book: book, chapterCount: book.chapterCount(in: translation),
                       isCurrent: currentBook == book.id)
                .scaleEffect(isPulled ? 1.04 : 1, anchor: .bottom)
                .offset(y: isPulled ? -28 : 0)
                .shadow(color: .black.opacity(isPulled ? 0.3 : 0), radius: 8, x: 4, y: 8)
                .zIndex(isPulled ? 1 : 0)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows the chapters")
    }

    private func pull(_ book: BibleBook) {
        guard !reduceMotion else { onPick(book); return }
        withAnimation(.smooth(duration: 0.26)) { pulled = book.id }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(230))
            onPick(book)
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(.smooth(duration: 0.3)) { pulled = nil }
        }
    }

    /// The back of the bay: shaded under the board above and at both sides.
    private var wall: some View {
        ZStack {
            Wood.wall
            Image(uiImage: ShelfTextures.noise)
                .resizable(resizingMode: .tile)
                .blendMode(.multiply)
                .opacity(0.12)
            LinearGradient(colors: [.black.opacity(Wood.topShadow), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 46)
                .frame(maxHeight: .infinity, alignment: .top)
            LinearGradient(stops: [.init(color: .black.opacity(0.16), location: 0), .init(color: .clear, location: 0.07),
                                   .init(color: .clear, location: 0.93), .init(color: .black.opacity(0.16), location: 1)],
                           startPoint: .leading, endPoint: .trailing)
        }
    }

    /// Fills a short shelf: three books lying flat, gilt rules across
    /// their spines and the cream page block at the end.
    private func filler(for shelf: BibleShelf, room: CGFloat) -> some View {
        // Shrinks to the room left so it never runs past the side post.
        let scale = min(1, (room - 18) / 66)
        let books: [(width: CGFloat, height: CGFloat, shade: Double, inset: CGFloat)] =
            [(60, 17, -0.08, 6), (54, 15, 0, 2), (66, 19, 0.16, 0)]
        return VStack(alignment: .leading, spacing: 1) {
            ForEach(0..<3, id: \.self) { k in
                let book = books[k]
                LyingBook(color: Color(rgb: shelf.color, shade: book.shade))
                    .frame(width: book.width * scale, height: book.height)
                    .padding(.leading, book.inset * scale)
            }
        }
        .padding(.leading, 10 + 4 * scale)
        .padding(.trailing, 4)
        .accessibilityHidden(true)
    }

    // MARK: - Board

    private func board(_ shelf: BibleShelf) -> some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [Wood.surfTop, Wood.surf], startPoint: .top, endPoint: .bottom)
                .frame(height: 7)
                .overlay(alignment: .top) {
                    LinearGradient(colors: [.clear, .black.opacity(0.28)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 10)
                        .offset(y: -10)
                }
            ZStack {
                LinearGradient(stops: [.init(color: Wood.edgeHi, location: 0), .init(color: Wood.edge, location: 0.4),
                                       .init(color: Wood.edgeLo, location: 1)],
                               startPoint: .top, endPoint: .bottom)
                grain.opacity(0.55)
            }
            .frame(height: 18)
        }
        .padding(.horizontal, -9)
        .background(alignment: .bottom) {
            // The board's shadow on the bay below, drawn as a gradient
            // rather than a live shadow.
            LinearGradient(colors: [.black.opacity(0.16), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 8)
                .offset(y: 8)
                .padding(.horizontal, -9)
        }
        .zIndex(1)
    }

    private func plate(_ title: String) -> some View {
        HStack(spacing: 5) {
            screw
            Text(title.uppercased())
                .font(.system(size: 9, weight: .heavy))
                .tracking(1.3)
                .lineLimit(1)
            screw
        }
        .foregroundStyle(Color(red: 0.29, green: 0.212, blue: 0.075))
        .padding(.horizontal, 4)
        .frame(height: 14)
        .background {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(LinearGradient(stops: [.init(color: Color(red: 0.918, green: 0.831, blue: 0.604), location: 0),
                                             .init(color: Color(red: 0.788, green: 0.647, blue: 0.357), location: 0.55),
                                             .init(color: Color(red: 0.69, green: 0.549, blue: 0.271), location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .top) { Color.white.opacity(0.5).frame(height: 1).padding(.horizontal, 1) }
                .shadow(color: .black.opacity(0.35), radius: 0.5, y: 1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isHeader)
    }

    private var screw: some View {
        Circle()
            .fill(Color(red: 0.478, green: 0.369, blue: 0.165))
            .frame(width: 3, height: 3)
    }

    private var grain: some View {
        Image(uiImage: ShelfTextures.grain)
            .resizable()
            .blendMode(.multiply)
    }
}

/// Old and New Testament as two tabs on top of the bookcase: the chosen
/// one is cut from the same wood as the case's top rail and joins it.
struct TestamentTabs: View {
    @Binding var showsNew: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            tab("Old Testament", isNew: false)
            tab("New Testament", isNew: true)
        }
        .padding(.horizontal, 10)
    }

    private func tab(_ title: String, isNew: Bool) -> some View {
        let isOn = showsNew == isNew
        let shape = UnevenRoundedRectangle(topLeadingRadius: 12, topTrailingRadius: 12, style: .continuous)
        return Button {
            guard showsNew != isNew else { return }
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.32)) { showsNew = isNew }
        } label: {
            Text(title)
                .font(.system(.subheadline, design: .serif).weight(.semibold))
                .foregroundStyle(isOn ? Wood.tabText : Wood.tabTextOff)
                .frame(maxWidth: .infinity)
                .frame(height: isOn ? 44 : 38)
                .background {
                    if isOn {
                        shape.fill(LinearGradient(colors: [Wood.surfTop, Wood.edgeHi], startPoint: .top, endPoint: .bottom))
                            .overlay(alignment: .top) { Color.white.opacity(0.35).frame(height: 1).padding(.horizontal, 10) }
                    } else {
                        shape.fill(LinearGradient(colors: [Wood.side.opacity(0.35), Wood.side.opacity(0.55)],
                                                  startPoint: .top, endPoint: .bottom))
                    }
                }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
    }
}

/// A single floating board of the bookcase's wood, for a book to stand on
/// outside the case.
struct WoodLedge: View {
    var body: some View {
        LinearGradient(stops: [.init(color: Wood.surfTop, location: 0), .init(color: Wood.edge, location: 0.6),
                               .init(color: Wood.edgeLo, location: 1)],
                       startPoint: .top, endPoint: .bottom)
            .overlay {
                Image(uiImage: ShelfTextures.grain)
                    .resizable()
                    .blendMode(.multiply)
                    .opacity(0.4)
            }
            .frame(height: 12)
            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
            .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.12).opacity(0.3), radius: 5, y: 5)
            .padding(.horizontal, 6)
            .accessibilityHidden(true)
    }
}

/// Light oak that sits with the dawn background; walnut in dark mode.
private enum Wood {
    static let side = Color(light: 0xD6BD98, dark: 0x4A3324)
    static let wall = Color(light: 0xF2EADD, dark: 0x3B2A1F)
    static let surf = Color(light: 0xE6D1AE, dark: 0x6A4A33)
    static let surfTop = Color(light: 0xF1E3C8, dark: 0x7C5940)
    static let edge = Color(light: 0xD2B68E, dark: 0x5A3E2B)
    static let edgeHi = Color(light: 0xDEC6A1, dark: 0x6E4D35)
    static let edgeLo = Color(light: 0xBFA07A, dark: 0x432E20)
    static let label = Color(light: 0x6B4E2C, dark: 0xE8D3B0)
    static let tabText = Color(light: 0x4A3613, dark: 0xF1E3C8)
    static let tabTextOff = Color(light: 0x7A6448, dark: 0xB59C7C)
    static let topShadow = 0.12
}

/// A book lying on its side, seen from its spine.
private struct LyingBook: View {
    let color: Color
    private let foil = Color(red: 0.902, green: 0.776, blue: 0.463)

    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 3,
                                           bottomTrailingRadius: 6, topTrailingRadius: 6, style: .continuous)
        ZStack(alignment: .leading) {
            color
            LinearGradient(stops: [.init(color: .white.opacity(0.22), location: 0),
                                   .init(color: .white.opacity(0.04), location: 0.35),
                                   .init(color: .clear, location: 0.6),
                                   .init(color: .black.opacity(0.35), location: 1)],
                           startPoint: .top, endPoint: .bottom)
            HStack(spacing: 2) {
                foil.opacity(0.8).frame(width: 1)
                foil.opacity(0.8).frame(width: 1)
            }
            .padding(.vertical, 3)
            .padding(.leading, 8)
            foil.opacity(0.8).frame(width: 1)
                .padding(.vertical, 3)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 14)
            // The page block at the end.
            VStack(spacing: 1) {
                ForEach(0..<8, id: \.self) { _ in
                    Color(red: 0.957, green: 0.925, blue: 0.863).frame(height: 1)
                }
            }
            .frame(width: 5)
            .frame(maxHeight: .infinity)
            .background(Color(red: 0.863, green: 0.812, blue: 0.706))
            .clipShape(UnevenRoundedRectangle(bottomTrailingRadius: 3, topTrailingRadius: 3))
            .padding(.vertical, 2)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .clipShape(shape)
        .shadow(color: .black.opacity(0.28), radius: 2, x: 2, y: 2)
    }
}
