import Testing
@testable import LooseEnds

/// The marking of the contents index (#476, #583).
@Suite("Contents index") struct ContentsIndexTests {
    @Test("The Start line is marked while no view is open; a view's line only while that view is (#583)")
    @MainActor func startLineMarking() {
        let start = IndexLine(id: "viewRow_start", title: "Start", count: 0, opensStart: true) {}
        let due = IndexLine(id: "viewRow_due", title: "Due", count: 4, target: .system(.due)) {}

        #expect(ContentsIndex.isOpen(start, selected: nil))
        #expect(!ContentsIndex.isOpen(start, selected: .system(.due)))
        #expect(ContentsIndex.isOpen(due, selected: .system(.due)))
        #expect(!ContentsIndex.isOpen(due, selected: nil))
        #expect(!ContentsIndex.isOpen(due, selected: .system(.next)))
    }
}

/// Entries the user switched off stand under "N more" (#1015, draft A).
@Suite("Contents index choice (#1015)") struct ContentsIndexChoiceTests {
    @MainActor private func line(_ kind: ViewKind, count: Int = 1) -> IndexLine {
        IndexLine(id: "viewRow_\(kind.rawValue)", title: kind.rawValue, count: count, target: .system(kind)) {}
    }

    @MainActor private func tags(words: Int = 2) -> IndexLine {
        IndexLine(id: "contextsToggle", title: "Tags", count: 3,
                  words: (0..<words).map { IndexWord(id: "chip_\($0)", name: "Tag \($0)", count: 1, target: .catalog(.tags)) },
                  target: .catalog(.tags)) {}
    }

    @MainActor private func start() -> IndexLine {
        IndexLine(id: "viewRow_start", title: "Start", count: 4, opensStart: true) {}
    }

    /// Start, Next up, Due and Waiting (no old task: Old is missing, as today), Tags, All open and Completed.
    @MainActor private func groups(withTags: Bool = true) -> [[IndexLine]] {
        [[start(), line(.next, count: 2), line(.due, count: 4), line(.waiting)],
         withTags ? [tags()] : [],
         [line(.open, count: 9), line(.done, count: 12)]].filter { !$0.isEmpty }
    }

    private func ids(_ groups: [[IndexLine]]) -> [[String]] { groups.map { $0.map(\.id) } }

    @Test("Nothing hidden: the groups stand as given and nothing is counted (AC-1)")
    @MainActor func nothingHidden() {
        let arranged = ContentsIndex.arrange(groups(), settings: .standard, keep: nil, expanded: false)
        #expect(ids(arranged.groups) == ids(groups()))
        #expect(arranged.hiddenCount == 0)
    }

    @Test("A hidden rare view without a task is missing as today and not counted (AC-5)")
    @MainActor func emptyRareViewNotCounted() {
        let arranged = ContentsIndex.arrange(groups(), settings: IndexSettings(stored: ["old", "waiting"]),
                                             keep: nil, expanded: false)
        #expect(arranged.hiddenCount == 1, "only Waiting is hidden; Old has no task and is not there at all")
        #expect(!arranged.groups.flatMap { $0 }.contains { $0.id == "viewRow_waiting" })
    }

    @Test("Both lines of the third group hidden: the group goes (AC-11)")
    @MainActor func emptyGroupGoes() {
        let arranged = ContentsIndex.arrange(groups(), settings: IndexSettings(stored: ["open", "done"]),
                                             keep: nil, expanded: false)
        #expect(arranged.groups.count == 2)
        #expect(arranged.hiddenCount == 2)
        #expect(arranged.groups.allSatisfy { !$0.isEmpty })
    }

    @Test("Tags off and hidden: not there, not counted (AC-6)")
    @MainActor func tagsOffNotCounted() {
        let arranged = ContentsIndex.arrange(groups(withTags: false), settings: IndexSettings(stored: ["tags"]),
                                             keep: nil, expanded: false)
        #expect(arranged.hiddenCount == 0)
    }

    @Test("A hidden Tags line takes its words along and brings them back expanded (AC-7)")
    @MainActor func tagsTakeTheirWords() {
        let settings = IndexSettings(stored: ["tags"])
        let folded = ContentsIndex.arrange(groups(), settings: settings, keep: nil, expanded: false)
        #expect(!folded.groups.flatMap { $0 }.contains { $0.id == "contextsToggle" })
        #expect(folded.groups.flatMap { $0 }.flatMap(\.words).isEmpty)
        let open = ContentsIndex.arrange(groups(), settings: settings, keep: nil, expanded: true)
        #expect(open.groups.flatMap { $0 }.first { $0.id == "contextsToggle" }?.words.count == 2)
        #expect(open.hiddenCount == 1, "the count stays while expanded")
    }

    @Test("Expanded: the hidden lines stand at their place in their group (AC-8)")
    @MainActor func expandedKeepsPlaces() {
        let arranged = ContentsIndex.arrange(groups(), settings: IndexSettings(stored: ["due", "done"]),
                                             keep: nil, expanded: true)
        #expect(ids(arranged.groups) == ids(groups()))
        #expect(arranged.hiddenCount == 2)
    }

    @Test("The open view stays at its place and is not counted (AC-10)")
    @MainActor func openViewStays() {
        let arranged = ContentsIndex.arrange(groups(), settings: IndexSettings(stored: ["due", "done"]),
                                             keep: .system(.due), expanded: false)
        #expect(arranged.groups.flatMap { $0 }.contains { $0.id == "viewRow_due" })
        #expect(arranged.hiddenCount == 1)
    }

    @Test("Start is never hidden, and the visible lines keep their numbers (AC-2, AC-13)")
    @MainActor func numbersUnchanged() {
        let every = IndexSettings(stored: IndexEntry.allCases.map(\.rawValue))
        let arranged = ContentsIndex.arrange(groups(), settings: every, keep: nil, expanded: false)
        #expect(ids(arranged.groups) == [["viewRow_start"]])
        #expect(arranged.groups.first?.first?.count == 4)
        let some = ContentsIndex.arrange(groups(), settings: IndexSettings(stored: ["next"]), keep: nil, expanded: false)
        let counts = Dictionary(uniqueKeysWithValues: some.groups.flatMap { $0 }.map { ($0.id, $0.count) })
        #expect(counts["viewRow_due"] == 4)
        #expect(counts["viewRow_open"] == 9)
        #expect(counts["viewRow_done"] == 12)
    }
}
