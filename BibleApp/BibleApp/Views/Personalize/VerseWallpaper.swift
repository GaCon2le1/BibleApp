import SwiftUI
import UIKit

enum VerseTheme: String, CaseIterable {
    case dawn, sea, night, paper, olive, dusk, photo

    var title: String {
        switch self {
        case .dawn: "Dawn"
        case .sea: "Still waters"
        case .night: "Night"
        case .paper: "Paper"
        case .olive: "Olive"
        case .dusk: "Dusk"
        case .photo: "My photo"
        }
    }

    var darkCard: Bool { self == .night || self == .dusk }
    var lightClock: Bool { darkCard || self == .olive || self == .photo }
    var cardColor: Color { darkCard ? Color(hex: 0x242C41) : .ribbonPaper }
    var ink: Color { darkCard ? Color(hex: 0xFFF8EB) : .ribbonInk }
    var accent: Color { darkCard ? Color(hex: 0xEFC587) : .ribbonRed }
}

struct VerseBackdrop: View {
    let theme: VerseTheme
    var photo: UIImage?

    var body: some View {
        GeometryReader { proxy in
            scenery
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
        }
    }

    @ViewBuilder private var scenery: some View {
        switch theme {
        case .dawn: Image("RibbonDawn").resizable().scaledToFill()
        case .sea: Image("RibbonSea").resizable().scaledToFill()
        case .night: Image("RibbonNight").resizable().scaledToFill()
        case .paper: gradient([0xFFFBF0, 0xE3D1B2])
        case .olive: gradient([0x889270, 0x485A37, 0x2C422C])
        case .dusk: gradient([0x574660, 0xA07983, 0xE5A879])
        case .photo:
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill().background(Color.ribbonCream)
            } else {
                Color.ribbonCream
            }
        }
    }

    private func gradient(_ values: [UInt]) -> some View {
        LinearGradient(colors: values.map { Color(hex: $0) }, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct WallpaperOptions {
    var textScale: Double
    var position: Double
    var referenceOnly: Bool
}

/// Fixed design coordinates keep type wrapping identical at thumbnail and export scales.
struct VerseWallpaper: View {
    let quote: String
    let reference: String
    let options: WallpaperOptions
    let theme: VerseTheme
    let photo: UIImage?

    var body: some View {
        GeometryReader { proxy in
            VerseBackdrop(theme: theme, photo: photo)
            if theme == .photo {
                LinearGradient(colors: [.black.opacity(0.4), .clear, .clear, .black.opacity(0.22)],
                               startPoint: .top, endPoint: .bottom)
            }
            verseCard
                .frame(width: proxy.size.width * 0.88)
                .position(x: proxy.size.width / 2, y: proxy.size.height * options.position)
        }
        .environment(\.colorScheme, .light)
        .dynamicTypeSize(.large)
    }

    private var verseCard: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("VERSE OF THE DAY")
                .font(.system(size: 13, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(theme.accent)
            if !options.referenceOnly {
                ViewThatFits(in: .vertical) {
                    verseText(size: 24.8 * options.textScale)
                    verseText(size: min(21, 24.8 * options.textScale))
                    verseText(size: 17)
                    verseText(size: 14)
                    // Never export a clipped piece of a verse.
                    Color.clear.frame(height: 0)
                }
                .frame(maxHeight: 238, alignment: .topLeading)
                .fixedSize(horizontal: false, vertical: true)
            }
            Text(reference)
                .font(.ribbonSerif(options.referenceOnly ? 23 : 15, weight: .medium))
                .foregroundStyle(theme.ink.opacity(0.8))
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.cardColor.opacity(0.97), in: .rect(cornerRadius: 18))
        .overlay(alignment: .topTrailing) {
            RibbonMark().foregroundStyle(theme.accent).frame(width: 24, height: 64)
                .padding(.trailing, 25)
                .offset(y: -3)
        }
        .shadow(color: .black.opacity(0.17), radius: 16, y: 8)
    }

    private func verseText(size: CGFloat) -> some View {
        Text(quote)
            .font(.ribbonSerif(size))
            .tracking(-size * 0.018)
            .lineSpacing(size * 0.13)
            .foregroundStyle(theme.ink)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct WallpaperDevice: View {
    let wallpaper: VerseWallpaper
    let width: CGFloat
    let emphasis: CGFloat

    var body: some View {
        ZStack {
            wallpaper
            VStack(spacing: 0) {
                Capsule().fill(.black).frame(width: 124, height: 36)
                    .padding(.top, 12)
                Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.system(size: 18, weight: .medium))
                    .padding(.top, 22)
                Text("9:41")
                    .font(.system(size: 97, weight: .bold, design: .rounded))
                    .tracking(-5)
                    .padding(.top, -11)
                Spacer()
                HStack {
                    shortcut("flashlight.off.fill")
                    Spacer()
                    shortcut("camera.fill")
                }
                .padding(.horizontal, 42)
                Capsule().fill(.white).frame(width: 140, height: 5)
                    .padding(.top, 28)
                    .padding(.bottom, 9)
            }
            .foregroundStyle(wallpaper.theme.lightClock ? Color.white : Color(hex: 0x21313C))
        }
        .frame(width: 402, height: 874)
        .clipShape(.rect(cornerRadius: 56))
        .overlay {
            RoundedRectangle(cornerRadius: 56).stroke(Color(hex: 0x252922), lineWidth: 8)
                .opacity(Double(emphasis))
        }
        .scaleEffect(width / 402)
        .frame(width: width, height: width * 874 / 402)
        .shadow(color: .black.opacity(0.14 + 0.09 * Double(emphasis)), radius: 9 + 2 * emphasis, y: 7)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(wallpaper.theme.title)
    }

    private func shortcut(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 23))
            .foregroundStyle(.white)
            .frame(width: 51, height: 51)
            .background(.black.opacity(0.35), in: Circle())
    }
}
