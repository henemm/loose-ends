import Foundation
import SwiftData
import Testing
@testable import LooseEnds

/// "Loose ends" without a date in an order of its own (#1065, Epic #1064, variant V1): in the block "no date" a task
/// with a `looseSlot` stands before every task without one, the slotted ones by slot ascending; where the slot is
/// missing or equal, `byUrgencyThenImportance` decides as before. The blocks today, later and parked, and the members
/// of every list, stay as they are. The slot falls at the same places as `nowSlot` (#1044).
@Suite("Loose ends in an order of its own (#1065)") struct LooseOrderTests {
    static let calendar = PressureOrderTests.calendar
    static let now = PressureOrderTests.now

    static func day(_ offset: Int, hour: Int = 9) -> Date { PressureOrderTests.day(offset, hour: hour) }

    static var order: (TaskItem, TaskItem) -> Bool { ViewRules.byPressureThenWeight(now: now, calendar: calendar) }

    @MainActor static func task(
        _ text: String, due: Date? = nil, slot: Double? = nil, urgency: Urgency? = nil, importance: Importance? = nil,
        minute: Double = 0, in store: TestStore
    ) -> TaskItem {
        let task = PressureOrderTests.task(text, due: due, urgency: urgency, importance: importance, minute: minute, in: store)
        task.looseSlot = slot
        return task
    }

    /// The block "no date" as the rule wants it, built without the comparator under test.
    static func expectedUndated(_ tasks: [TaskItem]) -> [UUID] {
        let slotted = tasks.filter { $0.looseSlot != nil }.sorted { a, b in
            a.looseSlot! != b.looseSlot! ? a.looseSlot! < b.looseSlot! : ViewRules.byUrgencyThenImportance(a, b)
        }
        let rest = tasks.filter { $0.looseSlot == nil }.sorted(by: ViewRules.byUrgencyThenImportance)
        return (slotted + rest).map(\.id)
    }

    // MARK: Any list (generic, fixed seed)

    static let slots: [Double?] = [nil, nil, nil, 0, 1, 1, 2.5, -3, 100, 1e9]

    /// Any undated list: slots with ties and none, any weight, distinct capture times.
    @MainActor static func randomUndated(_ rng: inout NowMoveAnyListTests.Seeded, in store: TestStore) -> [TaskItem] {
        let urgencies: [Urgency?] = [nil, .low, .medium, .high]
        let importances: [Importance?] = [nil, .low, .medium, .high]
        var minutes = Array(0..<200).shuffled(using: &rng)
        return (0..<Int.random(in: 1...12, using: &rng)).map { index in
            task("Aufgabe \(index)", slot: slots.randomElement(using: &rng)!,
                 urgency: urgencies.randomElement(using: &rng)!, importance: importances.randomElement(using: &rng)!,
                 minute: Double(minutes.removeLast()), in: store)
        }
    }

    @Test("Any undated list: a permutation, slotted first by slot, ties and the rest by weight as before (AC-2, AC-3, AC-4)",
          arguments: 0..<300)
    @MainActor func anyUndatedList(seed: Int) throws {
        let store = try TestStore()
        var rng = NowMoveAnyListTests.Seeded(state: UInt64(seed))
        let tasks = Self.randomUndated(&rng, in: store)

        let sorted = tasks.sorted(by: Self.order)
        let ids = sorted.map(\.id)

        #expect(ids.count == tasks.count && Set(ids) == Set(tasks.map(\.id)), "seed \(seed): a permutation")
        #expect(ids == Self.expectedUndated(tasks), "seed \(seed), slots \(tasks.map(\.looseSlot))")
        let firstUnslotted = sorted.firstIndex { $0.looseSlot == nil } ?? sorted.count
        #expect(sorted[firstUnslotted...].allSatisfy { $0.looseSlot == nil }, "seed \(seed): slotted before unslotted")
        let rest = tasks.filter { $0.looseSlot == nil }
        #expect(sorted[firstUnslotted...].map(\.id) == rest.sorted(by: ViewRules.byUrgencyThenImportance).map(\.id),
                "seed \(seed): without a slot in the old order")
    }

    @Test("Any undated list in any input order sorts the same (AC-4)", arguments: 0..<100)
    @MainActor func inputOrderDoesNotMatter(seed: Int) throws {
        let store = try TestStore()
        var rng = NowMoveAnyListTests.Seeded(state: UInt64(seed))
        let tasks = Self.randomUndated(&rng, in: store)
        let first = tasks.sorted(by: Self.order).map(\.id)

        for _ in 0..<5 {
            #expect(tasks.shuffled(using: &rng).sorted(by: Self.order).map(\.id) == first, "seed \(seed)")
        }
    }

    @Test("The comparator stays a strict weak order with slots in every stage (AC-4)", arguments: 0..<100)
    @MainActor func comparatorIsStrict(seed: Int) throws {
        let store = try TestStore()
        var rng = NowMoveAnyListTests.Seeded(state: UInt64(seed))
        let tasks = Self.randomMixed(&rng, in: store)
        let order = Self.order
        let equal = { (a: TaskItem, b: TaskItem) in !order(a, b) && !order(b, a) }

        for a in tasks {
            #expect(!order(a, a), "seed \(seed): never before itself")
            for b in tasks where a.id != b.id {
                #expect(!(order(a, b) && order(b, a)), "seed \(seed): never both ways")
                for c in tasks where equal(a, b) && equal(b, c) {
                    #expect(equal(a, c), "seed \(seed): equality is transitive")
                }
                for c in tasks where order(a, b) && order(b, c) {
                    #expect(order(a, c), "seed \(seed): the order is transitive")
                }
            }
        }
    }

    /// Any list of all four stages; slots also on tasks outside the block "no date".
    @MainActor static func randomMixed(_ rng: inout NowMoveAnyListTests.Seeded, in store: TestStore) -> [TaskItem] {
        let undated = randomUndated(&rng, in: store)
        let dated = (0..<Int.random(in: 0...8, using: &rng)).map { index -> TaskItem in
            let offset = [-2, 0, 0, 1, 3, 40].randomElement(using: &rng)!
            let task = task("Datum \(index)", due: day(offset, hour: Int.random(in: 6...20, using: &rng)),
                            slot: slots.randomElement(using: &rng)!, minute: Double(300 + index), in: store)
            if Int.random(in: 0..<4, using: &rng) == 0 {
                TaskActions.park(task, now: day(-Int.random(in: 1...9, using: &rng)))
                task.looseSlot = slots.randomElement(using: &rng)!   // a slot from an older device
            }
            return task
        }
        return (undated + dated).shuffled(using: &rng)
    }

    @Test("Any mixed list: the stages keep their order, today, later and parked do not change with slots (AC-5)",
          arguments: 0..<200)
    @MainActor func otherStagesUnchanged(seed: Int) throws {
        let store = try TestStore()
        var rng = NowMoveAnyListTests.Seeded(state: UInt64(seed))
        let tasks = Self.randomMixed(&rng, in: store)
        let stage = { ViewRules.looseEndsStage($0, now: Self.now, calendar: Self.calendar) }

        let withSlots = tasks.sorted(by: Self.order)
        let slots = tasks.map(\.looseSlot)
        tasks.forEach { $0.looseSlot = nil }
        let without = tasks.sorted(by: Self.order)
        zip(tasks, slots).forEach { $0.looseSlot = $1 }

        let stages = withSlots.map(stage)
        #expect(stages == stages.sorted(), "seed \(seed): today, no date, later, parked")
        for kind in [ViewRules.LooseEndsStage.today, .later, .parked] {
            #expect(withSlots.filter { stage($0) == kind }.map(\.id) == without.filter { stage($0) == kind }.map(\.id),
                    "seed \(seed), stage \(kind)")
        }
        #expect(withSlots.filter { stage($0) == .undated }.map(\.id) == Self.expectedUndated(tasks.filter { stage($0) == .undated }),
                "seed \(seed)")
    }

    // MARK: The four lists and Claude's transcript (AC-6)

    @Test("Loose ends, Quick, a tag and a project keep their members and show the block no date by the rule (AC-6)")
    @MainActor func fourListsFollowTheRule() throws {
        let store = try TestStore()
        let phone = TaskContext(name: "Telefon")
        let house = Project(name: "Haus")
        store.context.insert(phone)
        store.context.insert(house)
        let today = Self.task("Rhea schreiben", due: Self.day(0, hour: 18), minute: 0, in: store)
        let urgent = Self.task("Angebot schreiben", urgency: .high, minute: 1, in: store)
        let plain = Self.task("Massage buchen", minute: 2, in: store)
        let slottedLate = Self.task("Fotos sortieren", slot: 5, minute: 3, in: store)
        let slottedEarly = Self.task("Buch zurückgeben", slot: 1, minute: 4, in: store)
        let later = Self.task("Reifen wechseln", due: Self.day(6), minute: 5, in: store)
        let all = [today, urgent, plain, slottedLate, slottedEarly, later]
        for task in all {
            task.duration = .minutes15
            task.contexts = [phone]
            task.project = house
        }
        let expected = [today, slottedEarly, slottedLate, urgent, plain, later].map(\.id)

        #expect(ViewRules.tasks(for: .open, in: all, now: Self.now, calendar: Self.calendar).map(\.id) == expected)
        #expect(ViewRules.tasks(for: .quick, in: all, now: Self.now, calendar: Self.calendar).map(\.id) == expected)
        #expect(ViewRules.tasks(inContext: phone, in: all, now: Self.now, calendar: Self.calendar).map(\.id) == expected)
        #expect(ViewRules.tasks(inProject: house, in: all, now: Self.now, calendar: Self.calendar).map(\.id) == expected)
    }

    @Test("Claude's transcript carries the same order in views.open (AC-6)")
    @MainActor func transcriptCarriesTheOrder() throws {
        let store = try TestStore()
        let urgent = Self.task("Angebot schreiben", urgency: .high, minute: 0, in: store)
        let slottedLate = Self.task("Fotos sortieren", slot: 3, minute: 1, in: store)
        let slottedEarly = Self.task("Buch zurückgeben", slot: -1, minute: 2, in: store)
        let all = [urgent, slottedLate, slottedEarly]
        try store.context.save()

        let transcript = TranscriptCodec.transcript(of: all, now: Self.now, calendar: Self.calendar)

        #expect(transcript.views?.open == [slottedEarly, slottedLate, urgent].map(\.id))
        #expect(transcript.views?.open == ViewRules.tasks(for: .open, in: all, now: Self.now, calendar: Self.calendar).map(\.id))
    }

    // MARK: Where the slot falls (AC-7)

    @Test("A new task has no slot (AC-1)")
    @MainActor func newTaskHasNoSlot() {
        #expect(TaskItem(rawText: "Neu").looseSlot == nil)
    }

    @Test("Completing clears the slot, a rolling repeat too (AC-7)")
    @MainActor func completeClears() throws {
        let store = try TestStore()
        let once = Self.task("Wäsche", slot: 1, minute: 0, in: store)
        let repeating = Self.task("Blumen gießen", slot: 2, minute: 1, in: store)
        repeating.repeatRule = RepeatRule(frequency: .daily)
        try store.context.save()

        TaskActions.complete(once, now: Self.now, calendar: Self.calendar)
        TaskActions.complete(repeating, now: Self.now, calendar: Self.calendar)

        #expect(once.looseSlot == nil)
        #expect(repeating.status == .active)
        #expect(repeating.looseSlot == nil)
    }

    @Test("Parking and deleting a task with subtasks clear the slot (AC-7)")
    @MainActor func parkAndDeleteClear() throws {
        let store = try TestStore()
        let parked = Self.task("Wäsche", slot: 1, minute: 0, in: store)
        let parent = Self.task("Umzug", slot: 2, minute: 1, in: store)
        let child = Self.task("Kartons", minute: 2, in: store)
        child.parent = parent
        try store.context.save()

        TaskActions.park(parked, now: Self.now)
        _ = try TaskActions.delete(parent, in: store.context)

        #expect(parked.looseSlot == nil)
        #expect(parent.status == .removed)
        #expect(parent.looseSlot == nil)
    }

    @Test("A new due date clears the slot, the same date keeps it, without a date again it stands unslotted (AC-7)")
    @MainActor func dueDateClears() throws {
        let store = try TestStore()
        let dated = Self.task("Steuerbescheid", slot: 1, minute: 0, in: store)
        let same = Self.task("Angebot", due: Self.day(2), slot: 1, minute: 1, in: store)
        let other = Self.task("Wäsche", slot: 2, minute: 2, in: store)
        try store.context.save()

        RevisionService.set(.dueDate, to: Self.day(2).ISO8601Format(), on: dated, contexts: [], projects: [], now: Self.now)
        RevisionService.set(.dueDate, to: same.dueDate?.ISO8601Format(), on: same, contexts: [], projects: [], now: Self.now)

        #expect(dated.looseSlot == nil)
        #expect(same.looseSlot == 1)

        RevisionService.set(.dueDate, to: nil, on: dated, contexts: [], projects: [], now: Self.now)
        #expect(dated.dueDate == nil)
        #expect(dated.looseSlot == nil)
        #expect(ViewRules.tasks(for: .open, in: [dated, other], now: Self.now, calendar: Self.calendar).map(\.id)
            == [other.id, dated.id])
    }
}
