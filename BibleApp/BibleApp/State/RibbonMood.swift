import Foundation
import BibleFeedKit

struct RibbonMood: Identifiable, Hashable {
    let name: String
    let topic: Topic
    let headline: String
    let verseIDs: [String]
    let prayerTitle: String
    let prayer: String
    var id: String { name }

    static let all = [
        RibbonMood(name: "Anxious", topic: .anxiety, headline: "For an anxious heart",
                   verseIDs: ["PSA.23.2", "PSA.46.1", "ISA.41.10", "1PE.5.7"],
                   prayerTitle: "Letting go of worry",
                   prayer: "I give You the worry I keep returning to. Guide me to still waters and help me take one step at a time."),
        RibbonMood(name: "Grieving", topic: .grief, headline: "In a time of grief",
                   verseIDs: ["MAT.11.28", "PSA.23.4", "REV.21.4", "JHN.11.35"],
                   prayerTitle: "Holding space for loss",
                   prayer: "Hold me close as I miss someone dear. Let me find comfort in the memories we shared."),
        RibbonMood(name: "Doubting", topic: .doubt, headline: "When you have doubts",
                   verseIDs: ["HEB.11.1", "1CO.13.12", "MRK.9.24", "ISA.26.4"],
                   prayerTitle: "In my uncertainty",
                   prayer: "Meet me in my questions. Give me courage to bring them to You honestly."),
        RibbonMood(name: "Thankful", topic: .gratitude, headline: "For a thankful heart",
                   verseIDs: ["PSA.118.24", "PHP.1.3", "PSA.103.1", "2CO.9.15"],
                   prayerTitle: "A grateful heart",
                   prayer: "Thank You for the people and small gifts I often overlook. Help me share that goodness."),
        RibbonMood(name: "Weary", topic: .strength, headline: "When you feel weary",
                   verseIDs: ["PHP.4.13", "PSA.121.2", "ROM.12.12", "ISA.40.31"],
                   prayerTitle: "Strength for today",
                   prayer: "Give me strength for the next step and the grace to rest when I need to."),
        RibbonMood(name: "Lost", topic: .guidance, headline: "When you feel lost",
                   verseIDs: ["PSA.119.105", "PRO.3.5", "PSA.25.4", "PSA.37.5"],
                   prayerTitle: "Finding direction",
                   prayer: "When I cannot see the way forward, give me light for the next step."),
        RibbonMood(name: "Restless", topic: .peace, headline: "When you need peace",
                   verseIDs: ["PSA.23.1", "JHN.14.27", "PSA.46.10", "PHP.4.7"],
                   prayerTitle: "A little stillness",
                   prayer: "Quiet the noise around me and bring my attention back to Your presence."),
        RibbonMood(name: "Discouraged", topic: .hope, headline: "For a new hope",
                   verseIDs: ["LAM.3.23", "PSA.23.6", "PSA.56.3", "NUM.6.24"],
                   prayerTitle: "Room for hope",
                   prayer: "Let me see a little hope even when the road ahead feels long."),
        RibbonMood(name: "Lonely", topic: .love, headline: "When you feel alone",
                   verseIDs: ["1JN.4.8", "PRO.17.17", "1CO.13.13", "JHN.15.13"],
                   prayerTitle: "Feeling connected",
                   prayer: "Help me remember I am loved and give me the courage to reach out."),
        RibbonMood(name: "Guilty", topic: .forgiveness, headline: "When you need grace",
                   verseIDs: ["HEB.8.12", "PSA.51.17", "PSA.51.10", "MAT.5.7"],
                   prayerTitle: "Starting again",
                   prayer: "Forgive my mistakes and show me how to make things right."),
        RibbonMood(name: "Aimless", topic: .purpose, headline: "When you seek purpose",
                   verseIDs: ["MAT.5.14", "ECC.3.1", "GEN.1.1", "PSA.19.1"],
                   prayerTitle: "One small step",
                   prayer: "Help me see one small way I can serve someone today."),
        RibbonMood(name: "Unworthy", topic: .worth, headline: "A reminder of your worth",
                   verseIDs: ["MAT.10.31", "PSA.139.14", "PSA.139.17", "PSA.3.3"],
                   prayerTitle: "Remembering my worth",
                   prayer: "Help me receive the love You offer, even when I feel unworthy."),
    ]
}
