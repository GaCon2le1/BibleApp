struct FaithJourney: Identifiable {
    let title: String
    let artwork: String
    let readings: [(id: String, prompt: String)]

    var id: String { title }
    var isNight: Bool { artwork == "RibbonNight" }

    func completed(in state: UserState) -> Int {
        min(readings.count, max(0, state.journeyProgress[title] ?? 0))
    }

    func actionTitle(completed: Int) -> String {
        if completed == readings.count { return "Review" }
        return completed == 0 ? "Start" : "Continue"
    }

    static let peace = FaithJourney(
        title: "Finding Peace",
        artwork: "RibbonSea",
        readings: [
            ("PSA.23.1", "What do you already have enough of?"),
            ("MAT.11.28", "What burden could you set down?"),
            ("PSA.23.2", "Where could you make room for quiet today?"),
            ("JHN.14.27", "When have you felt peace in a difficult moment?"),
            ("PSA.46.10", "What would it mean to be still for one minute?"),
            ("1PE.5.7", "Which worry will you entrust to God?"),
            ("PHP.4.7", "What will help you return to peace?")
        ]
    )

    static let all = [
        peace,
        FaithJourney(
            title: "A grateful heart",
            artwork: "RibbonDawn",
            readings: [
                ("PSA.118.24", "What small thing made today worth remembering?"),
                ("PHP.1.3", "Whose name comes to mind as you give thanks?"),
                ("PSA.103.1", "What good thing have you taken for granted?"),
                ("2CO.9.15", "What gift do you find hard to put into words?"),
                ("NUM.6.24", "Who might need your blessing today?"),
                ("PRO.17.17", "When did a friend show up for you?"),
                ("PSA.23.6", "What kindness can you carry into next week?")
            ]
        ),
        FaithJourney(
            title: "Courage after dark",
            artwork: "RibbonNight",
            readings: [
                ("PSA.56.3", "What frightens you most today?"),
                ("PSA.46.1", "Where do you turn when you need help?"),
                ("PSA.23.4", "Who has walked beside you in a difficult time?"),
                ("ISA.41.10", "What reminder of support can you carry today?"),
                ("PHP.4.13", "Where have you found unexpected strength?"),
                ("ISA.40.31", "What is one brave step you can take?"),
                ("PSA.121.2", "Who could you encourage this week?")
            ]
        )
    ]

    static func active(in state: UserState) -> FaithJourney {
        all.first { $0.title == state.activeJourney } ?? peace
    }
}
