import SwiftUI

extension View {
    /// Floating round control over content: Liquid Glass on iOS 26, thin
    /// material before. The one place the app opts into glass by hand.
    @ViewBuilder
    func chromeGlassCircle(size: CGFloat = 44) -> some View {
        if #available(iOS 26.0, *) {
            self
                .frame(width: size, height: size)
                .glassEffect(.regular.interactive(), in: .circle)
        } else {
            self
                .frame(width: size, height: size)
                .background(.thinMaterial, in: Circle())
        }
    }
}
