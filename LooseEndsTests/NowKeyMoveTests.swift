import Foundation
import SwiftData
import SwiftUI
import Testing
@testable import LooseEnds

/// ⌥↑/⌥↓ on the Mac's "Now" rows (#1047, Epic #1042 S4): `NowKeyMove.resolve` turns the key into the two indices
/// `TaskActions.moveNow` takes, or into `nil` (the key is not taken, nothing is written). The general claim comes
/// first (CLAUDE.md „Generisch prüfen, nicht am Beispiel“): seeded random lists, foldings, selections and directions
/// with the property as expectation; the named edges follow.
@Suite("⌥ arrows in Now, any list") struct NowKeyMoveAnyListTests {
    typealias Seeded = NowMoveAnyListTests.Seeded
    static let calendar = NowOrderTests.calendar
    static let morning = NowOrderTests.morning
    @MainActor static var limit: Int { NowBlock<EmptyView, EmptyView>.limit }

    /// What the rule must answer, written out from the spec (rules 1–5).
    static func expected(_ direction: NowKeyMove.Direction, selection: UUID?, shown: [UUID], anchors: Set<UUID>,
                         textFocused: Bool) -> NowKeyMove.Move? {
        guard !textFocused, let selection, let index = shown.firstIndex(of: selection),
              !anchors.contains(selection) else { return nil }
        switch direction {
        case .up: return index == 0 ? nil : NowKeyMove.Move(from: index, to: index - 1)
        case .down: return index == shown.count - 1 ? nil : NowKeyMove.Move(from: index, to: index + 2)
        }
    }

    @Test("Any list, any folding, any selection, any key: nil exactly at the rule's limits, else one place")
    @MainActor func anyKey() {
        var rng = Seeded(state: 1047)
        for round in 0..<2000 {
            let all = (0..<Int.random(in: 1...12, using: &rng)).map { _ in UUID() }
            let anchors = Set(all.filter { _ in Bool.random(using: &rng) })
            let folded = Bool.random(using: &rng)
            let shown = folded ? Array(all.prefix(Self.limit)) : all
            let selection: UUID? = switch Int.random(in: 0..<6, using: &rng) {
            case 0: nil
            case 1: UUID()
            case 2: all.last
            default: shown.randomElement(using: &rng)
            }
            let direction: NowKeyMove.Direction = Bool.random(using: &rng) ? .up : .down
            let textFocused = Int.random(in: 0..<5, using: &rng) == 0

            let got = NowKeyMove.resolve(direction, selection: selection, shown: shown, anchors: anchors,
                                         textFocused: textFocused)

            let want = Self.expected(direction, selection: selection, shown: shown, anchors: anchors,
                                     textFocused: textFocused)
            #expect(got == want, "round \(round), \(direction), folded \(folded), \(all.count) rows")
        }
    }

    /// Anchors at distinct minutes (the spec excludes ties of two anchors at one minute); free rows due today or
    /// lined up, with a slot or none, slots never on an anchor's minute; sometimes a Knäuel beside the list.
    static func randomList(_ rng: inout Seeded) -> [TaskItem] {
        var minutes = [570, 600, 660, 840, 960].shuffled(using: &rng)
        let slots: [Double?] = [nil, nil, nil, 500, 620, 700, 700, 900, 1000]
        var tasks = (0..<Int.random(in: 1...12, using: &rng)).map { index -> TaskItem in
            switch Int.random(in: 0..<4, using: &rng) {
            case 0 where !minutes.isEmpty:
                let minute = minutes.removeLast()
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
        if Bool.random(using: &rng) {
            let knaeuel = NowRuleTests.task("Knäuel", rank: 9)
            knaeuel.knaeuelAt = morning
            tasks.append(knaeuel)
        }
        return tasks
    }

    @Test("Any list, any key that is taken: the row swaps with its neighbour, nothing else changes (AC-3, AC-6)",
          arguments: 0..<300, [8, 12])
    @MainActor func anyTakenKeyMovesOnePlace(seed: Int, hour: Int) throws {
        // At 12:00 the times of the morning have passed and their rows are free (#1060).
        let clock = NowOrderTests.at(hour)
        let store = try TestStore()
        var rng = Seeded(state: UInt64(seed))
        let tasks = Self.randomList(&rng)
        tasks.forEach(store.context.insert)
        try store.context.save()
        let revisions = try store.context.fetchCount(FetchDescriptor<Revision>())

        for step in 0..<12 {
            let now = ViewRules.now(in: tasks, now: clock, calendar: Self.calendar)
            let ids = now.all.map(\.id)
            let shown = Bool.random(using: &rng) ? Array(ids.prefix(Self.limit)) : ids
            let selection = shown.randomElement(using: &rng)
            let direction: NowKeyMove.Direction = Bool.random(using: &rng) ? .up : .down
            let slotsBefore = tasks.map(\.nowSlot)
            let context = "seed \(seed), \(hour):00, step \(step), \(direction), slots \(now.all.map(\.nowSlot))"

            guard let move = NowKeyMove.resolve(direction, selection: selection, shown: shown,
                                                anchors: now.anchorIDs, textFocused: false) else {
                // The rule never writes by itself (AC-5).
                #expect(tasks.map(\.nowSlot) == slotsBefore, "\(context)")
                continue
            }
            let wrote = TaskActions.moveNow(now, from: IndexSet(integer: move.from), to: move.to, calendar: Self.calendar)
            try store.context.save()

            let after = ViewRules.now(in: tasks, now: clock, calendar: Self.calendar)
            var want = ids
            let neighbour = direction == .up ? move.from - 1 : move.from + 1
            want.swapAt(move.from, neighbour)
            #expect(wrote, "\(context)")
            #expect(after.all.map(\.id) == want, "\(context)")
            #expect(after.anchorIDs == now.anchorIDs, "\(context)")
            #expect(after.count == now.count, "\(context)")
            #expect(after.knaeuel?.id == now.knaeuel?.id, "\(context)")
            #expect(ViewRules.nowCount(in: tasks, now: clock, calendar: Self.calendar) == now.count, "\(context)")
        }
        #expect(try store.context.fetchCount(FetchDescriptor<Revision>()) == revisions, "A key move leaves no revision")
    }
}

/// The named edges of the rule (spec, test plan).
@Suite("⌥ arrows in Now, edges") struct NowKeyMoveTests {
    static let ids = (0..<8).map { _ in UUID() }

    static func resolve(_ direction: NowKeyMove.Direction, _ selection: UUID?, shown: [UUID] = ids,
                        anchors: Set<UUID> = [], textFocused: Bool = false) -> NowKeyMove.Move? {
        NowKeyMove.resolve(direction, selection: selection, shown: shown, anchors: anchors, textFocused: textFocused)
    }

    @Test("Folded, the fifth of eight rows does not move down into the hidden ones (AC-4)")
    func foldedFifthDown() {
        let shown = Array(Self.ids.prefix(5))
        #expect(Self.resolve(.down, Self.ids[4], shown: shown) == nil)
        #expect(Self.resolve(.up, Self.ids[4], shown: shown) == NowKeyMove.Move(from: 4, to: 3))
    }

    @Test("The first row does not move up; the last shown row does not move down (AC-4)")
    func edges() {
        #expect(Self.resolve(.up, Self.ids[0]) == nil)
        #expect(Self.resolve(.down, Self.ids[7]) == nil)
        #expect(Self.resolve(.down, Self.ids[0]) == NowKeyMove.Move(from: 0, to: 2))
    }

    @Test("Below an anchor at the top, up moves the row in front of it (AC-3)")
    @MainActor func upOverTopAnchor() throws {
        let dentist = NowMoveTests.anchor("Zahnarzt", 9, 30)
        let anna = NowMoveTests.free("Anna anrufen", slot: 600)
        let all = [dentist, anna]
        let now = ViewRules.now(in: all, now: NowMoveTests.morning, calendar: NowMoveTests.calendar)
        let move = Self.resolve(.up, anna.id, shown: now.all.map(\.id), anchors: now.anchorIDs)
        #expect(move == NowKeyMove.Move(from: 1, to: 0))
        guard let move else { return }
        #expect(NowMoveTests.drag(all, from: move.from, to: move.to))
        #expect(NowMoveTests.order(all) == [anna.id, dentist.id])
    }

    @Test("Above two anchors side by side, down puts the row between them in one step (AC-3)")
    @MainActor func downBetweenTwoAnchors() throws {
        let anna = NowMoveTests.free("Anna anrufen", slot: 500)
        let dentist = NowMoveTests.anchor("Zahnarzt", 9, 30)
        let call = NowMoveTests.anchor("Telefonat", 14)
        let all = [anna, dentist, call]
        #expect(NowMoveTests.order(all) == [anna.id, dentist.id, call.id])
        let now = ViewRules.now(in: all, now: NowMoveTests.morning, calendar: NowMoveTests.calendar)
        let move = Self.resolve(.down, anna.id, shown: now.all.map(\.id), anchors: now.anchorIDs)
        #expect(move == NowKeyMove.Move(from: 0, to: 2))
        guard let move else { return }
        #expect(NowMoveTests.drag(all, from: move.from, to: move.to))
        #expect(NowMoveTests.order(all) == [dentist.id, anna.id, call.id])
    }

    @Test("A row whose time passed today moves one place up and back down from where its time stood (#1060 AC-7)")
    @MainActor func passedRowMovesOnePlace() throws {
        let first = NowMoveTests.free("Wäsche", slot: 480)
        let passed = NowMoveTests.anchor("Bäcker", 9)
        let third = NowMoveTests.free("Angebot", slot: 660)
        let all = [third, passed, first]
        func now() -> ViewRules.NowTasks {
            ViewRules.now(in: all, now: NowOrderTests.ten, calendar: NowMoveTests.calendar)
        }
        func press(_ direction: NowKeyMove.Direction) throws {
            let now = now()
            let move = try #require(Self.resolve(direction, passed.id, shown: now.all.map(\.id), anchors: now.anchorIDs))
            #expect(TaskActions.moveNow(now, from: IndexSet(integer: move.from), to: move.to, calendar: NowMoveTests.calendar))
        }
        #expect(now().all.map(\.id) == [first.id, passed.id, third.id])

        try press(.up)
        #expect(now().all.map(\.id) == [passed.id, first.id, third.id])
        #expect(passed.nowSlot != nil)
        try press(.down)
        #expect(now().all.map(\.id) == [first.id, passed.id, third.id])
        try press(.down)
        #expect(now().all.map(\.id) == [first.id, third.id, passed.id])
    }

    @Test("An anchor, no selection or a selection outside the shown rows is not moved (AC-2, AC-5)")
    func notTaken() {
        let anchor = Self.ids[3]
        for direction in [NowKeyMove.Direction.up, .down] {
            #expect(Self.resolve(direction, anchor, anchors: [anchor]) == nil)
            #expect(Self.resolve(direction, nil) == nil)
            #expect(Self.resolve(direction, UUID()) == nil)
            #expect(Self.resolve(direction, Self.ids[6], shown: Array(Self.ids.prefix(5))) == nil)
        }
    }

    @Test("While the writing line holds the focus, the key stays there (AC-5)")
    func writingLine() {
        #expect(Self.resolve(.down, Self.ids[2], textFocused: true) == nil)
        #expect(Self.resolve(.up, Self.ids[2], textFocused: true) == nil)
    }

    @Test("A list of one row moves neither way (AC-4)")
    func oneRow() {
        let only = [Self.ids[0]]
        #expect(Self.resolve(.up, only[0], shown: only) == nil)
        #expect(Self.resolve(.down, only[0], shown: only) == nil)
    }
}
