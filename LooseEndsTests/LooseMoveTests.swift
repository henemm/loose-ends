import Foundation
import SwiftData
import Testing
@testable import LooseEnds

/// Dragging a row of the block "no date" in "Loose ends" (#1066, Epic #1064 S2): `TaskActions.moveLoose` writes the
/// `looseSlot` that makes the rule of #1065 (`ViewRules.bySlotThenWeight`) show the row exactly where it was dropped,
/// and only where needed those of a few neighbours; no revision (ADR-6, like `nowSlot`). `from`/`to` follow `onMove`:
/// the destination counts before the removal. Every test reads the order by sorting with the rule, never the slot
/// value alone.
@Suite("Dragging in Loose ends (#1066)") struct LooseMoveTests {
    /// The block as the list renders it.
    static func block(_ tasks: [TaskItem]) -> [TaskItem] { tasks.sorted(by: ViewRules.bySlotThenWeight) }

    static func order(_ tasks: [TaskItem]) -> [UUID] { block(tasks).map(\.id) }

    @MainActor static func task(_ text: String, slot: Double? = nil, urgency: Urgency? = nil, importance: Importance? = nil,
                                minute: Int, in store: TestStore) -> TaskItem {
        let task = TaskItem(rawText: text)
        task.status = .active
        task.urgency = urgency
        task.importance = importance
        task.looseSlot = slot
        task.capturedAt = Date(timeIntervalSinceReferenceDate: 800_000_000 + Double(minute) * 60)
        store.context.insert(task)
        return task
    }

    /// Runs one drag the way the list does: on the rendered block.
    @discardableResult
    static func drag(_ tasks: [TaskItem], from: Int, to: Int) -> Bool {
        TaskActions.moveLoose(block(tasks), from: IndexSet(integer: from), to: to)
    }

    // MARK: Named edge cases (AC-5)

    @Test("Three rows without a place: Z dropped between X and Y gives X, Z, Y; Y keeps no place (AC-5)")
    @MainActor func betweenRowsWithoutPlace() throws {
        let store = try TestStore()
        let x = Self.task("X", minute: 1, in: store)
        let y = Self.task("Y", minute: 2, in: store)
        let z = Self.task("Z", minute: 3, in: store)
        let all = [x, y, z]
        #expect(Self.order(all) == [x.id, y.id, z.id])

        #expect(Self.drag(all, from: 2, to: 1))

        #expect(Self.order(all) == [x.id, z.id, y.id])
        #expect(x.looseSlot != nil)
        #expect(z.looseSlot != nil)
        #expect(y.looseSlot == nil)
    }

    @Test("Places 1, 2, 3: the last dragged to the top stands first, the others unchanged (AC-5)")
    @MainActor func topEdge() throws {
        let store = try TestStore()
        let all = (1...3).map { Self.task("R\($0)", slot: Double($0), minute: $0, in: store) }

        #expect(Self.drag(all, from: 2, to: 0))

        #expect(Self.order(all) == [all[2].id, all[0].id, all[1].id])
        #expect(all[2].looseSlot == 0)
        #expect(all[0].looseSlot == 1 && all[1].looseSlot == 2)
    }

    @Test("Places 1, 2, 3: the first dragged to the bottom stands last (AC-5)")
    @MainActor func bottomEdge() throws {
        let store = try TestStore()
        let all = (1...3).map { Self.task("R\($0)", slot: Double($0), minute: $0, in: store) }

        #expect(Self.drag(all, from: 0, to: 3))

        #expect(Self.order(all) == [all[1].id, all[2].id, all[0].id])
        #expect(all[0].looseSlot == 4)
        #expect(all[1].looseSlot == 2 && all[2].looseSlot == 3)
    }

    @Test("Two rows of place 5: a third dropped between them stands between them (AC-5)")
    @MainActor func tie() throws {
        let store = try TestStore()
        let upper = Self.task("Oben", slot: 5, urgency: .high, minute: 1, in: store)
        let lower = Self.task("Unten", slot: 5, minute: 2, in: store)
        let third = Self.task("Dritte", minute: 3, in: store)
        let all = [upper, lower, third]
        #expect(Self.order(all) == [upper.id, lower.id, third.id])

        #expect(Self.drag(all, from: 2, to: 1))

        #expect(Self.order(all) == [upper.id, third.id, lower.id])
    }

    @Test("A whole block without places, dropped at the very top: -1, the rest stays without a place (AC-5)")
    @MainActor func wholeBlockWithoutPlace() throws {
        let store = try TestStore()
        let all = (1...4).map { Self.task("R\($0)", minute: $0, in: store) }

        #expect(Self.drag(all, from: 3, to: 0))

        #expect(Self.order(all) == [all[3].id, all[0].id, all[1].id, all[2].id])
        #expect(all[3].looseSlot == -1)
        #expect(all[0..<3].allSatisfy { $0.looseSlot == nil })
    }

    // MARK: Own place (AC-4)

    @Test("A drop on its own place writes nothing and returns false (AC-4)", arguments: [0, 1, 2])
    @MainActor func ownPlace(from: Int) throws {
        let store = try TestStore()
        let all = [Self.task("A", slot: 1, minute: 1, in: store), Self.task("B", minute: 2, in: store),
                   Self.task("C", minute: 3, in: store)]
        let before = Self.block(all).map(\.looseSlot)

        #expect(!Self.drag(all, from: from, to: from))
        #expect(!Self.drag(all, from: from, to: from + 1))

        #expect(Self.block(all).map(\.looseSlot) == before)
    }

    @Test("More than one source or an index outside writes nothing (AC-4)")
    @MainActor func invalidMoves() throws {
        let store = try TestStore()
        let all = [Self.task("A", minute: 1, in: store), Self.task("B", minute: 2, in: store)]
        let block = Self.block(all)

        #expect(!TaskActions.moveLoose(block, from: IndexSet([0, 1]), to: 2))
        #expect(!TaskActions.moveLoose(block, from: IndexSet(integer: 5), to: 0))
        #expect(!TaskActions.moveLoose(block, from: IndexSet(integer: 0), to: 7))
        #expect(all.allSatisfy { $0.looseSlot == nil })
    }

    // MARK: Saved (AC-1, AC-3)

    @Test("Saved and read again through a fresh context, the dragged order stands; no revision (AC-1, AC-3)")
    @MainActor func survivesSaveWithoutRevision() throws {
        let store = try TestStore()
        let all = (1...4).map { Self.task("R\($0)", minute: $0, in: store) }
        try store.context.save()
        let revisions = try store.context.fetchCount(FetchDescriptor<Revision>())

        #expect(Self.drag(all, from: 3, to: 1))
        try store.context.save()
        let dragged = Self.order(all)

        let fresh = ModelContext(store.container)
        let reloaded = try fresh.fetch(FetchDescriptor<TaskItem>())
        #expect(Self.order(reloaded) == dragged)
        #expect(try store.context.fetchCount(FetchDescriptor<Revision>()) == revisions)
    }
}

/// The general claim (Henning, 2026-12-05: „ein generischer Ansatz, der beliebige Fälle erfüllt“), not a list of
/// examples: for ANY block "no date" and ANY drag to ANY place, the row afterwards stands exactly where it was
/// dropped, every other row keeps its order, and only the dragged row and a run of neighbours right around it
/// are written; no revision. Blocks are drawn at random (seeded, so a failure repeats) with places from a few shared
/// values (ties) or none, and any weight; then many drags one after the other on the same block, so places written
/// by earlier drags are the neighbours of later ones. No anchors here: every row is free.
@Suite("Dragging in Loose ends, any block (#1066)") struct LooseMoveAnyBlockTests {
    static let slots: [Double?] = [nil, nil, nil, -2, 0, 1, 1, 2.5, 7, 100]
    static let urgencies: [Urgency?] = [nil, .low, .medium, .high]
    static let importances: [Importance?] = [nil, .low, .medium, .high]

    @MainActor static func randomBlock(_ rng: inout NowMoveAnyListTests.Seeded, in store: TestStore) -> [TaskItem] {
        (0..<Int.random(in: 2...12, using: &rng)).map { index in
            let task = TaskItem(rawText: "Reihe \(index)")
            task.status = .active
            task.looseSlot = slots.randomElement(using: &rng)!
            task.urgency = urgencies.randomElement(using: &rng)!
            task.importance = importances.randomElement(using: &rng)!
            // Distinct capture times: no two rows tie completely, so the rendered order is one order.
            task.capturedAt = Date(timeIntervalSinceReferenceDate: 800_000_000 + Double(index) * 60)
            store.context.insert(task)
            return task
        }
    }

    @Test("Any block, any drag: the row stands where it was dropped, the rest keeps its order, few writes",
          arguments: 0..<500)
    @MainActor func anyDrag(seed: Int) throws {
        let store = try TestStore()
        var rng = NowMoveAnyListTests.Seeded(state: UInt64(seed) &+ 1066)
        let tasks = Self.randomBlock(&rng, in: store)
        try store.context.save()
        let revisions = try store.context.fetchCount(FetchDescriptor<Revision>())

        for step in 0..<20 {
            let block = LooseMoveTests.block(tasks)
            let from = Int.random(in: 0..<block.count, using: &rng)
            let to = Int.random(in: 0...block.count, using: &rng)
            let slotsBefore = Dictionary(uniqueKeysWithValues: block.map { ($0.id, $0.looseSlot) })
            let stays = to == from || to == from + 1
            var want = block.map(\.id)
            if !stays { want.move(fromOffsets: IndexSet(integer: from), toOffset: to) }

            let wrote = TaskActions.moveLoose(block, from: IndexSet(integer: from), to: to)

            let after = LooseMoveTests.order(tasks)
            let context = "seed \(seed), step \(step), from \(from) to \(to), slots \(block.map(\.looseSlot))"
            #expect(after == want, "\(context)")
            #expect(wrote == !stays, "\(context)")
            let changed = tasks.filter { $0.looseSlot != slotsBefore[$0.id] ?? nil }.map(\.id)
            if stays {
                #expect(changed.isEmpty, "\(context)")
                continue
            }
            // Only the dragged row and a run of neighbours touching it in the new order are written.
            let dragged = block[from].id
            let places = Set(changed.compactMap { after.firstIndex(of: $0) } + [after.firstIndex(of: dragged)!]).sorted()
            #expect(places.last! - places.first! + 1 == places.count, "\(context): written rows not one run \(places)")
        }
        #expect(try store.context.fetchCount(FetchDescriptor<Revision>()) == revisions)
    }
}
