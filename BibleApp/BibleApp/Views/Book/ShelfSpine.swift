import SwiftUI

/// A book standing on the shelf, seen from its spine: rounded, leather or
/// cloth grained, with gilt bands and the name set down the spine in foil.
/// Thickness follows the chapter count; height varies a little per book.
struct ShelfSpine: View {
    let book: BibleBook
    var chapterCount: Int
    /// A red ribbon over the top for the book being read now.
    var isCurrent = false
    /// A small plain spine, for the Continue card.
    var compact = false

    private enum Cover { case leather, cloth, paper }

    static func spineWidth(chapters: Int) -> CGFloat {
        (24 + sqrt(Double(max(chapters, 1))) * 4.4).rounded()
    }

    static func spineHeight(for book: BibleBook) -> CGFloat {
        162 + CGFloat(seed(book.name) % 20)
    }

    /// The same small hash for a name on every launch.
    private static func seed(_ name: String) -> Int {
        var h: Int32 = 7
        for unit in name.utf16 { h = h &* 31 &+ Int32(unit) }
        return Int(h.magnitude)
    }

    private var width: CGFloat { compact ? 40 : Self.spineWidth(chapters: chapterCount) }
    private var height: CGFloat { compact ? 76 : Self.spineHeight(for: book) }

    private var cover: Cover {
        if compact { return .cloth }
        let h = Self.seed(book.name)
        if width < 31 { return .cloth }
        if width >= 44 { return h % 3 == 0 ? .cloth : .leather }
        return h % 4 == 0 ? .paper : (h % 2 == 1 ? .cloth : .leather)
    }

    private let foil = Color(red: 0.902, green: 0.776, blue: 0.463)
    private let foilText = Color(red: 0.933, green: 0.827, blue: 0.553)

    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 2,
                                           bottomTrailingRadius: 2, topTrailingRadius: 4,
                                           style: .continuous)
        ZStack(alignment: .topLeading) {
            BibleLibrary.coverColor(for: book.id)
            Image(uiImage: ShelfTextures.noise)
                .resizable(resizingMode: .tile)
                .blendMode(.multiply)
                .opacity(0.5)
            // The rounded back of the spine.
            LinearGradient(stops: [
                .init(color: .black.opacity(0.5), location: 0),
                .init(color: .black.opacity(0.14), location: 0.07),
                .init(color: .white.opacity(0.2), location: 0.27),
                .init(color: .white.opacity(0.05), location: 0.44),
                .init(color: .clear, location: 0.62),
                .init(color: .black.opacity(0.14), location: 0.84),
                .init(color: .black.opacity(0.5), location: 1),
            ], startPoint: .leading, endPoint: .trailing)
            LinearGradient(colors: [.white.opacity(0.28), .black.opacity(0.15)], startPoint: .top, endPoint: .bottom)
                .frame(height: 4)
            decoration
            LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .top, endPoint: .bottom)
                .frame(height: 5)
                .offset(y: height - 5)
        }
        .frame(width: width, height: height)
        .clipShape(shape)
        .overlay(alignment: .top) {
            if isCurrent && !compact {
                RibbonShape()
                    .fill(LinearGradient(colors: [Color(red: 0.64, green: 0.2, blue: 0.18),
                                                  Color(red: 0.82, green: 0.31, blue: 0.29),
                                                  Color(red: 0.64, green: 0.2, blue: 0.18)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: 8, height: 22)
                    .shadow(color: .black.opacity(0.3), radius: 1, y: 1)
                    .offset(y: -16)
            }
        }
        .shadow(color: .black.opacity(compact ? 0.25 : 0.4), radius: 3.5, x: compact ? 2 : 4)
        // Flatten the whole spine, shadow and ribbon included, into one
        // layer: the room around it keeps the shadow and ribbon in frame.
        .padding(18)
        .drawingGroup()
        .padding(-18)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(book.name)
        .accessibilityValue("\(chapterCount) chapters")
    }

    // MARK: - Decoration per cover

    @ViewBuilder
    private var decoration: some View {
        switch cover {
        case .leather:
            band(top: 16); band(top: 34)
            band(top: height - 46); band(top: height - 30)
            label(top: 50, bottom: 56, paper: false)
            number
        case .paper:
            rule(top: 10); rule(top: height - 29)
            label(top: 26, bottom: (height * 0.38).rounded(), paper: true)
            number
        case .cloth where compact:
            rule(top: 6); rule(top: height - 7)
            title(top: 10, bottom: 10, dark: false)
        case .cloth:
            rule(top: 9); rule(top: 13)
            Rectangle()
                .stroke(foil.opacity(0.8), lineWidth: 1)
                .frame(width: 6, height: 6)
                .rotationEffect(.degrees(45))
                .offset(x: width / 2 - 3, y: 20)
            rule(top: height - 29); rule(top: height - 33)
            title(top: 34, bottom: 40, dark: false)
            number
        }
    }

    /// A raised band across the spine with gilt lines either side.
    private func band(top: CGFloat) -> some View {
        ZStack(alignment: .top) {
            LinearGradient(stops: [.init(color: .black.opacity(0.35), location: 0),
                                   .init(color: .white.opacity(0.28), location: 0.3),
                                   .init(color: .white.opacity(0.08), location: 0.6),
                                   .init(color: .black.opacity(0.4), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 6)
                .offset(y: 4)
            foil.opacity(0.75).frame(height: 1).padding(.horizontal, 3)
            foil.opacity(0.75).frame(height: 1).padding(.horizontal, 3).offset(y: 13)
        }
        .frame(width: width, height: 14)
        .offset(y: top - 4)
    }

    private func rule(top: CGFloat) -> some View {
        LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: foil, location: 0.15),
                               .init(color: foil, location: 0.85), .init(color: .clear, location: 1)],
                       startPoint: .leading, endPoint: .trailing)
            .opacity(0.85)
            .frame(width: width - 8, height: 1)
            .offset(x: 4, y: top)
    }

    /// A dark tooled panel or a pasted paper label, with the name on it.
    private func label(top: CGFloat, bottom: CGFloat, paper: Bool) -> some View {
        let panel = RoundedRectangle(cornerRadius: 2, style: .continuous)
        return ZStack(alignment: .topLeading) {
            Group {
                if paper {
                    panel.fill(LinearGradient(colors: [Color(red: 0.85, green: 0.8, blue: 0.68),
                                                       Color(red: 0.945, green: 0.906, blue: 0.816),
                                                       Color(red: 0.9, green: 0.85, blue: 0.737)],
                                              startPoint: .leading, endPoint: .trailing))
                        .overlay(panel.stroke(Color(red: 0.31, green: 0.235, blue: 0.118).opacity(0.25), lineWidth: 1))
                } else {
                    panel.fill(.black.opacity(0.34))
                        .overlay(panel.stroke(foil.opacity(0.55), lineWidth: 1))
                        .overlay(panel.inset(by: 3).stroke(foil.opacity(0.35), lineWidth: 1))
                }
            }
            .frame(width: width - 8, height: max(height - top - bottom + 8, 0))
            .offset(x: 4, y: top - 4)
            title(top: top, bottom: bottom, dark: paper)
        }
    }

    /// The name, set down the spine.
    private func title(top: CGFloat, bottom: CGFloat, dark: Bool) -> some View {
        let room = max(height - top - bottom, 0)
        let size = max(compact ? 8 : 9.5, min(width < 34 || compact ? 12 : 15.5, (room - 10) / (CGFloat(book.name.count) * 0.6)))
        return Text(book.name)
            .font(.system(size: size, weight: .semibold, design: .serif))
            .tracking(dark ? 0.2 : 0.5)
            .foregroundStyle(dark ? Color(red: 0.227, green: 0.173, blue: 0.11) : foilText)
            .shadow(color: .black.opacity(dark ? 0 : 0.55), radius: 0, y: 1)
            .lineLimit(1)
            .fixedSize()
            .rotationEffect(.degrees(90))
            .frame(width: width, height: room)
            .offset(y: top)
    }

    private var number: some View {
        Text("\(chapterCount)")
            .font(.system(size: 10, weight: .semibold, design: .serif))
            .foregroundStyle(foilText)
            .shadow(color: .black.opacity(0.5), radius: 0, y: 1)
            .frame(width: width)
            .offset(y: height - 24)
    }
}
