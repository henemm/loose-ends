import Testing
@testable import LooseEnds

/// Which entries of the contents the user sees (#1015, draft A): the rest stands under "N more".
@Suite("Index settings (#1015)") struct IndexSettingsTests {
    private let viewGroup: [IndexEntry] = [.next, .due, .quick, .old, .waiting, .repeating, .parked]

    @Test("Nothing stored: every entry visible, none hidden (AC-1)")
    func standardShowsEverything() {
        let settings = IndexSettings(stored: nil)
        #expect(settings == .standard)
        #expect(settings.hidden.isEmpty)
        let split = settings.split(viewGroup, keep: nil)
        #expect(split.visible == viewGroup)
        #expect(split.hidden.isEmpty)
    }

    @Test("Old, Repeating and Parked hidden: those three go, the others keep their order")
    func hidesTheChosen() {
        let settings = IndexSettings(stored: ["old", "repeating", "parked"])
        let split = settings.split(viewGroup, keep: nil)
        #expect(split.visible == [.next, .due, .quick, .waiting])
        #expect(split.hidden == [.old, .repeating, .parked])
    }

    @Test("An unknown name in the stored list is ignored (AC-3)")
    func unknownNamesIgnored() {
        let settings = IndexSettings(stored: ["old", "zzz"])
        #expect(settings.hidden == [.old])
        #expect(settings.stored == ["old"])
    }

    @Test("Eleven entries, in the contents' order, none for Start (AC-2)")
    func elevenEntriesWithoutStart() {
        #expect(IndexEntry.allCases == [.next, .due, .quick, .old, .waiting, .repeating, .parked, .tags, .projects, .open, .done])
        #expect(IndexEntry(rawValue: "start") == nil)
        #expect(IndexEntry(selection: .system(.open)) == .open)
        #expect(IndexEntry(selection: .catalog(.tags)) == .tags)
        #expect(IndexEntry(selection: .catalog(.projects)) == .projects)
        #expect(IndexEntry(selection: .system(.context)) == nil)
    }

    @Test("The open view stays visible though hidden and is not counted (AC-10)")
    func keepStaysVisible() {
        let settings = IndexSettings(stored: ["old"])
        let split = settings.split(viewGroup, keep: .old)
        #expect(split.visible == viewGroup)
        #expect(split.hidden.isEmpty)
    }

    @Test("Hiding and showing again round-trips through the stored form")
    func settingRoundTrips() {
        let hidden = IndexSettings.standard.setting(.done, visible: false).setting(.old, visible: false)
        #expect(hidden.isHidden(.done))
        #expect(IndexSettings(stored: hidden.stored) == hidden)
        #expect(hidden.setting(.done, visible: true).hidden == [.old])
    }
}
