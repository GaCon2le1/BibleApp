import Foundation

/// One reflection per local day and canonical verse, even if the edition changes.
public enum ReflectionPrompt {
    public static func key(for id: String, on date: Date, calendar: Calendar = .current) -> String {
        "\(TodayClock.day(date, calendar: calendar)).\(id)"
    }

    public static func question(for verse: VerseIndexEntry?, mood: Topic?, on date: Date,
                                calendar: Calendar = .current) -> String {
        if let verse, let question = passages[verse.id], mood.map(verse.topics.contains) ?? true {
            return question
        }
        let topic = mood ?? verse?.topics.first
        let options = topic.map(questions) ?? [
            "Which words from this verse would you like to carry into your day?",
            "What would it look like to put this verse into practice today?",
            "What would you like to ask God after reading this passage?"
        ]
        let seed = TodayClock.day(date, calendar: calendar) + (verse?.verse ?? 0)
        return options[(seed % options.count + options.count) % options.count]
    }

    private static let passages = [
        "PSA.23.2": "What is one worry you can leave with God as you picture the quiet waters?",
        "PSA.46.1": "Where could you turn for shelter in the middle of what you are facing?",
        "ISA.41.10": "What would you try today if you knew you were not facing it alone?",
        "1PE.5.7": "Which concern would you like to put into God’s hands today?",
        "MAT.11.28": "What have you been carrying that you would like to set down for a while?",
        "PSA.23.4": "Who has walked beside you through a dark stretch of your life?",
        "JHN.11.35": "What does it mean to you that Jesus wept for His friend?",
        "HEB.11.1": "What are you hoping for that you cannot see yet?",
        "PSA.118.24": "What small part of this particular day are you glad to have experienced?",
        "PHP.4.13": "Where do you need strength to face your circumstances as they are?",
        "PSA.119.105": "If you had enough light for just one step, what would that step be?",
        "PSA.23.1": "Where in your life have you felt cared for recently?",
        "LAM.3.23": "What would a fresh start look like for you this morning?",
        "1JN.4.8": "When did someone’s kindness help you understand God’s love?",
        "HEB.8.12": "What would you be able to let go of if you trusted that you were forgiven?",
        "MAT.5.14": "Whose day could be a little brighter because of one thing you do?",
        "MAT.10.31": "What part of yourself do you wish you could see through God’s eyes?"
    ]

    private static func questions(_ topic: Topic) -> [String] {
        switch topic {
        case .anxiety: [
            "Which worry feels loudest today, and what would you like to tell God about it?",
            "What can you do about this concern today, and what can wait?",
            "Who could sit with you while you wait for an answer?",
            "What in this verse helps you breathe a little more slowly?",
            "When has a fear felt smaller after you shared it?"
        ]
        case .grief: [
            "What memory would you like to keep close today?",
            "What do you wish someone understood about your loss?",
            "What words would you like to say to the person you miss?",
            "What kind of company would feel comforting right now?",
            "Where did you find a little gentleness today?"
        ]
        case .doubt: [
            "What question does this verse bring up for you?",
            "Which part of this passage feels hardest to trust right now?",
            "Who gives you room to ask honest questions?",
            "What would you say to God if you could speak without editing yourself?",
            "When have you found it possible to act in faith while still uncertain?"
        ]
        case .gratitude: [
            "What small gift might you have missed if you had been in a hurry?",
            "Who helped make today easier, and how might you thank them?",
            "Which ordinary part of your routine feels like a gift today?",
            "What did someone do for you recently that you want to remember?",
            "What good thing from today would you like to share with someone?"
        ]
        case .strength: [
            "Which part of today asks the most of you?",
            "Where could you ask someone to share your load?",
            "What has helped you through a tiring season before?",
            "What would it look like to give yourself permission to rest?",
            "Which words here give you courage for the next hour?"
        ]
        case .guidance: [
            "What decision would you like to bring to God today?",
            "Whose wisdom could help you see your next step more clearly?",
            "Which direction feels most consistent with this verse?",
            "What might become clearer if you waited before deciding?",
            "What is one step you can take without knowing how the whole path unfolds?"
        ]
        case .peace: [
            "Where could you make a few quiet minutes for yourself today?",
            "What is making it hard to be still right now?",
            "Which words from this verse would you like to repeat slowly?",
            "What conversation could use a gentler reply?",
            "What could you set aside for a moment of quiet with God?"
        ]
        case .hope: [
            "What is one thing you still hope might change?",
            "What small sign of progress have you noticed recently?",
            "Who has helped you keep going on a difficult day?",
            "What could you try again with a little encouragement?",
            "Which words in this verse would you offer a discouraged friend?"
        ]
        case .love: [
            "Who made you feel welcome when you needed it?",
            "Who comes to mind as you read this verse?",
            "What kind of connection do you miss most today?",
            "What would you like to hear from a friend right now?",
            "Who could use a simple message of care from you?"
        ]
        case .forgiveness: [
            "What would you like to bring honestly before God?",
            "What small step could help repair something that went wrong?",
            "What would accepting mercy change about the way you speak to yourself?",
            "Which words would you like to say differently if you had another chance?",
            "What would a sincere apology sound like in your own words?"
        ]
        case .purpose: [
            "What would make this day feel meaningful to you?",
            "Where could a skill you enjoy meet a need nearby?",
            "Which small commitment would you like to keep today?",
            "What ordinary task could become an act of care?",
            "What feels worth making time for after reading this verse?"
        ]
        case .worth: [
            "What would you tell a friend who felt the way you do right now?",
            "Which kind words about yourself are hard to believe?",
            "What part of yourself are you learning to accept?",
            "Where have you felt valued just for being yourself?",
            "What would change if you let yourself receive care today?"
        ]
        }
    }
}
