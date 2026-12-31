import SwiftUI

enum FaithCollection: String, CaseIterable, Identifiable {
    case saved = "Saved verses"
    case notes = "Notes & highlights"
    case history = "Reading history"

    var id: Self { self }

    var icon: String {
        switch self {
        case .saved: "save"
        case .notes: "note"
        case .history: "past"
        }
    }

    var tint: Color {
        switch self {
        case .saved: .ribbonRed
        case .notes: Color(hex: 0x8B621E)
        case .history: .ribbonSage
        }
    }

    var background: Color {
        switch self {
        case .saved: Color(hex: 0xF4E5E0)
        case .notes: Color(hex: 0xEFE8D4)
        case .history: Color(hex: 0xE1ECE4)
        }
    }

    var emptyMessage: String {
        switch self {
        case .saved: "Tap the bookmark on a verse to keep it here."
        case .notes: "Select a verse in the Bible to add a note or a highlight."
        case .history: "Open a chapter to start your reading history."
        }
    }

    func ids(in state: UserState) -> [String] {
        switch self {
        case .saved:
            return Array(state.savedIDs.reversed())
        case .notes:
            // Show each verse once even when it has both a note and a highlight.
            var remaining = Set(state.notes.keys).union(state.highlightIDs)
            let recent = state.readingHistory.filter { remaining.remove($0) != nil }
            return recent + remaining.sorted()
        case .history:
            return state.readingHistory
        }
    }
}
