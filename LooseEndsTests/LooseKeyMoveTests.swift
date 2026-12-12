import Foundation
import SwiftData
import Testing
@testable import LooseEnds

/// ⌥↑/⌥↓ on the Mac in the block "no date" of "Loose ends" (#1067, Epic #1064 S3): `TaskActions.moveLooseByKey` takes
/// the block as the list renders it (`ViewRules.bySlotThenWeight`), the chosen row and the direction, decides with the
/// rule of "Now" (`NowKeyMove.resolve`, locked rows in place of anchors) and writes through `moveLoose`. No revision.
@Suite("⌥-arrows in Loose ends (#1067)") struct LooseKeyMoveTests {
    @MainActor static func block(_ count: Int, in store: TestStore) -> [TaskItem] {
        (1...count).map { LooseMoveTests.task("R\($0)", minute: $0, in: store) }
    }

    @MainActor static func key(_ tasks: [TaskItem], _ selection: UUID?, _ direction: NowKeyMove.Direction,
                               locked: Set<UUID> = [], textFocused: Bool = false) -> Bool {
        TaskActions.moveLooseByKey(LooseMoveTests.block(tasks), selection: selection, direction: direction,
                                   locked: locked, textFocused: textFocused)
    }

    @Test("⌥↓ moves the chosen row one place down, ⌥↑ back (AC-2)")
    @MainActor func downAndUp() throws {
        let store = try TestStore()
        let all = Self.block(4, in: store)
        #expect(Self.key(all, all[1].id, .down))
        #expect(LooseMoveTests.order(all) == [all[0].id, all[2].id, all[1].id, all[3].id])
        #expect(Self.key(all, all[1].id, .up))
        #expect(LooseMoveTests.order(all) == all.map(\.id))
    }

    @Test("⌥↑ on the top row and ⌥↓ on the last row move nothing (AC-3)")
    @MainActor func edges() throws {
        let store = try TestStore()
        let all = Self.block(3, in: store)
        #expect(!Self.key(all, all[0].id, .up))
        #expect(!Self.key(all, all[2].id, .down))
        #expect(all.allSatisfy { $0.looseSlot == nil })
    }

    @Test("No choice, a row outside the block, a locked row or a focused text field move nothing (AC-3, AC-5)")
    @MainActor func refused() throws {
        let store = try TestStore()
        let all = Self.block(3, in: store)
        #expect(!Self.key(all, nil, .down))
        #expect(!Self.key(all, UUID(), .down))
        #expect(!Self.key(all, all[1].id, .down, locked: [all[1].id]))
        #expect(!Self.key(all, all[1].id, .down, textFocused: true))
        #expect(all.allSatisfy { $0.looseSlot == nil })
    }

    @Test("A row passes over a locked neighbour like over any row (AC-5)")
    @MainActor func overLocked() throws {
        let store = try TestStore()
        let all = Self.block(3, in: store)
        #expect(Self.key(all, all[0].id, .down, locked: [all[1].id]))
        #expect(LooseMoveTests.order(all) == [all[1].id, all[0].id, all[2].id])
    }

    @Test("A key move writes no revision (AC-6)")
    @MainActor func noRevision() throws {
        let store = try TestStore()
        let all = Self.block(3, in: store)
        try store.context.save()
        let revisions = try store.context.fetchCount(FetchDescriptor<Revision>())
        #expect(Self.key(all, all[2].id, .up))
        try store.context.save()
        #expect(try store.context.fetchCount(FetchDescriptor<Revision>()) == revisions)
    }

    /// The general claim (AC-4): for ANY block, ANY chosen row and ANY direction, the chosen row stands exactly one
    /// place further and every other row keeps its order; at an edge, on a locked row or without a choice nothing
    /// changes. Random blocks (seeded), many key presses one after the other on the same block.
    @Test("Any block, any key: exactly one place, the rest in order", arguments: 0..<500)
    @MainActor func anyKey(seed: Int) throws {
        let store = try TestStore()
        var rng = NowMoveAnyListTests.Seeded(state: UInt64(seed) &+ 1067)
        let tasks = LooseMoveAnyBlockTests.randomBlock(&rng, in: store)
        let locked: Set<UUID> = Bool.random(using: &rng) ? [tasks.randomElement(using: &rng)!.id] : []

        for step in 0..<20 {
            let before = LooseMoveTests.order(tasks)
            let pick = Int.random(in: -1..<before.count, using: &rng)
            let selection = pick < 0 ? nil : before[pick]
            let direction: NowKeyMove.Direction = Bool.random(using: &rng) ? .up : .down
            let slotsBefore = tasks.map(\.looseSlot)

            let moved = TaskActions.moveLooseByKey(LooseMoveTests.block(tasks), selection: selection,
                                                   direction: direction, locked: locked, textFocused: false)

            var want = before
            let allowed: Bool
            if let selection, !locked.contains(selection), let index = before.firstIndex(of: selection) {
                let target = direction == .up ? index - 1 : index + 1
                allowed = want.indices.contains(target)
                if allowed { want.swapAt(index, target) }
            } else {
                allowed = false
            }
            let context = "seed \(seed), step \(step), pick \(pick), \(direction)"
            #expect(moved == allowed, "\(context)")
            #expect(LooseMoveTests.order(tasks) == want, "\(context)")
            if !allowed { #expect(tasks.map(\.looseSlot) == slotsBefore, "\(context)") }
        }
    }
}
