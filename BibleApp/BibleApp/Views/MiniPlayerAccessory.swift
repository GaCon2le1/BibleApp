import SwiftUI

/// Places the mini-player above the tab bar. iOS 26.1+ uses the system tab
/// bar accessory on the TabView; older systems inset each tab's content.
extension View {
    @ViewBuilder
    func miniPlayerAccessory<Accessory: View>(isEnabled: Bool,
                                              @ViewBuilder content: () -> Accessory) -> some View {
        if #available(iOS 26.1, *) {
            tabViewBottomAccessory(isEnabled: isEnabled, content: content)
        } else {
            self
        }
    }

    @ViewBuilder
    func legacyMiniPlayerInset<Accessory: View>(isEnabled: Bool,
                                                @ViewBuilder content: () -> Accessory) -> some View {
        if #available(iOS 26.1, *) {
            self
        } else {
            safeAreaInset(edge: .bottom, spacing: 0) {
                if isEnabled {
                    content()
                        .padding(.vertical, 6)
                        .background(.bar)
                        .overlay(alignment: .top) { Divider() }
                }
            }
        }
    }
}
