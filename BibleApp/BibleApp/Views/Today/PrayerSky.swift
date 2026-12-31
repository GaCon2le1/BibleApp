import SwiftUI

/// A horizontal crop around the horizon for the preparation card and scene picker.
struct PrayerSky: View {
    let scene: PrayerScene

    var body: some View {
        GeometryReader { proxy in
            let height = max(proxy.size.height, proxy.size.width * 2.12)
            Image(scene.artwork).resizable()
                .frame(width: proxy.size.width, height: height)
                .offset(y: min(0, proxy.size.height * 0.44 - height * 0.29))
        }
        .clipped().allowsHitTesting(false).accessibilityHidden(true)
    }
}
