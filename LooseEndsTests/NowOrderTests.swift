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

    // MARK: A time that passed (#1060)

    @Test("A time passed today keeps its place for the rest of the day, free to drag; its own slot wins (#1060 AC-1, AC-2)")
    @MainActor func passedTimeIsFree() throws {
        let store = try TestStore()
        let passed = Self.anchor("Bäcker", 9)
        let before = NowRuleTests.task("Wäsche", rank: 0)
        before.nowSlot = 480
        let behind = NowRuleTests.task("Angebot", rank: 1)
        behind.nowSlot = 660
        let anchor = Self.anchor("Telefonat", 14)
        let last = NowRuleTests.task("Keller", rank: 2)
        let all = [passed, anchor, last, behind, before]
        try Self.insert(all, in: store)

        let result = Self.now(all, at: Self.ten)
        let want1: [TaskItem] = [before, passed, behind, anchor, last]
        #expect(result.all.map(\.id) == want1.map(\.id))
        #expect(result.anchorIDs == [anchor.id])
        #expect(result.passedIDs == [passed.id])
        #expect(passed.nowSlot == nil)

        passed.nowSlot = 700
        let slotted = Self.now(all, at: Self.ten)
        let want2: [TaskItem] = [before, behind, passed, anchor, last]
        #expect(slotted.all.map(\.id) == want2.map(\.id))
        #expect(slotted.passedIDs.isEmpty)
    }

    /// Any list of "Now" for one day (#1060): times today with shared minutes, some half a minute apart, some
    /// lined up too; rows due today without a time, lined up or left from yesterday, with a slot (some on the
    /// minute of a time) or none; a blocked one among them. A row with a time today carries no slot (the spec's
    /// named limit: a slot dragged before its day).
    static func randomDay(_ rng: inout NowMoveAnyListTests.Seeded) -> [TaskItem] {
        let minutes = [540, 570, 570, 600, 840, 1200]
        let slots: [Double?] = [nil, nil, 0, 500, 570, 570, 600, 700, 840, 1300]
        var tasks = (0..<Int.random(in: 1...10, using: &rng)).map { index -> TaskItem in
            let task: TaskItem
            switch Int.random(in: 0..<6, using: &rng) {
            case 0, 1, 2:
                let minute = minutes.randomElement(using: &rng)!
                task = anchor("Uhrzeit \(index)", minute / 60, minute % 60)
                task.dueDate = task.dueDate?.addingTimeInterval(Bool.random(using: &rng) ? 30 : 0)
                task.nextRank = Bool.random(using: &rng) ? Double(Int.random(in: 0..<4, using: &rng)) : nil
                return task
            case 3: task = todayOnly("Heute \(index)")
            case 4: task = NowRuleTests.task("Gestern \(index)", due: NowRuleTests.day(-1, hour: index))
                task.dueHasTime = Bool.random(using: &rng)
            default: task = NowRuleTests.task("Reihe \(index)", rank: Int.random(in: 0..<4, using: &rng))
            }
            task.nowSlot = slots.randomElement(using: &rng)!
            return task
        }
        if Bool.random(using: &rng) {
            let blocked = anchor("Wartet", 10)
            blocked.nextRank = 1
            blocked.blockedBy = [NowRuleTests.task("Zuerst das")]
            tasks.append(blocked)
        }
        return tasks
    }

    @Test("Any list, the whole day: passing times change neither order, members nor number, and write nothing (#1060 AC-1, AC-5)",
          arguments: 0..<300)
    @MainActor func passingChangesNothing(seed: Int) throws {
        let store = try TestStore()
        var rng = NowMoveAnyListTests.Seeded(state: UInt64(seed))
        let tasks = Self.randomDay(&rng)
        try Self.insert(tasks, in: store)
        let first = Self.now(tasks)
        let slots = tasks.map(\.nowSlot)
        let revisions = try store.context.fetchCount(FetchDescriptor<Revision>())

        // Just before and just after every time of the day, then its last minute.
        let times = tasks.filter(\.dueHasTime).compactMap(\.dueDate).filter { $0 >= Self.morning }
        for moment in times.flatMap({ [$0, $0.addingTimeInterval(1)] }).sorted() + [Self.at(23, 59)] {
            let now = Self.now(tasks, at: moment)
            let context = "seed \(seed), at \(moment), slots \(slots)"
            #expect(now.all.map(\.id) == first.all.map(\.id), "\(context)")
            #expect(now.count == first.count, "\(context)")
            #expect(now.anchorIDs.union(now.passedIDs) == first.anchorIDs, "\(context)")
            #expect(now.anchorIDs.isDisjoint(with: now.passedIDs), "\(context)")
            #expect(ViewRules.nowCount(in: tasks, now: moment, calendar: Self.calendar) == first.count, "\(context)")
            let transcript = TranscriptCodec.transcript(of: tasks, now: moment, calendar: Self.calendar)
            #expect(transcript.now.order == now.all.map(\.id), "\(context)")
            #expect(ViewRules.nowRows(in: tasks, now: moment, calendar: Self.calendar).map(\.id) == now.all.map(\.id), "\(context)")
        }
        #expect(tasks.map(\.nowSlot) == slots)
        #expect(!store.context.hasChanges, "Reading the order writes nothing")
        #expect(try store.context.fetchCount(FetchDescriptor<Revision>()) == revisions)
    }

    @Test("Any list, the next day: a passed time without a slot stands last, the oldest first; a slot keeps its place (#1060 AC-3)",
          arguments: 0..<100)
    @MainActor func nextDay(seed: Int) throws {
        let store = try TestStore()
        var rng = NowMoveAnyListTests.Seeded(state: UInt64(seed))
        let minutes = Array(stride(from: 480, to: 1200, by: 15)).shuffled(using: &rng).prefix(Int.random(in: 1...8, using: &rng))
        var slots = Array(stride(from: 0.0, to: 1400, by: 50)).shuffled(using: &rng)
        let tasks = minutes.map { minute in
            let task = Self.anchor("Uhrzeit \(minute)", minute / 60, minute % 60)
            task.nowSlot = Bool.random(using: &rng) ? slots.removeLast() : nil
            return task
        }
        try Self.insert(tasks, in: store)

        let next = Self.now(tasks, at: Self.morning.addingTimeInterval(24 * 3600))

        let slotted = tasks.filter { $0.nowSlot != nil }.sorted { $0.nowSlot! < $1.nowSlot! }
        let rest = tasks.filter { $0.nowSlot == nil }.sorted { $0.dueDate! < $1.dueDate! }
        #expect(next.all.map(\.id) == (slotted + rest).map(\.id), "seed \(seed)")
        #expect(next.anchorIDs.isEmpty && next.passedIDs.isEmpty, "seed \(seed)")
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
