import SwiftUI

struct DailyReflectionCard: View {
    let key: String
    let question: String
    let saved: JournalEntry?
    let write: () -> Void
    @SceneStorage("ribbon.reflection.later") private var later = ""
    @Environment(\.ribbonMotion) private var motion

    var body: some View {
        let collapsed = saved == nil && later == key
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                Image(systemName: saved == nil ? "book.pages" : "checkmark.circle.fill")
                Text(saved == nil ? "Daily reflection" : "Reflection saved")
                    .font(.ribbonSerif(19, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if collapsed {
                    Button("Show") { later = "" }.frame(minHeight: 44)
                }
            }
            .foregroundStyle(Color.ribbonSage)
            if !collapsed {
                Text(saved?.prompt ?? question)
                    .font(.ribbonSerif(20)).tracking(-0.4).lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("reflection.question")
                ViewThatFits(in: .horizontal) {
                    HStack { actions(saved) }.fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading) { actions(saved) }
                }
            }
        }
        .padding(.horizontal, 18).padding(.vertical, collapsed ? 6 : 16)
        .background(Color(hex: 0xE8EEE5), in: .rect(cornerRadius: 18))
        .animation(motion.gentle, value: collapsed)
    }

    @ViewBuilder private func actions(_ saved: JournalEntry?) -> some View {
        Button(action: write) {
            Label(saved == nil ? "Write a reflection" : "View reflection",
                  systemImage: saved == nil ? "square.and.pencil" : "book")
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.white).padding(.horizontal, 14)
                .frame(minHeight: 45)
                .background(Color.ribbonSage, in: Capsule())
        }
        .accessibilityIdentifier("reflection.write")
        if saved == nil {
            Button("Maybe later") { later = key }
                .font(.subheadline.weight(.medium)).foregroundStyle(Color.ribbonSage)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 44).padding(.horizontal, 4)
        }
    }
}
