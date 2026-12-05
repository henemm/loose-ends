import Foundation
import SwiftData
import Testing
@testable import LooseEnds

/// "Now" in an order of its own (#1042, #1044 S1): tasks due today with a time are anchors in time order;
/// every other row of "Now" stands where its `nowSlot` (minutes of the day) puts it, rows without one last.
/// Membership and the number over "Now" do not change (#637); the Knäuel keeps its own row (#703).
@Suite("Now in an order of its own") struct NowOrderTests {
    static let calendar = NowRuleTests.calendar

    /// Thursday, 12 March 2026, 08:00 in Berlin: every anchor of the day below still lies ahead.
    static let morning = calendar.date(from: DateComponents(year: 2026, month: 3, day: 12, hour: 8))!
    /// The same day, 10:00.
    static let ten = NowRuleTests.now

    static func at(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: 12, hour: hour, minute: minute))!
    }

    /// A task due today at a time: an anchor while its time lies ahead.
    static func anchor(_ text: String, _ hour: Int, _ minute: Int = 0) -> TaskItem {
        let task = NowRuleTests.task(text, due: at(hour, minute))
        task.dueHasTime = true
        return task
    }

    /// A task due today without a time (stored at the start of the day, #548).
    static func todayOnly(_ text: String) -> TaskItem {
        NowRuleTests.task(text, due: calendar.startOfDay(for: morning))
    }

    static func now(_ all: [TaskItem], at now: Date = morning) -> ViewRules.NowTasks {
        ViewRules.now(in: all, now: now, calendar: calendar)
    }

    @MainActor static func insert(_ tasks: [TaskItem], in store: TestStore) throws {
        tasks.forEach(store.context.insert)
        try store.context.save()
    }

    // MARK: Order (AC-3 to AC-6, AC-8)

    @Test("Anchors stand in time order, whatever order they were captured in (AC-3)")
    @MainActor func anchorsInTimeOrder() throws {
        let store = try TestStore()
        let late = Self.anchor("Telefonat", 14)
        let early = Self.anchor("Zahnarzt", 9, 30)
        try Self.insert([late, early], in: store)

        #expect(Self.now([late, early]).all.map(\.id) == [early.id, late.id])
    }

    @Test("A free row with a slot stands between the anchors (AC-4)")
    @MainActor func slotBetweenAnchors() throws {
        let store = try TestStore()
        let early = Self.anchor("Zahnarzt", 9, 30)
        let late = Self.anchor("Telefonat", 14)
        let free = NowRuleTests.task("Anna anrufen", rank: 0)
        free.nowSlot = 600
        try Self.insert([early, late, free], in: store)

        #expect(Self.now([early, late, free]).all.map(\.id) == [early.id, free.id, late.id])
    }

    @Test("On the same minute the anchor stands first (AC-4)")
    @MainActor func anchorWinsATie() throws {
        let store = try TestStore()
        let free = NowRuleTests.task("Anna anrufen", rank: 0)
        free.nowSlot = 840
        let anchor = Self.anchor("Telefonat", 14)
        try Self.insert([free, anchor], in: store)

        #expect(Self.now([free, anchor]).all.map(\.id) == [anchor.id, free.id])
    }

    @Test("Without any slot: anchors, then today without a time, then lined up, then left over (AC-5)")
    @MainActor func defaultOrder() throws {
        let store = try TestStore()
        let waiting = NowRuleTests.task("Rechnung bezahlen", due: NowRuleTests.day(-1))
        let lined = NowRuleTests.task("Wäsche", rank: 0)
        let dayOnly = Self.todayOnly("Steuerbescheid")
        let anchor = Self.anchor("Zahnarzt", 14)
        let all = [waiting, lined, dayOnly, anchor]
        try Self.insert(all, in: store)

        let result = Self.now(all)
        #expect(result.all.map(\.id) == [anchor.id, dayOnly.id, lined.id, waiting.id])
        #expect(result.today.map(\.id) == [dayOnly.id, anchor.id])
        #expect(result.lined.map(\.id) == [lined.id])
        #expect(result.waiting.map(\.id) == [waiting.id])
    }

    @Test("Free rows without a slot stand after the slotted ones, in their old order (AC-5)")
    @MainActor func unslottedLast() throws {
        let store = try TestStore()
        let first = NowRuleTests.task("Wäsche", rank: 0)
        let second = NowRuleTests.task("Angebot", rank: 1)
        second.nowSlot = 0
        let anchor = Self.anchor("Zahnarzt", 9)
        let all = [first, second, anchor]
        try Self.insert(all, in: store)

        #expect(Self.now(all).all.map(\.id) == [second.id, anchor.id, first.id])
    }

    @Test("A slot changes the order, never the members or the number (AC-2)")
    @MainActor func slotKeepsMembersAndNumber() throws {
        let store = try TestStore()
        let anchor = Self.anchor("Zahnarzt", 14)
        let dayOnly = Self.todayOnly("Steuerbescheid")
        let lined = NowRuleTests.task("Wäsche", rank: 0)
        let all = [anchor, dayOnly, lined]
        try Self.insert(all, in: store)
        let before = Self.now(all)

        lined.nowSlot = 0
        let after = Self.now(all)

        #expect(after.all.first?.id == lined.id)
        #expect(Set(after.all.map(\.id)) == Set(before.all.map(\.id)))
        #expect(after.count == before.count)
        #expect(ViewRules.nowCount(in: all, now: Self.morning, calendar: Self.calendar) == 3)
        #expect(after.today.map(\.id) == before.today.map(\.id))
        #expect(after.lined.map(\.id) == before.lined.map(\.id))
        #expect(after.waiting.map(\.id) == before.waiting.map(\.id))
    }

    @Test("The Knäuel with a date and a slot keeps its own row and counts (AC-2)")
    @MainActor func knaeuelStaysOut() throws {
        let store = try TestStore()
        let knaeuel = Self.anchor("Steuer", 11)
        knaeuel.knaeuelAt = Self.morning
        knaeuel.nowSlot = 0
        let other = Self.anchor("Zahnarzt", 9)
        try Self.insert([knaeuel, other], in: store)

        let result = Self.now([knaeuel, other])
        #expect(result.knaeuel?.id == knaeuel.id)
        #expect(result.all.map(\.id) == [other.id])
        #expect(result.count == 2)
        #expect(ViewRules.nowRows(in: [knaeuel, other], now: Self.morning, calendar: Self.calendar).map(\.id)
            == [knaeuel.id, other.id])
    }

    @Test("A time passed today makes a free row: with a slot at its place, without one last (AC-6)")
    @MainActor func passedTimeIsFree() throws {
        let store = try TestStore()
        let passed = Self.anchor("Bäcker", 9)
        let anchor = Self.anchor("Telefonat", 14)
        let lined = NowRuleTests.task("Wäsche", rank: 0)
        let all = [passed, anchor, lined]
        try Self.insert(all, in: store)

        #expect(Self.now(all, at: Self.ten).all.map(\.id) == [anchor.id, lined.id, passed.id])

        passed.nowSlot = 0
        #expect(Self.now(all, at: Self.ten).all.map(\.id) == [passed.id, anchor.id, lined.id])
    }

    @Test("An anchor's own slot does nothing while it is an anchor (AC-3)")
    @MainActor func anchorIgnoresItsSlot() throws {
        let store = try TestStore()
        let early = Self.anchor("Zahnarzt", 9)
        let late = Self.anchor("Telefonat", 14)
        late.nowSlot = 0
        try Self.insert([early, late], in: store)

        #expect(Self.now([early, late]).all.map(\.id) == [early.id, late.id])
    }

    @Test("Every surface reads the mixed order: nowRows is the Knäuel plus all (AC-8)")
    @MainActor func nowRowsFollowTheOrder() throws {
        let store = try TestStore()
        let dayOnly = Self.todayOnly("Steuerbescheid")
        let anchor = Self.anchor("Zahnarzt", 14)
        try Self.insert([dayOnly, anchor], in: store)

        #expect(ViewRules.nowRows(in: [dayOnly, anchor], now: Self.morning, calendar: Self.calendar).map(\.id)
            == [anchor.id, dayOnly.id])
    }

    // MARK: Where the slot falls (AC-7)

    @Test("Completing clears the slot, a rolling repeat too (AC-7)")
    @MainActor func completeClears() throws {
        let store = try TestStore()
        let once = NowRuleTests.task("Wäsche", rank: 0)
        once.nowSlot = 600
        let repeating = Self.anchor("Blumen gießen", 9)
        repeating.repeatRule = RepeatRule(frequency: .daily)
        repeating.nowSlot = 600
        try Self.insert([once, repeating], in: store)

        TaskActions.complete(once, now: Self.ten, calendar: Self.calendar)
        TaskActions.complete(repeating, now: Self.ten, calendar: Self.calendar)

        #expect(once.nowSlot == nil)
        #expect(repeating.status == .active)
        #expect(repeating.nowSlot == nil)
    }

    @Test("Parking and deleting a task with subtasks clear the slot (AC-7)")
    @MainActor func parkAndDeleteClear() throws {
        let store = try TestStore()
        let parked = NowRuleTests.task("Wäsche", rank: 0)
        parked.nowSlot = 600
        let parent = NowRuleTests.task("Umzug", rank: 1)
        parent.nowSlot = 700
        let child = NowRuleTests.task("Kartons")
        child.parent = parent
        try Self.insert([parked, parent, child], in: store)

        TaskActions.park(parked, now: Self.ten)
        _ = try TaskActions.delete(parent, in: store.context)

        #expect(parked.nowSlot == nil)
        #expect(parent.status == .removed)
        #expect(parent.nowSlot == nil)
    }

    @Test("A new due date clears the slot; the same date again keeps it (AC-7)")
    @MainActor func newDateClears() throws {
        let store = try TestStore()
        let moved = Self.todayOnly("Steuerbescheid")
        moved.nowSlot = 600
        let set = Self.todayOnly("Wäsche")
        set.nowSlot = 600
        let same = Self.todayOnly("Angebot")
        same.nowSlot = 600
        try Self.insert([moved, set, same], in: store)

        TaskActions.move(moved, to: .tomorrow, contexts: [], projects: [], now: Self.ten, calendar: Self.calendar)
        TaskActions.setDue(set, to: Self.at(15), hasTime: true, contexts: [], projects: [], now: Self.ten,
                           calendar: Self.calendar)
        RevisionService.set(.dueDate, to: same.dueDate?.ISO8601Format(), on: same, contexts: [], projects: [], now: Self.ten)

        #expect(moved.nowSlot == nil)
        #expect(set.nowSlot == nil)
        #expect(same.nowSlot == 600)
    }

    @Test("Orders from Claude clear the slot: complete, park, set the due date (AC-7)")
    @MainActor func ordersClear() throws {
        let store = try TestStore()
        let done = Self.todayOnly("Wäsche")
        let parked = Self.todayOnly("Angebot")
        let dated = Self.todayOnly("Steuerbescheid")
        for task in [done, parked, dated] { task.nowSlot = 600 }
        try Self.insert([done, parked, dated], in: store)

        let orders = [
            Order(id: UUID(), kind: .complete, taskID: done.id, expectedStatus: .active, expectedDueDate: done.dueDate),
            Order(id: UUID(), kind: .park, taskID: parked.id, expectedStatus: .active, expectedDueDate: parked.dueDate),
            Order(id: UUID(), kind: .setDue, taskID: dated.id, date: NowRuleTests.day(2), hasTime: false,
                  expectedDueDate: dated.dueDate),
        ]
        for order in orders {
            let result = try OrderExecutor.execute(order, in: store.context, now: Self.ten, calendar: Self.calendar)
            #expect(result.outcome == .done)
        }

        #expect(done.nowSlot == nil)
        #expect(parked.nowSlot == nil)
        #expect(dated.nowSlot == nil)
    }

    // MARK: Claude's transcript (AC-9)

    @Test("The transcript keeps the old group order until S3, the number still matches (AC-9)")
    @MainActor func transcriptKeepsGroups() throws {
        let store = try TestStore()
        let dayOnly = Self.todayOnly("Steuerbescheid")
        let anchor = Self.anchor("Zahnarzt", 14)
        let lined = NowRuleTests.task("Wäsche", rank: 0)
        lined.nowSlot = 0
        let all = [dayOnly, anchor, lined]
        try Self.insert(all, in: store)

        let transcript = TranscriptCodec.transcript(of: all, now: Self.morning, calendar: Self.calendar)

        #expect(transcript.now.today == [dayOnly.id, anchor.id])
        #expect(transcript.now.lined == [lined.id])
        #expect(transcript.nowCount == 3)
        #expect(Self.now(all).all.map(\.id) == [lined.id, anchor.id, dayOnly.id])
    }
}
