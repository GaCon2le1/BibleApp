import SwiftUI

/// A hardback book cover: a shaded spine edge, gilt rules top and bottom,
/// page edges on the right and the name set in serif.
struct BookSpine: View {
    let book: BibleBook
    var chapterCount: Int?
    /// 0...1 read, shown as a gilt bar when above zero.
    var progress: Double = 0
    /// A pink marker ribbon for the book being read now.
    var isCurrent = false
    var width: CGFloat = 86
    var height: CGFloat = 122

    private var scale: CGFloat { width / 86 }

    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 5 * scale, bottomLeadingRadius: 5 * scale,
                                           bottomTrailingRadius: 11 * scale, topTrailingRadius: 11 * scale,
                                           style: .continuous)
        ZStack(alignment: .topLeading) {
            BibleLibrary.coverColor(for: book.id)
            LinearGradient(colors: [.white.opacity(0.13), .clear, .black.opacity(0.08)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            // Spine shadow.
            LinearGradient(colors: [.black.opacity(0.26), .black.opacity(0.04), .white.opacity(0.08)],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: 9 * scale)
            // Page edges.
            pageEdge
                .frame(width: 4 * scale)
                .padding(.vertical, 4 * scale)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)

            rule.padding(.top, 10 * scale)
            rule.frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 8 * scale)

            Text(spineLines)
                .font(.system(size: nameSize * scale, weight: .semibold, design: .serif))
                .lineSpacing(-1)
                .lineLimit(3)
                .minimumScaleFactor(0.8)
                .foregroundStyle(Color(red: 0.984, green: 0.953, blue: 0.894))
                .padding(.top, 22 * scale)
                .padding(.leading, 16 * scale)
                .padding(.trailing, 10 * scale)

            VStack(alignment: .leading, spacing: 7 * scale) {
                Spacer(minLength: 0)
                if progress > 0 {
                    Capsule()
                        .fill(.white.opacity(0.22))
                        .frame(height: 3 * scale)
                        .overlay(alignment: .leading) {
                            GeometryReader { proxy in
                                Capsule().fill(Color.coverGold)
                                    .frame(width: max(3, proxy.size.width * min(progress, 1)))
                            }
                        }
                }
                Text("\(chapterCount ?? book.chapters) CH")
                    .font(.system(size: 10 * scale, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(Color.coverGold)
            }
            .padding(.leading, 16 * scale)
            .padding(.trailing, 12 * scale)
            .padding(.bottom, 13 * scale)

            if isCurrent {
                RibbonShape()
                    .fill(Color(red: 0.953, green: 0.882, blue: 0.863))
                    .frame(width: 8 * scale, height: 22 * scale)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 14 * scale)
            }
        }
        .frame(width: width, height: height)
        .clipShape(shape)
        .drawingGroup()
        .shadow(color: Color.theme.cardShadow.opacity(0.16), radius: 7, y: 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(book.name)
        .accessibilityValue(progress > 0 ? "\(Int(progress * 100)) percent read" : "\(chapterCount ?? book.chapters) chapters")
    }

    /// The name as set on the cover: one word a line, long words split
    /// with a hyphen the way a printer would.
    private var spineLines: String {
        var words = book.name.split(separator: " ").map { Self.hyphenated[String($0)] ?? String($0) }
        // "1 Chron-" stays together: a lone number on a line reads as a mistake.
        if words.count > 1, Int(words[0]) != nil {
            words[1] = words[0] + " " + words[1]
            words.removeFirst()
        }
        return words.joined(separator: "\n")
    }

    private static let hyphenated: [String: String] = [
        "Deuteronomy": "Deuter-\nonomy", "Chronicles": "Chron-\nicles", "Ecclesiastes": "Eccle-\nsiastes",
        "Lamentations": "Lamen-\ntations", "Zephaniah": "Zepha-\nniah", "Zechariah": "Zecha-\nriah",
        "Revelation": "Revela-\ntion", "Corinthians": "Corin-\nthians", "Philippians": "Philip-\npians",
        "Colossians": "Colos-\nsians", "Thessalonians": "Thessa-\nlonians", "Maccabees": "Macca-\nbees",
    ]

    /// Largest size at which the longest cover line fits 60 pt, estimated
    /// from its length so no text has to be measured.
    private var nameSize: CGFloat {
        let longest = spineLines.split(separator: "\n").map(\.count).max() ?? 1
        return min(15, max(10, 60 / (CGFloat(longest) * 0.55)))
    }

    private var rule: some View {
        Rectangle()
            .fill(Color.coverGold.opacity(0.75))
            .frame(height: 1)
            .padding(.leading, 16 * scale)
            .padding(.trailing, 12 * scale)
    }

    /// Paper seen from the side: a light edge that darkens toward the cover.
    private var pageEdge: some View {
        LinearGradient(colors: [Color(red: 0.890, green: 0.843, blue: 0.753),
                                Color(red: 0.961, green: 0.929, blue: 0.863),
                                Color(red: 0.925, green: 0.886, blue: 0.808)],
                       startPoint: .leading, endPoint: .trailing)
    }
}
