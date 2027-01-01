import SwiftData
import Foundation
import BibleFeedKit

struct ListeningLink: Equatable {
    enum Kind: String {
        case daily, chapter, verse, prayer, guided, episode
        var title: String {
            switch self {
            case .daily: "Daily session"
            case .chapter: "KJV chapter"
            case .verse: "KJV verse"
            case .prayer: "Prayer"
            case .guided: "Guided reflection"
            case .episode: "Audio library"
            }
        }
    }
    let kind: Kind
    let key: String
    let title: String
}

@Model final class ListeningEntry {
    var date: Date
    var kind: String
    var key: String
    var title: String
    var seconds: Double

    var link: ListeningLink? {
        guard let type = ListeningLink.Kind(rawValue: kind) else { return nil }
        return ListeningLink(kind: type, key: key, title: title)
    }

    init(_ link: ListeningLink, date: Date, seconds: Double) {
        self.date = date
        kind = link.kind.rawValue
        key = link.key
        title = link.title
        self.seconds = seconds
    }
}

@Model final class SavedSession {
    @Attribute(.unique) var key: String
    var date: Date

    init(_ key: String) {
        self.key = key
        date = .now
    }
}

/// Only commit real playback intervals. Keep writes outside the view tree,
/// including when the screen is locked or a queue advances automatically.
final class ListeningLog {
    private var context: ModelContext?
    private var clock = ListeningClock()
    private var active: ListeningLink?
    private var entry: ListeningEntry?
    private var pending = 0.0

    func update(_ link: ListeningLink?, playing: Bool, flush: Bool = false) {
        if context == nil, let container = try? SharedModelContainer.open() {
            context = ModelContext(container)
        }
        guard let context else { return }
        let now = Date.now
        let running = playing && link != nil
        let delta = clock.update(playing: running, at: ProcessInfo.processInfo.systemUptime)
        if let active, delta > 0 {
            let calendar = Calendar.current
            var start = now.addingTimeInterval(-delta)
            while start < now {
                let boundary = calendar.dateInterval(of: .day, for: start)?.end ?? now
                let end = boundary > start ? min(boundary, now) : now
                if let entry, !calendar.isDate(entry.date, inSameDayAs: start) {
                    commit()
                    self.entry = nil
                }
                if entry == nil {
                    let row = ListeningEntry(active, date: start, seconds: 0)
                    entry = row
                    context.insert(row)
                }
                pending += end.timeIntervalSince(start)
                start = end
            }
        }
        if flush || !running || pending >= 5 || link != active { commit() }
        if active != link { entry = nil }
        active = link
    }

    private func commit() {
        guard let context, let entry, pending > 0 else { return }
        entry.seconds += pending
        pending = 0
        do { try context.save() }
        catch {
            context.rollback()
            self.entry = nil
            AudioPlayer.shared.alertMessage = "Your listening history couldn’t be saved."
        }
    }
}
