import Foundation
import SwiftData
import BibleFeedKit

/// Capture the wording the writer saw. Later translation and mood changes
/// must not replace the original passage or question.
@Model
final class JournalEntry {
    @Attribute(.unique) var key: String
    var createdAt: Date
    var verseID: String
    var translation: String
    var reference: String
    var passage: String
    var mood: String?
    var prompt: String
    var response: String

    init(key: String, verse: ScriptureVerse, mood: String?, prompt: String) {
        self.key = key
        createdAt = .now
        verseID = verse.id
        translation = verse.translation.rawValue
        reference = "\(verse.reference) · \(verse.translation.rawValue)"
        passage = verse.text
        self.mood = mood
        self.prompt = prompt
        response = ""
    }
}
