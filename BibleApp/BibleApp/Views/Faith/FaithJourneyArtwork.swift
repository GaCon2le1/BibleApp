import SwiftUI

/// The three card sizes use different crops of the same portrait wallpaper.
struct FaithJourneyArtwork: View {
    enum Crop {
        case featured, list, detail

        var height: CGFloat {
            switch self {
            case .featured: 616
            case .list: 660
            case .detail: 664
            }
        }

        var offset: CGFloat {
            switch self {
            case .featured: -166.5
            case .list: -169
            case .detail: -140.36
            }
        }
    }

    let journey: FaithJourney
    let crop: Crop

    var body: some View {
        Color.clear
            .overlay(alignment: .top) {
                Image(journey.artwork)
                    .resizable()
                    .frame(height: crop.height)
                    .offset(y: crop.offset)
            }
            .overlay {
                if crop == .list || (crop == .featured && journey.isNight) {
                    LinearGradient(
                        colors: [Color(hex: 0x101F27).opacity(0.84), .clear],
                        startPoint: .leading, endPoint: .trailing
                    )
                } else if crop == .featured {
                    LinearGradient(
                        stops: [
                            .init(color: Color(hex: 0xFFF6DC).opacity(0.95), location: 0),
                            .init(color: Color(hex: 0xFFF6DC).opacity(0.79), location: 0.33),
                            .init(color: .clear, location: 0.78)
                        ],
                        startPoint: .leading, endPoint: .trailing
                    )
                }
            }
            .clipped()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
