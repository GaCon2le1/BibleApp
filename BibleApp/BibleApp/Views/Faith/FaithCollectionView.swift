import SwiftUI
import BibleFeedKit

struct FaithCollectionView: View {
    @Environment(ScriptureStore.self) private var library
    let state: UserState
    let section: FaithCollection
    let openReader: (String) -> Void

    var body: some View {
        let ids = section.ids(in: state)
        FaithSheet(title: section.rawValue) {
            if ids.isEmpty {
                VStack(spacing: 14) {
                    RibbonIcon(section.icon, size: 30)
                        .foregroundStyle(section.tint)
                    Text(section.emptyMessage)
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Color.ribbonMuted)
                }
                .padding(26)
                .frame(maxWidth: .infinity)
                .background(Color.ribbonPaper, in: .rect(cornerRadius: 18))
            } else {
                LazyVStack(spacing: 14) {
                    ForEach(ids, id: \.self) { id in
                        card(id)
                    }
                }
            }
        }
    }

    private func card(_ id: String) -> some View {
        let verse = library.verse(id, translation: state.preferredTranslation)
        let reference = verse?.reference ?? id
        let edition = verse?.translation ?? state.preferredTranslation
        let highlighted = section == .notes && state.highlightIDs.contains(id)
        return ZStack(alignment: .topTrailing) {
            Button { openReader(id) } label: {
                VStack(alignment: .leading, spacing: 12) {
                    Text("\(reference) · \(edition.rawValue)")
                        .textCase(.uppercase)
                        .font(.caption.weight(.bold))
                        .tracking(1.25)
                        .foregroundStyle(Color.ribbonRed)
                        .padding(.trailing, 34)
                    Text(verse?.text ?? "This verse is unavailable in the selected translation.")
                        .font(.ribbonSerif(17.5))
                        .lineSpacing(3)
                        .tracking(-0.35)
                        .background(highlighted ? Color(hex: 0xFBE9BB) : .clear)
                    if section == .notes, let note = state.notes[id], !note.isEmpty {
                        Text(note)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.ribbonSage)
                    } else if highlighted {
                        Text("Highlighted in gold")
                            .font(.subheadline)
                            .foregroundStyle(Color.ribbonSage)
                    }
                }
                .multilineTextAlignment(.leading)
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .disabled(verse == nil)
            if section == .saved {
                Button { state.toggleSaved(id) } label: {
                    Image(systemName: "bookmark.fill")
                        .foregroundStyle(Color.ribbonRed)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .padding(4)
                .accessibilityLabel("Remove \(reference) from saved verses")
            } else {
                RibbonIcon(section.icon, size: 20)
                    .foregroundStyle(Color.ribbonRed)
                    .padding(16)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            }
        }
        .background(Color.ribbonPaper, in: .rect(cornerRadius: 18))
    }
}
