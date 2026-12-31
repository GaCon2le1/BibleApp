import BibleFeedKit
import SwiftUI

struct BibleVolume: View {
    let book: ScriptureBook

    var body: some View {
        VStack(spacing: 8) {
            Text(book.name.uppercased())
                .font(.ribbonSerif(11, weight: .semibold))
                .tracking(0.5)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.65)
            RibbonIcon("leaf", size: 28)
            Text("✧")
        }
        .foregroundStyle(Color(hex: 0xEDD3A0))
        .frame(width: 62, height: 98)
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(.yellow.opacity(0.27)))
        .padding(4)
        .overlay(Rectangle().stroke(Color(hex: 0xE6C17B).opacity(0.65)))
        .padding(.leading, 6)
        .frame(width: 84, height: 118)
        .background(LinearGradient(colors: [Color(hex: 0x416552), Color(hex: 0x182F29)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .overlay(alignment: .leading) {
            LinearGradient(colors: [.black.opacity(0.55), .white.opacity(0.18), .black.opacity(0.2), .clear],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: 14)
        }
        .clipShape(.rect(cornerRadius: 4))
        .background {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(hex: 0xF2DBAD)).offset(x: 1, y: 5)
                .shadow(color: .ribbonSage, radius: 0, y: 2)
        }
        .rotationEffect(.degrees(-5))
        .shadow(color: .black.opacity(0.2), radius: 6, y: 7)
        .accessibilityHidden(true)
    }
}

struct BibleShelf: View {
    let books: [ScriptureBook]
    let groupIndex: Int
    let currentBook: String?
    let zoom: Namespace.ID
    let choose: (ScriptureBook) -> Void

    private static let colors: [UInt] = [
        0x40605B, 0x88483F, 0x425571, 0x8D6C3D, 0x57485E, 0x605333, 0x904C33, 0x305767,
    ]

    private func height(_ index: Int) -> CGFloat {
        let offsets: [CGFloat] = [0, 12, -12, 4, -4, 16]
        return max(180 + offsets[index % offsets.count], CGFloat(books[index].name.count) * 9.7 + 64)
    }

    var body: some View {
        let widths = books.map { 48 + min(22, CGFloat($0.chapters) * 0.336) }
        let available = widths.reduce(0, +) + CGFloat(books.count - 1) * 2.2
        VStack(spacing: 0) {
            GeometryReader { geometry in
                let extra = max(0, geometry.size.width - 26 - available) / CGFloat(max(1, books.count))
                ScrollView(.horizontal) {
                    HStack(alignment: .bottom, spacing: 2.2) {
                        ForEach(Array(books.enumerated()), id: \.element.id) { index, book in
                            let color = Self.colors[(groupIndex * 2 + index) % Self.colors.count]
                            let width = min(72, widths[index] + extra)
                            Button { choose(book) } label: {
                                BookSpine(title: book.name, color: Color(hex: color),
                                          variant: index % 3, isCurrent: currentBook == book.id,
                                          width: width, height: height(index))
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(BookLiftStyle())
                            .matchedTransitionSource(id: book.id, in: zoom)
                            .accessibilityLabel(book.name)
                            .accessibilityValue("\(book.chapters) chapters")
                        }
                    }
                    .frame(minHeight: geometry.size.height, alignment: .bottom)
                    .padding(.horizontal, available > geometry.size.width ? 0 : 13)
                }
                .scrollIndicators(.hidden)
            }
            .frame(height: (books.indices.map { height($0) }.max() ?? 180) + 8)
            .background(LinearGradient(colors: [.clear, .brown.opacity(0.035), .brown.opacity(0.18)],
                                       startPoint: .top, endPoint: .bottom))
            RoundedRectangle(cornerRadius: 2.4)
                .fill(LinearGradient(stops: [
                    .init(color: Color(hex: 0x744324), location: 0),
                    .init(color: Color(hex: 0xF3CE9F), location: 0.3),
                    .init(color: Color(hex: 0xA16D42), location: 0.36),
                    .init(color: Color(hex: 0xB98052), location: 0.56),
                    .init(color: Color(hex: 0x69381E), location: 1),
                ], startPoint: .top, endPoint: .bottom))
                .frame(height: 15)
                .shadow(color: .brown.opacity(0.35), radius: 6, y: 5)
                .padding(.horizontal, -5)
        }
    }
}

/// Lift within the shelf's existing headroom without changing the button's hit area.
private struct BookLiftStyle: ButtonStyle {
    @Environment(\.ribbonMotion) private var motion

    func makeBody(configuration: Configuration) -> some View {
        let raised = configuration.isPressed && motion.isFull
        configuration.label
            .scaleEffect(raised ? 1.03 : 1)
            .offset(y: raised ? -4 : 0)
            .shadow(color: .black.opacity(raised ? 0.22 : 0), radius: 5, y: 5)
            .opacity(configuration.isPressed && !motion.isFull ? 0.82 : 1)
            .animation(motion.animation(.easeOut(duration: 0.12)), value: configuration.isPressed)
    }
}

private struct BookSpine: View {
    let title: String
    let color: Color
    let variant: Int
    let isCurrent: Bool
    let width: CGFloat
    let height: CGFloat

    private let gold = Color(hex: 0xF4DAA3)

    var body: some View {
        ZStack {
            color
            Canvas { context, size in
                var weave = Path()
                for x in stride(from: -size.height * 0.27, through: size.width, by: 2) {
                    weave.move(to: CGPoint(x: x, y: 0))
                    weave.addLine(to: CGPoint(x: x + size.height * 0.27, y: size.height))
                }
                context.stroke(weave, with: .color(.white.opacity(0.08)), lineWidth: 0.6)
                var rules = Path()
                for y in [8.5, 13.5, size.height - 14, size.height - 9] {
                    rules.move(to: CGPoint(x: 1, y: y))
                    rules.addLine(to: CGPoint(x: size.width - 1, y: y))
                }
                context.stroke(rules, with: .color(gold.opacity(0.55)), lineWidth: 1)
            }
            LinearGradient(stops: [
                .init(color: .black.opacity(0.41), location: 0),
                .init(color: .white.opacity(0.12), location: 0.15),
                .init(color: .clear, location: 0.32),
                .init(color: .black.opacity(0.1), location: 0.8),
                .init(color: .black.opacity(0.5), location: 1),
            ], startPoint: .leading, endPoint: .trailing)
            Text(title)
                .font(.ribbonSerif(variant == 2 ? 15 : 16.4, weight: .medium))
                .foregroundStyle(variant == 2 ? Color(hex: 0x553C28) : gold)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background {
                    if variant == 2 {
                        Rectangle().fill(Color(hex: 0xE6D6AD))
                            .stroke(Color(hex: 0x8C6744), lineWidth: 1.5)
                    }
                }
                .frame(width: height - 52)
                .rotationEffect(.degrees(90))
                .frame(width: width, height: height)
                .offset(y: -7)
                .shadow(color: .black.opacity(0.25), radius: 1, y: 1)
            Text("✦").foregroundStyle(gold).offset(y: height / 2 - 27)
        }
        .frame(width: width, height: height)
        .clipShape(.rect(topLeadingRadius: 6, bottomLeadingRadius: 1,
                         bottomTrailingRadius: 1, topTrailingRadius: 6))
        .overlay(alignment: .topTrailing) {
            if isCurrent {
                RibbonBookmark().frame(width: 12, height: 24).padding(.trailing, 4).offset(y: -3)
            }
        }
        .shadow(color: .black.opacity(0.28), radius: 2, x: 1, y: 2)
    }
}
