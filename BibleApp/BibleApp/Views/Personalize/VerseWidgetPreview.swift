import SwiftUI

enum VersePreviewSize: String, CaseIterable {
    case small = "Small"
    case medium = "Medium"
    case rectangular = "Rectangular"
    case inline = "Inline"

    var isLockScreen: Bool { self == .rectangular || self == .inline }
}

struct VerseWidgetPreview: View {
    @Environment(\.ribbonMotion) private var motion
    let size: VersePreviewSize
    let theme: VerseTheme
    let quote: String
    let reference: String
    let width: CGFloat

    var body: some View {
        ZStack {
            VerseBackdrop(theme: theme)
                .id(theme)
                .transition(.opacity)
                .frame(width: 336, height: 564)
                .offset(y: 16)
            Group {
                if size.isLockScreen {
                    lockScreen
                } else {
                    homeScreen
                }
            }
            .id(size)
            .transition(motion.isFull ? AnyTransition.scale(scale: 0.95).combined(with: .opacity) : .opacity)
        }
        .frame(width: 336, height: 292)
        .dynamicTypeSize(.large)
        .clipShape(.rect(cornerRadius: 24))
        .scaleEffect(width / 336)
        .frame(width: width, height: width * 292 / 336)
        .shadow(color: .black.opacity(0.12), radius: 9, y: 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(size.rawValue) widget, \(reference). \(quote)")
    }

    private var lockScreen: some View {
        VStack(spacing: 0) {
            Capsule().fill(.black).frame(width: 100, height: 29)
                .padding(.top, 9)
                .padding(.bottom, 11)
            if size == .inline {
                Label("\(reference) · \(quote)", systemImage: "book")
                    .lineLimit(1)
                    .padding(.horizontal, 15)
            } else {
                Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
            }
            Text("9:41")
                .font(.system(size: 79, weight: .bold, design: .rounded))
                .tracking(-3.8)
                .padding(.top, -7)
            if size == .rectangular {
                VStack(alignment: .leading, spacing: 2) {
                    Text(reference).fontWeight(.semibold)
                    Text(quote).fontWeight(.regular).lineLimit(3)
                }
                .font(.system(size: 12))
                .padding(9)
                .frame(width: 154, alignment: .leading)
                .background(.black.opacity(0.28), in: .rect(cornerRadius: 15))
                .foregroundStyle(.white)
            }
            Spacer()
        }
        .font(.system(size: 15, weight: .medium))
        .foregroundStyle(theme.lightClock ? Color.white : Color(hex: 0x21313C))
        .frame(width: 336, height: 292)
    }

    private var homeScreen: some View {
        VStack(spacing: 0) {
            card
            Text("Ribbon").font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white)
                .shadow(radius: 2)
                .padding(.top, 4)
            Spacer()
            HStack(spacing: 22) {
                shortcut("phone.fill", .green)
                shortcut("book.fill", .orange)
                shortcut("heart", .white, .red)
                shortcut("camera", .white, .black)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 7)
            .background(.white.opacity(0.3), in: Capsule())
            Capsule().fill(.white).frame(width: 88, height: 3)
                .padding(.vertical, 4)
        }
        .padding(.top, 39)
        .frame(width: 336, height: 292)
    }

    private var card: some View {
        let small = size == .small
        return VStack(alignment: .leading, spacing: 7) {
            Text("VERSE OF THE DAY")
                .font(.system(size: small ? 8 : 10, weight: .bold))
                .tracking(small ? 0.4 : 1)
                .foregroundStyle(theme.accent)
            Text(quote)
                .font(.ribbonSerif(small ? 13 : 15))
                .lineLimit(small ? 4 : 3)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 0)
            Text(reference).lineLimit(1).minimumScaleFactor(0.75)
                .font(.ribbonSerif(small ? 10 : 12, weight: .medium))
        }
        .foregroundStyle(theme.ink)
        .padding(small ? 12 : 15)
        .frame(width: small ? 136 : 286, height: 136, alignment: .topLeading)
        .background(theme.cardColor, in: .rect(cornerRadius: 21))
        .overlay(alignment: .topTrailing) {
            RibbonMark().foregroundStyle(theme.accent)
                .frame(width: small ? 10 : 13, height: small ? 23 : 29)
                .padding(.trailing, small ? 14 : 18)
        }
        .shadow(color: .black.opacity(0.2), radius: 9, y: 6)
    }

    private func shortcut(_ symbol: String, _ fill: Color, _ tint: Color = .white) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 19))
            .foregroundStyle(tint)
            .frame(width: 36, height: 36)
            .background(fill, in: .rect(cornerRadius: 9))
    }
}
