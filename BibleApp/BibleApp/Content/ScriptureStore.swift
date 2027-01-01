import Foundation
import BibleFeedKit

typealias ScriptureVerse = BibleFeedKit.ScriptureVerse
typealias ScriptureBook = BibleFeedKit.ScriptureBook

@Observable
final class ScriptureStore {
    private(set) var library: ScriptureLibrary?
    private(set) var loadFailed = false

    @ObservationIgnored private var pending: Task<Bool, Never>?
    @ObservationIgnored private var selection: Task<Void, Never>?
    private(set) var preparing: Translation?
    var editionFailed = false

    nonisolated private static func read(_ name: String) throws -> Data {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Data(contentsOf: url, options: .mappedIfSafe)
    }

    func load(for state: UserState) async {
        guard library == nil else { return }
        loadFailed = false
        var required: Set<Translation> = [.kjv, state.preferredTranslation]
        // Local-only Catholic addresses may occur even after switching back to KJV.
        if [state.savedIDs, state.readingHistory, state.highlightIDs, Array(state.notes.keys), [state.lastReadID]]
            .contains(where: { $0.contains { $0.hasPrefix("CPDV.") } }) {
            required.insert(.cpdv)
        }
        do {
            library = try await Task.detached(priority: .userInitiated) { [required] in
                try ScriptureLibrary(loading: required, read: Self.read)
            }.value
        } catch {
            loadFailed = true
        }
    }

    // Serialize additions so two requests cannot overwrite one another's snapshot.
    func prepare(_ edition: Translation) async -> Bool {
        while let pending {
            if library?.contains(edition) == true { return true }
            _ = await pending.value
        }
        guard let current = library else { return false }
        if current.contains(edition) { return true }
        preparing = edition
        let task = Task {
            defer { self.pending = nil; self.preparing = nil }
            do {
                self.library = try await Task.detached(priority: .userInitiated) {
                    try current.adding(edition, read: Self.read)
                }.value
                return true
            } catch {
                self.editionFailed = true
                return false
            }
        }
        pending = task
        return await task.value
    }

    func select(_ edition: Translation, apply: @escaping (Translation) -> Void) {
        selection?.cancel()
        if library?.contains(edition) == true { apply(edition); return }
        selection = Task { [weak self] in
            guard let self, await prepare(edition), !Task.isCancelled else { return }
            apply(edition)
            selection = nil
        }
    }

    func books(for translation: Translation) -> [ScriptureBook] {
        library?.books(for: translation) ?? []
    }

    func verse(_ id: String, translation: Translation) -> ScriptureVerse? {
        if let selected = library?.verse(id, translation: translation), !selected.text.isEmpty {
            return selected
        }
        // Preserve a bookmark outside the cross-edition map. The returned
        // verse carries its own edition label, also checked by the reader.
        guard !id.hasPrefix("CPDV.") else { return nil }
        for fallback in [Translation.bsb, .kjv] where fallback != translation {
            if let verse = library?.verse(id, translation: fallback), !verse.text.isEmpty {
                return verse
            }
        }
        return nil
    }

    func chapterSummary(book: String, number: Int, translation: Translation) -> (first: ScriptureVerse, count: Int)? {
        library?.chapterSummary(book: book, number: number, translation: translation)
    }

    func chapter(book: String, number: Int, translation: Translation) -> [ScriptureVerse] {
        library?.chapter(book: book, number: number, translation: translation) ?? []
    }

    func search(_ query: String, translation: Translation) async -> [ScriptureVerse] {
        await library?.search(query, translation: translation) ?? []
    }
}

