import SwiftUI
import BibleFeedKit

/// One book from bible_books.json.
struct BibleBook: Decodable, Identifiable, Hashable {
    let id: String
    let order: Int
    let name: String
    let testament: String
    let group: String
    let chapters: Int
    let canon: String

    var isOldTestament: Bool { testament == "Old" }
    var isDeuterocanon: Bool { canon == "deuterocanonical" }

    /// "Psalm 46", not "Psalms 46".
    func title(chapter: Int) -> String {
        "\(id == "PSA" ? "Psalm" : name) \(chapter)"
    }

    /// CPDV follows the Vulgate, where Esther and Daniel run longer.
    func chapterCount(in translation: Translation) -> Int {
        guard translation == .cpdv else { return chapters }
        switch id {
        case "EST": return 16
        case "DAN": return 14
        default: return chapters
        }
    }

    var blurb: String { BibleLibrary.blurbs[id] ?? "" }
}

/// A row of books on the Bible tab.
struct BibleShelf: Identifiable, Hashable {
    let id: String
    let title: String
    let isOldTestament: Bool
    let color: UInt32
    let books: [BibleBook]
}

enum BibleLibrary {
    static let books: [BibleBook] = {
        struct File: Decodable { let books: [BibleBook] }
        guard let url = Bundle.main.url(forResource: "bible_books", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data) else {
            assertionFailure("bible_books.json is missing or invalid")
            return []
        }
        return file.books.sorted { $0.order < $1.order }
    }()

    private static let byID = Dictionary(uniqueKeysWithValues: books.map { ($0.id, $0) })

    static func book(_ id: String) -> BibleBook? { byID[id] }

    private static let allShelves = makeShelves(withDeuterocanon: true)
    private static let protestantShelves = makeShelves(withDeuterocanon: false)

    /// The shelves for a translation. The Catholic books only show in CPDV.
    static func shelves(for translation: Translation) -> [BibleShelf] {
        translation == .cpdv ? allShelves : protestantShelves
    }

    private static func makeShelves(withDeuterocanon: Bool) -> [BibleShelf] {
        let layout: [(String, String, Bool, UInt32, [String])] = [
            ("law", "The Law", true, 0x7A5A34, ["Pentateuch"]),
            ("history", "History", true, 0x3F5F6B, ["Historical"]),
            ("wisdom", "Wisdom & Poetry", true, 0x7E2F2B, ["Wisdom"]),
            ("major", "Major Prophets", true, 0x5B4B86, ["Major Prophets"]),
            ("minor", "Minor Prophets", true, 0x6B5A8C, ["Minor Prophets"]),
            ("deutero", "Deuterocanon", true, 0x8A6A3E, ["Deuterocanon"]),
            ("gospels", "Gospels & Acts", false, 0x2F4A72, ["Gospels", "Historical"]),
            ("paul", "Paul's Letters", false, 0x3F5A45, ["Pauline Epistles"]),
            ("letters", "Letters & Revelation", false, 0x2F6B66, ["General Epistles", "Prophecy"]),
        ]
        return layout.compactMap { id, title, isOld, color, groups in
            let shelfBooks = books.filter {
                $0.isOldTestament == isOld && groups.contains($0.group)
                    && (!$0.isDeuterocanon || withDeuterocanon)
            }
            guard !shelfBooks.isEmpty else { return nil }
            return BibleShelf(id: id, title: title, isOldTestament: isOld, color: color, books: shelfBooks)
        }
    }

    private static let shelfByBook: [String: BibleShelf] = Dictionary(
        allShelves.flatMap { shelf in shelf.books.map { ($0.id, shelf) } },
        uniquingKeysWith: { first, _ in first })

    static func shelf(containing bookID: String) -> BibleShelf? {
        shelfByBook[bookID]
    }

    /// The cover color of each book: its shelf's color, a shade lighter or
    /// darker by position so neighbours don't blend.
    private static let covers: [String: Color] = {
        let shades: [Double] = [0, 0.1, -0.08, 0.16, -0.04]
        var result: [String: Color] = [:]
        for shelf in allShelves {
            for (index, book) in shelf.books.enumerated() {
                result[book.id] = Color(rgb: shelf.color, shade: shades[index % shades.count])
            }
        }
        return result
    }()

    static func coverColor(for bookID: String) -> Color {
        covers[bookID] ?? Color.theme.accent
    }

    /// The book after this one in reading order, within the translation.
    static func book(after id: String, in translation: Translation) -> BibleBook? {
        let list = books.filter { !$0.isDeuterocanon || translation == .cpdv }
        guard let index = list.firstIndex(where: { $0.id == id }), index + 1 < list.count else { return nil }
        return list[index + 1]
    }

    static func book(before id: String, in translation: Translation) -> BibleBook? {
        let list = books.filter { !$0.isDeuterocanon || translation == .cpdv }
        guard let index = list.firstIndex(where: { $0.id == id }), index > 0 else { return nil }
        return list[index - 1]
    }

    static let blurbs: [String: String] = [
        "GEN": "Creation, the first families and God's promise to Abraham",
        "EXO": "Freedom from Egypt and the covenant at Sinai",
        "LEV": "How a holy God lives among his people",
        "NUM": "Forty years in the wilderness, step by step",
        "DEU": "Moses' last words before the promised land",
        "JOS": "Crossing the Jordan and settling the land",
        "JDG": "Cycles of falling away and rescue",
        "RUT": "Loyal love that finds a home",
        "1SA": "Samuel, Saul and the young David",
        "2SA": "David's reign, its glory and its cost",
        "1KI": "Solomon's wisdom and a kingdom divided",
        "2KI": "Kings, prophets and the road to exile",
        "1CH": "Israel's story retold around David",
        "2CH": "The temple and the kings of Judah",
        "EZR": "Coming home and rebuilding the temple",
        "NEH": "Rebuilding the walls of Jerusalem",
        "EST": "A queen's courage saves her people",
        "JOB": "Faith that holds through suffering",
        "PSA": "Songs and prayers for every season of the heart",
        "PRO": "Wise sayings for everyday life",
        "ECC": "Searching for meaning under the sun",
        "SNG": "A song of love between two people",
        "ISA": "Comfort, judgment and the coming servant",
        "JER": "A weeping prophet and a new covenant",
        "LAM": "Grief over a fallen city, and hope",
        "EZK": "Visions of glory and dry bones made alive",
        "DAN": "Faithful in exile, and visions of kingdoms",
        "HOS": "A love that keeps coming back",
        "JOL": "A call to return, and the promised Spirit",
        "AMO": "Justice rolling down like waters",
        "OBA": "A short word against pride",
        "JON": "A runaway prophet and a merciful God",
        "MIC": "Do justly, love mercy, walk humbly",
        "NAM": "The fall of Nineveh",
        "HAB": "Honest questions, and living by faith",
        "ZEP": "The day of the Lord, and singing over his people",
        "HAG": "Put first things first and rebuild",
        "ZEC": "Visions of hope for a returning people",
        "MAL": "The last word before the long silence",
        "MAT": "Jesus the promised King and his teaching",
        "MRK": "The fast-moving story of Jesus",
        "LUK": "Jesus' care for the lost and the least",
        "JHN": "That you may believe and have life",
        "ACT": "The Spirit comes and the church spreads",
        "ROM": "The good news of grace, laid out in full",
        "1CO": "A divided church and the way of love",
        "2CO": "Strength in weakness",
        "GAL": "Freedom in Christ",
        "EPH": "One body, chosen and loved",
        "PHP": "Joy in every circumstance",
        "COL": "Christ above all",
        "1TH": "Encouragement while waiting for his return",
        "2TH": "Standing firm until the end",
        "1TI": "Guidance for a young leader",
        "2TI": "Paul's last letter: keep the faith",
        "TIT": "Living well because of grace",
        "PHM": "A plea for a runaway brother",
        "HEB": "Jesus, better than all that came before",
        "JAS": "Faith that shows up in action",
        "1PE": "Hope for those who suffer",
        "2PE": "Grow in grace and remember the promise",
        "1JN": "God is love, so love one another",
        "2JN": "Walk in truth and love",
        "3JN": "A thank-you for faithful hospitality",
        "JUD": "Contend for the faith",
        "REV": "The Lamb wins and all things are made new",
        "TOB": "A journey, an angel and a family healed",
        "JDT": "A widow's courage saves her city",
        "WIS": "Wisdom as God's gift and guide",
        "SIR": "Practical wisdom from a teacher in Jerusalem",
        "BAR": "Confession and hope in exile",
        "1MA": "The Maccabees fight for their faith",
        "2MA": "Martyrs and the hope of resurrection",
    ]
}

/// Whole-chapter text, one small file per book and translation, built by
/// tools/build_bible_text.py. Books load on first use and stay cached.
@MainActor
enum BibleText {
    private static var cache: [String: [[String]]] = [:]

    static func chapters(of bookID: String, in translation: Translation) -> [[String]] {
        let key = "\(translation.rawValue)_\(bookID)"
        if let cached = cache[key] { return cached }
        guard let url = Bundle.main.url(forResource: "bible_\(key)", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let chapters = try? JSONDecoder().decode([[String]].self, from: data) else {
            return []
        }
        if cache.count > 6 { cache.removeAll() }
        cache[key] = chapters
        return chapters
    }

    static func verses(of bookID: String, chapter: Int, in translation: Translation) -> [String] {
        let all = chapters(of: bookID, in: translation)
        guard chapter >= 1, chapter <= all.count else { return [] }
        return all[chapter - 1]
    }

    /// The first words of a chapter, without a psalm's heading ("To the
    /// chief Musician, A Psalm of David." and the like), which would make
    /// every psalm open the same way. KJV and BSB put the heading at the
    /// start of verse 1; CPDV often gives it a verse or two of its own.
    static func openingLine(of verses: [String], afterTitle: Bool = false, depth: Int = 0) -> String {
        guard var text = verses.first else { return "" }
        // Words like "When" only continue a heading inside the same verse; a
        // new verse continues one only when it starts in lower case.
        var strippedTitle = false
        func isHeading(_ sentence: String) -> Bool {
            titleStarts.contains { sentence.hasPrefix($0) }
                || (strippedTitle && followStarts.contains { sentence.hasPrefix($0) })
                || ((strippedTitle || afterTitle) && sentence.first?.isLowercase == true)
                || sentence.unicodeScalars.first.map { (0x05D0...0x05EA).contains($0.value) } == true
        }
        while let end = text.range(of: #"[.?!] "#, options: .regularExpression)
                ?? (text.hasSuffix(".") || text.hasSuffix("?") ? text.index(before: text.endIndex)..<text.endIndex : nil) {
            let sentence = String(text[..<end.lowerBound])
            guard sentence.count < 260, isHeading(sentence) else { break }
            strippedTitle = true
            text = String(text[end.upperBound...]).trimmingCharacters(in: .whitespaces)
        }
        // A heading with no full stop, or one that runs on into the next verse.
        let runsOn = !text.isEmpty && isHeading(text) && (text.hasSuffix(",") || !text.contains(". "))
        if (text.isEmpty || runsOn), verses.count > 1, depth < 2 {
            return openingLine(of: Array(verses.dropFirst()), afterTitle: true, depth: depth + 1)
        }
        return text
    }

    private static let titleStarts = [
        "To the chief Musician", "For the choirmaster", "A Psalm", "A psalm", "A Song", "A song", "A Prayer",
        "A prayer", "A Maschil", "Maschil", "Michtam", "A Michtam", "A Miktam", "A Maskil", "Shiggaion",
        "A Shiggaion", "Unto the end", "Of David", "Of the sons", "Of Asaph", "Of Solomon", "A Canticle",
        "The understanding", "Alleluia", "For the First Sabbath", "In finem", "A Contemplation", "The Praise of",
        "This is to David", "Praise of a Canticle", "In parts", "In verses", "The inscription", "May you not destroy",
        "David’s Psalm", "For the octave", "May you not be corrupted", "The testimony of",
    ]

    private static let followStarts = [
        "When ", "Upon ", "According to", "On ", "For ", "Of ", "To ", "A ", "Concerning", "In ", "With ",
    ]

    private struct Location: Decodable { let chapter: Int; let verse: Int }

    private static let cpdvMap: [String: Location] = {
        guard let url = Bundle.main.url(forResource: "cpdv_verse_map", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: Location].self, from: data)) ?? [:]
    }()

    /// Where a verse sits in a translation. CPDV numbers some books (the
    /// Psalms most of all) differently; the map covers the verses the app
    /// shows on Today.
    static func locate(book: String, chapter: Int, verse: Int, in translation: Translation) -> (chapter: Int, verse: Int) {
        guard translation == .cpdv, let spot = cpdvMap["\(book).\(chapter).\(verse)"] else {
            return (chapter, verse)
        }
        return (spot.chapter, spot.verse)
    }
}

/// Where the Bible tab should go: set from Today, read by the tab.
@MainActor @Observable
final class BibleNavigator {
    var path: [BibleRoute] = []
    private(set) var openRequests = 0

    func open(book: String, chapter: Int, verse: Int?) {
        path = [.chapter(book: book, chapter: chapter, verse: verse)]
        openRequests += 1
    }
}

enum BibleRoute: Hashable {
    /// `verse` is highlighted, in the app's usual (KJV) numbering.
    case chapter(book: String, chapter: Int, verse: Int?)
    case shelf(String)
    case search
}

extension Color {
    /// The highlight behind a verse opened from Today.
    static let verseHighlight = Color(light: 0xF7E7C9, dark: 0x4A3B22)
    static let coverGold = Color(red: 0.914, green: 0.812, blue: 0.604)

    init(rgb: UInt32, shade: Double) {
        func channel(_ shift: UInt32) -> Double {
            let value = Double((rgb >> shift) & 0xFF) / 255
            return shade >= 0 ? value + (1 - value) * shade : value * (1 + shade)
        }
        self.init(red: channel(16), green: channel(8), blue: channel(0))
    }
}
