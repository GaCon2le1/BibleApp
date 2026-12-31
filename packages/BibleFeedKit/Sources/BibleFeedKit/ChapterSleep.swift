/// A timer applies to a listening session, independent of the reader's presentation.
public enum ChapterSleep: Equatable, Sendable {
    case off
    case minutes(Int)
    case endOfChapter

    public static let presets = [5, 15, 30, 60]

    public func continuesAfterChapter(autoplay: Bool, remaining: Double?) -> Bool {
        switch self {
        case .off: autoplay
        case .endOfChapter: false
        case .minutes: (remaining ?? 0) > 0
        }
    }
}

extension ScriptureLibrary {
    public func nextKJVChapter(book: String, chapter: Int) -> ScriptureVerse? {
        let catalog = books(for: .kjv)
        guard let index = catalog.firstIndex(where: { $0.id == book }),
              (1...catalog[index].chapters).contains(chapter) else { return nil }
        if chapter < catalog[index].chapters {
            return verse("\(book).\(chapter + 1).1", translation: .kjv)
        }
        guard catalog.indices.contains(index + 1) else { return nil }
        return verse("\(catalog[index + 1].id).1.1", translation: .kjv)
    }
}
