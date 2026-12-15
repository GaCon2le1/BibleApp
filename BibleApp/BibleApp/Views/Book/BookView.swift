import SwiftUI

/// The Bible tab. Holds a placeholder until the chapter reader and radio
/// land; the button sends the reader back to today's verse.
struct BookView: View {
    let onOpenToday: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: Spacing.m) {
                Image(systemName: "book.pages")
                    .font(.system(size: 44, weight: .light))
                    .foregroundStyle(Color.theme.accent)
                    .accessibilityHidden(true)
                Text("Whole chapters, read and heard")
                    .font(.system(.title2, design: .serif).weight(.semibold))
                    .multilineTextAlignment(.center)
                Text("Read every chapter in KJV, BSB or CPDV and listen along. It arrives in the next update.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                PrimaryButton(title: "Open today's verse", action: onOpenToday)
                    .padding(.top, Spacing.s)
            }
            .frame(maxWidth: 360)
            .padding(.horizontal, Spacing.l)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { AppBackground(style: .dawn) }
            .navigationTitle("Bible")
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}
