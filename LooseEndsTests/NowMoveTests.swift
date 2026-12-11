import Foundation
import SwiftData
import SwiftUI
import Testing
@testable import LooseEnds

/// Dragging a row in "Now" (#1042, #1045 S2): `TaskActions.moveNow` writes the `nowSlot` that makes the rule of
/// S1 (`ViewRules.now`) show the row exactly where it was dropped. Anchors (due today at a time still ahead) do
/// not move; the Knäuel is not part of the list. Every test reads the order from `ViewRules.now(...).all` after
/// the move, not the slot value alone. `from`/`to` follow `onMove`: the destination counts before the removal.
@Suite("Dragging in Now") struct NowMoveTests {
    static let calendar = NowOrderTests.calendar
    static let morning = NowOrderTests.morning

    static func anchor(_ text: String, _ hour: Int, _ minute: Int = 0) -> TaskItem {
        NowOrderTests.anchor(text, hour, minute)
    }

    static func free(_ text: String, slot: Double? = nil, rank: Int = 0) -> TaskItem {
        let task = NowRuleTests.task(text, rank: rank)
        task.nowSlot = slot
        return task
    }

    static func order(_ all: [TaskItem]) -> [UUID] {
        ViewRules.now(in: all, now: morning, calendar: calendar).all.map(\.id)
    }

    /// Runs one drag the way `NowBlock` does: on the whole list `all`, with the anchors `now` formed.
    @discardableResult
    static func drag(_ all: [TaskItem], from: Int, to: Int) -> Bool {
        let now = ViewRules.now(in: all, now: morning, calendar: calendar)
        return TaskActions.moveNow(now, from: IndexSet(integer: from), to: to, calendar: calendar)
    }

    @MainActor static func insert(_ tasks: [TaskItem], in store: TestStore) throws {
        tasks.forEach(store.context.insert)
        try store.context.save()
    }

    // MARK: Keys of the neighbours (AC-1, AC-5)

    @Test("A free row dragged above another lands between the anchor and it (AC-1, AC-5)")
    @MainActor func betweenAnchorAndFree() throws {
        let store = try TestStore()
        let dentist = Self.anchor("Zahnarzt", 9, 30)
        let anna = Self.free("Anna anrufen", slot: 600)
        let laundry = Self.free("Wäsche", slot: 700)
        let call = Self.anchor("Telefonat", 14)
        let all = [dentist, anna, laundry, call]
        try Self.insert(all, in: store)
        #expect(Self.order(all) == [dentist.id, anna.id, laundry.id, call.id])

        #expect(Self.drag(all, from: 2, to: 1))

        #expect(Self.order(all) == [dentist.id, laundry.id, anna.id, call.id])
        let slot = try #require(laundry.nowSlot)
        #expect(slot > 570 && slot < 600)
    }

    @Test("Saved and read again through a fresh context, the dragged order stands (AC-1)")
    @MainActor func orderSurvivesSaveAndReload() throws {
        let store = try TestStore()
        let dentist = Self.anchor("Zahnarzt", 9, 30)
        let anna = Self.free("Anna anrufen", slot: 600)
        let laundry = Self.free("Wäsche")
        let post = Self.free("Post")
        let all = [dentist, anna, laundry, post]
        try Self.insert(all, in: store)
        let before = Self.order(all)

        #expect(Self.drag(all, from: 3, to: 1))
        try store.context.save()
        let dragged = Self.order(all)
        #expect(dragged != before)

        let fresh = ModelContext(store.container)
        let reloaded = try fresh.fetch(FetchDescriptor<TaskItem>())
        #expect(reloaded.count == all.count)
        #expect(Self.order(reloaded) == dragged)
        #expect(Self.order(reloaded.reversed()) == dragged)
    }

    @Test("Between two slots the mean (AC-5)")
    @MainActor func meanBetweenSlots() throws {
        let store = try TestStore()
        let first = Self.free("Erste", slot: 600)
        let second = Self.free("Zweite", slot: 601)
        let third = Self.free("Dritte", slot: 700)
        let all = [first, second, third]
        try Self.insert(all, in: store)

        #expect(Self.drag(all, from: 2, to: 1))

        #expect(Self.order(all) == [first.id, third.id, second.id])
        #expect(third.nowSlot == 600.5)
    }

    @Test("Dropped above the first row, an anchor, the row stands first (AC-5)")
    @MainActor func topEdge() throws {
        let store = try TestStore()
        let dentist = Self.anchor("Zahnarzt", 9, 30)
        let laundry = Self.free("Wäsche", slot: 700)
        let all = [dentist, laundry]
        try Self.insert(all, in: store)

        #expect(Self.drag(all, from: 1, to: 0))

        #expect(Self.order(all) == [laundry.id, dentist.id])
        #expect(laundry.nowSlot == 569)
    }

    @Test("Dropped at the end after a slotted row, the row stands last (AC-5)")
    @MainActor func bottomEdge() throws {
        let store = try TestStore()
        let anna = Self.free("Anna anrufen", slot: 600)
        let laundry = Self.free("Wäsche", slot: 700)
        let all = [anna, laundry]
        try Self.insert(all, in: store)

        #expect(Self.drag(all, from: 0, to: 2))

        #expect(Self.order(all) == [laundry.id, anna.id])
        #expect(anna.nowSlot == 701)
    }

    @Test("Above an anchor that ties with a free row, the row stands before the anchor (AC-5)")
    @MainActor func topEdgeOnATie() throws {
        let store = try TestStore()
        let call = Self.anchor("Telefonat", 14)
        let anna = Self.free("Anna anrufen", slot: 840)
        let laundry = Self.free("Wäsche", rank: 1)
        let all = [call, anna, laundry]
        try Self.insert(all, in: store)
        #expect(Self.order(all) == [call.id, anna.id, laundry.id])

        #expect(Self.drag(all, from: 2, to: 0))

        #expect(Self.order(all) == [laundry.id, call.id, anna.id])
        #expect(laundry.nowSlot == 839)
    }

    @Test("Between an anchor and a free row of the same minute the row stands at the drop (AC-5)")
    @MainActor func tieWithFreeBelow() throws {
        let store = try TestStore()
        let call = Self.anchor("Telefonat", 14)
        let anna = Self.free("Anna anrufen", slot: 840)
        let laundry = Self.free("Wäsche", rank: 1)
        let all = [call, anna, laundry]
        try Self.insert(all, in: store)

        #expect(Self.drag(all, from: 2, to: 1))

        #expect(Self.order(all) == [call.id, laundry.id, anna.id])
        let dragged = try #require(laundry.nowSlot)
        let below = try #require(anna.nowSlot)
        #expect(dragged > 840 && dragged < below && below < 841)
    }

    @Test("Between two free rows of the same slot from different groups the row stands at the drop (AC-5)")
    @MainActor func tieOfFreeRows() throws {
        let store = try TestStore()
        let tax = NowOrderTests.todayOnly("Steuerbescheid")
        tax.nowSlot = 700
        let anna = Self.free("Anna anrufen", slot: 700)
        let laundry = Self.free("Wäsche", rank: 1)
        let all = [tax, anna, laundry]
        try Self.insert(all, in: store)
        #expect(Self.order(all) == [tax.id, anna.id, laundry.id])

        #expect(Self.drag(all, from: 2, to: 1))

        #expect(Self.order(all) == [tax.id, laundry.id, anna.id])
    }

    @Test("Between two anchors of the same minute the row stands behind both (AC-5, named limit)")
    @MainActor func betweenTwoAnchorsOfOneMinute() throws {
        let store = try TestStore()
        let call = Self.anchor("Telefonat", 14)
        let meeting = Self.anchor("Besprechung", 14)
        let laundry = Self.free("Wäsche")
        let all = [call, meeting, laundry]
        try Self.insert(all, in: store)
        let anchors = Self.order(all).prefix(2)

        Self.drag(all, from: 2, to: 1)

        #expect(Self.order(all) == Array(anchors) + [laundry.id])
        #expect(laundry.nowSlot == 840)
    }

    // MARK: Rows without a slot (AC-6)

    @Test("Dropped among rows without a slot, the ones above get slots, the ones below keep none (AC-6)")
    @MainActor func unslottedTail() throws {
        let store = try TestStore()
        let x = Self.free("Wäsche", rank: 0)
        let y = Self.free("Angebot", rank: 1)
        let z = Self.free("Keller", rank: 2)
        let all = [x, y, z]
        try Self.insert(all, in: store)
        #expect(Self.order(all) == [x.id, y.id, z.id])

        #expect(Self.drag(all, from: 2, to: 1))

        #expect(Self.order(all) == [x.id, z.id, y.id])
        #expect(x.nowSlot != nil)
        #expect(z.nowSlot != nil)
        #expect(y.nowSlot == nil)
    }

    @Test("A list without any slot: the first row dragged to the end stands last, the rest keep their order (AC-6)")
    @MainActor func wholeListUnslotted() throws {
        let store = try TestStore()
        let x = Self.free("Wäsche", rank: 0)
        let y = Self.free("Angebot", rank: 1)
        let z = Self.free("Keller", rank: 2)
        let all = [x, y, z]
        try Self.insert(all, in: store)

        #expect(Self.drag(all, from: 0, to: 3))

        #expect(Self.order(all) == [y.id, z.id, x.id])
    }

    // MARK: Nothing written (AC-3, AC-7)

    @Test("Dropped on its own place nothing is written (AC-7)")
    @MainActor func ownPlace() throws {
        let store = try TestStore()
        let anna = Self.free("Anna anrufen", slot: 600)
        let laundry = Self.free("Wäsche", rank: 1)
        let cellar = Self.free("Keller", rank: 2)
        let all = [anna, laundry, cellar]
        try Self.insert(all, in: store)

        #expect(!Self.drag(all, from: 1, to: 1))
        #expect(!Self.drag(all, from: 1, to: 2))

        #expect(anna.nowSlot == 600)
        #expect(laundry.nowSlot == nil)
        #expect(cellar.nowSlot == nil)
        #expect(Self.order(all) == [anna.id, laundry.id, cellar.id])
    }

    @Test("An anchor dragged moves nowhere and nothing is written (AC-3, AC-7)")
    @MainActor func anchorDoesNotMove() throws {
        let store = try TestStore()
        let dentist = Self.anchor("Zahnarzt", 9, 30)
        let anna = Self.free("Anna anrufen", slot: 600)
        let laundry = Self.free("Wäsche", rank: 1)
        let all = [dentist, anna, laundry]
        try Self.insert(all, in: store)

        #expect(!Self.drag(all, from: 0, to: 3))

        #expect(dentist.nowSlot == nil)
        #expect(anna.nowSlot == 600)
        #expect(laundry.nowSlot == nil)
        #expect(Self.order(all) == [dentist.id, anna.id, laundry.id])
    }

    @Test("The anchors of Now are the rows due today at a time still ahead, not a time passed (AC-3)")
    @MainActor func anchorIDs() throws {
        let store = try TestStore()
        let passed = Self.anchor("Bäcker", 9)
        let call = Self.anchor("Telefonat", 14)
        let laundry = Self.free("Wäsche")
        let all = [passed, call, laundry]
        try Self.insert(all, in: store)

        let now = ViewRules.now(in: all, now: NowOrderTests.ten, calendar: Self.calendar)
        #expect(now.anchorIDs == [call.id])
    }

    // MARK: A time that passed (#1060)

    @Test("A row dragged between two rows whose shared time passed stands there, and so does the passed one when dragged (#1060 AC-2, AC-4)")
    @MainActor func aroundPassedRows() throws {
        let store = try TestStore()
        let baker = Self.anchor("Bäcker", 9)
        let post = Self.anchor("Post", 9)
        baker.nextRank = 0
        let anna = Self.free("Anna anrufen", slot: 540, rank: 1)
        let laundry = Self.free("Wäsche", rank: 2)
        let call = Self.anchor("Telefonat", 14)
        let all = [laundry, call, anna, post, baker]
        try Self.insert(all, in: store)
        func now() -> ViewRules.NowTasks { ViewRules.now(in: all, now: NowOrderTests.ten, calendar: Self.calendar) }
        let want1: [TaskItem] = [baker, post, anna, call, laundry]
        #expect(now().all.map(\.id) == want1.map(\.id))

        // Between the two passed rows of one minute.
        #expect(TaskActions.moveNow(now(), from: IndexSet(integer: 4), to: 1, calendar: Self.calendar))
        let want2: [TaskItem] = [baker, laundry, post, anna, call]
        #expect(now().all.map(\.id) == want2.map(\.id))

        // The passed row itself, behind the appointment: its own place counts from now on.
        #expect(TaskActions.moveNow(now(), from: IndexSet(integer: 0), to: 5, calendar: Self.calendar))
        let want3: [TaskItem] = [laundry, post, anna, call, baker]
        #expect(now().all.map(\.id) == want3.map(\.id))
        #expect(baker.nowSlot == 841)
        #expect(!now().passedIDs.contains(baker.id))
    }

    // MARK: Folded list (AC-8)

    @Test("Dropped behind the fifth row of a folded list, the row stands between the fifth and the sixth (AC-8)")
    @MainActor func foldedList() throws {
        let store = try TestStore()
        let rows = (0..<7).map { Self.free("Aufgabe \($0)", rank: $0) }
        try Self.insert(rows, in: store)
        let ids = rows.map(\.id)

        #expect(Self.drag(rows, from: 1, to: 5))

        #expect(Self.order(rows) == [ids[0], ids[2], ids[3], ids[4], ids[1], ids[5], ids[6]])
    }

    // MARK: What does not change (AC-4, AC-9)

    @Test("A drag keeps the number, the members and the Knäuel, and leaves no revision (AC-4, AC-9)")
    @MainActor func keepsNumberMembersKnaeuel() throws {
        let store = try TestStore()
        let knaeuel = Self.free("Steuer", rank: 5)
        knaeuel.knaeuelAt = Self.morning
        let dentist = Self.anchor("Zahnarzt", 9, 30)
        let anna = Self.free("Anna anrufen", slot: 600)
        let laundry = Self.free("Wäsche", rank: 1)
        let all = [knaeuel, dentist, anna, laundry]
        try Self.insert(all, in: store)
        let before = ViewRules.now(in: all, now: Self.morning, calendar: Self.calendar)
        let revisions = try store.context.fetchCount(FetchDescriptor<Revision>())

        #expect(Self.drag(all, from: 2, to: 0))
        try store.context.save()

        let after = ViewRules.now(in: all, now: Self.morning, calendar: Self.calendar)
        #expect(after.all.first?.id == laundry.id)
        #expect(after.knaeuel?.id == knaeuel.id)
        #expect(after.count == before.count)
        #expect(Set(after.all.map(\.id)) == Set(before.all.map(\.id)))
        #expect(ViewRules.nowCount(in: all, now: Self.morning, calendar: Self.calendar) == before.count)
        #expect(knaeuel.nowSlot == nil)
        #expect(try store.context.fetchCount(FetchDescriptor<Revision>()) == revisions)
    }
}

/// The general claim of #1045 (Henning, 2026-12-05: „ein generischer Ansatz, der beliebige Fälle erfüllt“), not a
/// list of examples: for ANY list of "Now" and ANY drag of a free row to ANY place, the row afterwards stands
/// exactly where it was dropped and every other row keeps its order; an anchor never moves; nothing joins or
/// leaves. The lists are drawn at random (seeded, so a failure repeats): anchors at a few shared minutes (ties),
/// free rows due today without a time or lined up, with a slot from a few shared values (ties, slots below,
/// between and after the anchors) or none; then many drags one after the other on the same list, so slots
/// written by earlier drags are the neighbours of later ones. The one named limit (spec step 4): between two
/// anchors of the same minute no row fits, it stands behind them. Each list runs at 08:00, with every time ahead,
/// and at 12:00 (#1060), where the times of the morning have passed and their rows are free.
@Suite("Dragging in Now, any list") struct NowMoveAnyListTests {
    static let calendar = NowOrderTests.calendar
    static let morning = NowOrderTests.morning
    static let anchorMinutes = [570, 600, 840, 840]
    static let slots: [Double?] = [nil, nil, nil, 500, 570, 600, 600, 700, 840, 1000]

    /// SplitMix64: a small seeded generator, the same lists on every run.
    struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    static func randomList(_ rng: inout Seeded) -> [TaskItem] {
        (0..<Int.random(in: 1...9, using: &rng)).map { index in
            switch Int.random(in: 0..<4, using: &rng) {
            case 0:
                let minute = anchorMinutes.randomElement(using: &rng)!
                return NowOrderTests.anchor("Anker \(index)", minute / 60, minute % 60)
            case 1:
                let task = NowOrderTests.todayOnly("Heute \(index)")
                task.nowSlot = slots.randomElement(using: &rng)!
                return task
            default:
                let task = NowRuleTests.task("Reihe \(index)", rank: Int.random(in: 0..<5, using: &rng))
                task.nowSlot = slots.randomElement(using: &rng)!
                return task
            }
        }
    }

    /// What the user sees after the drop: the list moved as `onMove` moves it, except the named limit.
    static func expected(_ list: [TaskItem], from: Int, to: Int, anchors: Set<UUID>) -> [UUID] {
        var ids = list.map(\.id)
        ids.move(fromOffsets: IndexSet(integer: from), toOffset: to)
        let dragged = list[from].id
        guard let place = ids.firstIndex(of: dragged), place > 0, place < ids.count - 1,
              anchors.contains(ids[place - 1]), anchors.contains(ids[place + 1]) else { return ids }
        let minute = { (id: UUID) in list.first { $0.id == id }.flatMap(\.dueDate)
            .map { calendar.dateComponents([.hour, .minute], from: $0) }.map { $0.hour! * 60 + $0.minute! } }
        guard minute(ids[place - 1]) == minute(ids[place + 1]) else { return ids }
        ids.remove(at: place)
        var end = place
        while end < ids.count, anchors.contains(ids[end]), minute(ids[end]) == minute(ids[place - 1]) { end += 1 }
        ids.insert(dragged, at: end)
        return ids
    }

    @Test("Any list, any drag: the row stands where it was dropped, anchors stay, nothing joins or leaves",
          arguments: 0..<300, [8, 12])
    @MainActor func anyDrag(seed: Int, hour: Int) throws {
        let clock = NowOrderTests.at(hour)
        let store = try TestStore()
        var rng = Seeded(state: UInt64(seed))
        let tasks = Self.randomList(&rng)
        tasks.forEach(store.context.insert)
        try store.context.save()

        for step in 0..<25 {
            let now = ViewRules.now(in: tasks, now: clock, calendar: Self.calendar)
            let list = now.all
            let from = Int.random(in: 0..<list.count, using: &rng)
            let to = Int.random(in: 0...list.count, using: &rng)
            let slotsBefore = list.map(\.nowSlot)
            let isAnchor = now.anchorIDs.contains(list[from].id)
            let stays = isAnchor || to == from || to == from + 1
            let want = stays ? list.map(\.id) : Self.expected(list, from: from, to: to, anchors: now.anchorIDs)

            let wrote = TaskActions.moveNow(now, from: IndexSet(integer: from), to: to, calendar: Self.calendar)

            let after = ViewRules.now(in: tasks, now: clock, calendar: Self.calendar)
            let context = "seed \(seed), \(hour):00, step \(step), from \(from) to \(to), slots \(slotsBefore)"
            #expect(after.all.map(\.id) == want, "\(context)")
            #expect(after.count == now.count, "\(context)")
            #expect(after.anchorIDs == now.anchorIDs, "\(context)")
            if stays {
                #expect(!wrote, "\(context)")
                #expect(list.map(\.nowSlot) == slotsBefore, "\(context)")
            }
        }
    }
}

/// AC-14 (#1045): whether a shown row of "Now" draws its line is a pure function of its place, so after any
/// sequence of drags the lines stand as in a list built fresh. `total` is every row of "Now"; the fold button
/// ("N more" / "Show less") stands exactly when `total > limit`, and nothing under it may carry a line.
@Suite("Lines under the rows of Now") struct NowLineTests {
    typealias Block = NowBlock<EmptyView, EmptyView>

    static func lines(shown: Int, total: Int, lineUnderLast: Bool) -> [Bool] {
        (0..<shown).map { Block.hasLine(at: $0, shown: shown, total: total, lineUnderLast: lineUnderLast) }
    }

    @Test("Any count, folded or not, any host: a line under every row but the last; the last only when the host asks and no fold button follows",
          arguments: 0..<300)
    func anyList(seed: Int) {
        var rng = NowMoveAnyListTests.Seeded(state: UInt64(seed))
        let total = Int.random(in: 1...12, using: &rng)
        let folded = Bool.random(using: &rng)
        let lineUnderLast = Bool.random(using: &rng)
        let shown = folded ? min(total, Block.limit) : total
        let lines = Self.lines(shown: shown, total: total, lineUnderLast: lineUnderLast)
        let context = "seed \(seed): total \(total), folded \(folded), lineUnderLast \(lineUnderLast)"

        // Between two shown rows there is always a line.
        #expect(lines.dropLast().allSatisfy { $0 }, "\(context)")
        // Under the last shown row: only where the host says nothing follows and there is no fold button at all.
        let foldButton = total > Block.limit
        #expect(lines.last == (lineUnderLast && !foldButton), "\(context)")
        #expect([shown - 1, shown].contains(lines.filter { $0 }.count), "\(context)")
    }

    @Test("One row: a line only where the host asks for one")
    func oneRow() {
        #expect(Self.lines(shown: 1, total: 1, lineUnderLast: false) == [false])
        #expect(Self.lines(shown: 1, total: 1, lineUnderLast: true) == [true])
    }

    @Test("Exactly five: four lines, the fifth as the host says")
    func exactlyFive() {
        #expect(Self.lines(shown: 5, total: 5, lineUnderLast: false) == [true, true, true, true, false])
        #expect(Self.lines(shown: 5, total: 5, lineUnderLast: true) == [true, true, true, true, true])
    }

    @Test("Six, folded: the fifth shown row has no line, \"1 more\" follows, whatever the host says")
    func sixFolded() {
        for lineUnderLast in [false, true] {
            #expect(Self.lines(shown: 5, total: 6, lineUnderLast: lineUnderLast) == [true, true, true, true, false])
        }
    }

    @Test("Six, unfolded: the sixth row has no line, \"Show less\" follows, whatever the host says")
    func sixUnfolded() {
        for lineUnderLast in [false, true] {
            #expect(Self.lines(shown: 6, total: 6, lineUnderLast: lineUnderLast) == [true, true, true, true, true, false])
        }
    }
}
