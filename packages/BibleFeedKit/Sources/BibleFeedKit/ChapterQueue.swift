import Foundation

/// Each entry is the canonical ID of the first verse in a KJV chapter.
/// A failed load stays in the queue until the player confirms readiness.
public struct ChapterQueue: Equatable, Sendable {
    public private(set) var ids: [String] = []

    public init(_ saved: [String] = []) {
        var seen = Set<String>()
        ids = saved.filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    public mutating func add(_ id: String, next: Bool = false) {
        guard !id.isEmpty else { return }
        if next {
            remove(id)
            ids.insert(id, at: 0)
        } else if !ids.contains(id) {
            ids.append(id)
        }
    }

    public mutating func remove(_ id: String) {
        ids.removeAll { $0 == id }
    }

    public mutating func move(_ positions: IndexSet, to destination: Int) {
        guard (0...ids.count).contains(destination), positions.allSatisfy(ids.indices.contains) else { return }
        let moved = positions.map { ids[$0] }
        let offset = destination - positions.filter { $0 < destination }.count
        for index in positions.reversed() { ids.remove(at: index) }
        ids.insert(contentsOf: moved, at: offset)
    }

    public func upcoming(after id: String, sleep: ChapterSleep, remaining: Double?) -> String? {
        guard sleep.continuesAfterChapter(autoplay: true, remaining: remaining) else { return nil }
        return ids.first { $0 != id }
    }
}
