import SwiftUI

/// The one main action on a screen. Liquid Glass on iOS 26+, a filled
/// capsule before that.
struct PrimaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        if #available(iOS 26, *) {
            Button(action: action) { label }
                .buttonStyle(.glassProminent)
                .tint(Color.theme.accent)
                .controlSize(.large)
        } else {
            Button(action: action) { label }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(Color.theme.accent)
                .controlSize(.large)
        }
    }

    private var label: some View {
        Text(title)
            .font(.headline)
            .frame(maxWidth: .infinity)
    }
}
