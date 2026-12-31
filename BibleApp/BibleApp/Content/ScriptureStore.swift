import Foundation
import BibleFeedKit

typealias ScriptureVerse = BibleFeedKit.ScriptureVerse
typealias ScriptureBook = BibleFeedKit.ScriptureBook

@Observable
final class ScriptureStore {
    private(set) var library: ScriptureLibrary?
    private(set) var loadFailed = false

    func load() async {
        guard library == nil else { return }
        loadFailed = false
        do {
            library = try await Task.detached(priority: .userInitiated) {
                try ScriptureLibrary { name in
                    guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
                        throw CocoaError(.fileNoSuchFile)
                    }
                    return try Data(contentsOf: url, options: .mappedIfSafe)
                }
            }.value
        } catch {
            loadFailed = true
            print("Offline Scripture unavailable: \(error)")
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

    func chapter(book: String, number: Int, translation: Translation) -> [ScriptureVerse] {
        library?.chapter(book: book, number: number, translation: translation) ?? []
    }

    func search(_ query: String, translation: Translation) async -> [ScriptureVerse] {
        await library?.search(query, translation: translation) ?? []
    }
}

