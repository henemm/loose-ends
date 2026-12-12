import Foundation
import SwiftData

/// The actions on a task (data model doc, "Aktionen auf einer Aufgabe"). Pure over the model
/// objects; the caller saves, except for `delete`, which saves in two steps on purpose.
enum TaskActions {
    /// Deletes a task; its subtasks stay as tasks of their own (Henning, 2026-10-21, #605). On build 103
    /// they vanished on the iPhone although the relationship no longer cascades: a device with an older
    /// build (the watch keeps its own synced store) cascades a deletion it imports and exports that back.
    /// So a task with subtasks is never deleted as a record: they are let go of and it is marked
    /// `.removed`, which every list leaves out. No device ever sees a deletion, whatever build it runs.
    /// A task without subtasks is deleted as before. Returns the lifted subtasks.
    @discardableResult
    static func delete(_ task: TaskItem, in context: ModelContext) throws -> [TaskItem] {
        let lifted = task.subtasks ?? []
        if lifted.isEmpty {
            context.delete(task)
        } else {
            for subtask in lifted { subtask.parent = nil }
            task.status = .removed
            task.nextRank = nil
            task.nowSlot = nil
            task.looseSlot = nil
            task.knaeuelAt = nil
        }
        try context.save()
        return lifted
    }

    enum MoveTarget: Hashable, Sendable {
        case tomorrow, weekend, nextWeek
        case date(Date)
    }

    /// Done. A repeating task does not end: it records the completion and rolls forward (ADR-7). The
    /// next round counts from the series' anchor (#552), not from a due date moved for one round, and
    /// lands on the first round after now, so a round moved past its successor does not roll back.
    static func complete(_ task: TaskItem, now: Date = Date(), calendar: Calendar = .current) {
        if var rule = task.repeatRule {
            let record = CompletionRecord(task: task, completedAt: now, dueDateAtCompletion: task.dueDate)
            task.completions = (task.completions ?? []) + [record]
            var next = rule.nextDueDate(previousDue: rule.anchor ?? task.dueDate, completedOn: now, calendar: calendar)
            var rounds = 0
            while next <= now, rounds < 1000 {
                next = rule.nextDueDate(previousDue: next, completedOn: now, calendar: calendar)
                rounds += 1
            }
            task.dueDate = next
            if rule.hour != nil { task.dueHasTime = true }   // the anchor carries the rule's time back after a day-only move
            rule.anchor = next
            task.repeatRule = rule
            task.placeRemindedAt = nil   // the place is armed again for the next round (#226)
            task.nowSlot = nil   // the next round starts without a place in "Now" (#1044)
            task.looseSlot = nil   // nor in the undated block of "Loose ends" (#1065)
            // The next round is not the avoided one (#643): the mark falls, "Zählt" stays.
            if task.knaeuelAt != nil { releaseKnaeuel(task, contexts: [], projects: [], now: now) }
            return
        }
        task.status = .done
        task.completedAt = now
        task.nextRank = nil
        task.nowSlot = nil
        task.looseSlot = nil
        // The Knäuel mark stays on the done task (#643, #645): `isKnaeuel` reads false once it is
        // not open, the week's string counts it as a bead, and "Completed" can show what it was.
    }

    /// Back from Done. Completion records stay; the Knäuel mark does not come back with the task
    /// (#643): another task may hold it by now.
    static func restore(_ task: TaskItem, now: Date = Date()) {
        task.status = .active
        task.completedAt = nil
        if task.knaeuelAt != nil { releaseKnaeuel(task, contexts: [], projects: [], now: now) }
    }

    /// Into Next up at the end of the list, or out of it.
    static func toggleNext(_ task: TaskItem, among all: [TaskItem]) {
        if task.nextRank != nil {
            task.nextRank = nil
            return
        }
        let highest = all.compactMap(\.nextRank).max() ?? 0
        task.nextRank = highest + 1
    }

    /// Drag in Next up: the rows land in their new place and every rank is renumbered 1...n.
    static func moveNext(_ ordered: [TaskItem], from source: IndexSet, to destination: Int) {
        var items = ordered
        items.move(fromOffsets: source, toOffset: destination)
        for (index, task) in items.enumerated() {
            task.nextRank = Double(index + 1)
        }
    }

    /// Drag in "Now" (#1045): `now` as `ViewRules.now` built it, `from`/`to` as `onMove` gives them for `now.all` (the
    /// destination counts before the removal). Writes the `nowSlot` that makes `ViewRules.now` show the row
    /// exactly at the drop, and only where needed those of a few neighbours; no revision, as in `moveNext`.
    /// A row whose time passed today moves like any free one; with its slot it leaves `passedIDs` (#1060).
    /// An anchor or a drop on its own place writes nothing and returns `false`, the caller saves on `true`.
    @discardableResult
    static func moveNow(_ now: ViewRules.NowTasks, from source: IndexSet, to destination: Int,
                        calendar: Calendar = .current) -> Bool {
        let (rows, anchors) = (now.all, now.anchorIDs)
        guard source.count == 1, let from = source.first, rows.indices.contains(from),
              (0...rows.count).contains(destination), destination != from, destination != from + 1,
              !anchors.contains(rows[from].id) else { return false }
        var order = rows
        let dragged = order.remove(at: from)
        let place = destination > from ? destination - 1 : destination
        order.insert(dragged, at: place)
        let timed = anchors.union(now.passedIDs)
        let keys = order.map { ViewRules.nowKey($0, timed: timed.contains($0.id), calendar: calendar) }
        NowDrop(order: order, keys: keys, anchors: anchors, place: place, slot: \.nowSlot).write()
        return true
    }

    /// Drag in the block "no date" of "Loose ends" (#1066): `block` is that block exactly as the list renders it
    /// (`ViewRules.bySlotThenWeight`), `from`/`to` as `onMove` gives them. Writes the `looseSlot` that shows the row
    /// exactly at the drop, and only where needed those of a few neighbours; no anchors, no revision (ADR-6).
    /// A drop on its own place or an invalid move writes nothing and returns `false`, the caller saves on `true`.
    @discardableResult
    static func moveLoose(_ block: [TaskItem], from source: IndexSet, to destination: Int) -> Bool {
        guard source.count == 1, let from = source.first, block.indices.contains(from),
              (0...block.count).contains(destination), destination != from, destination != from + 1 else { return false }
        var order = block
        let dragged = order.remove(at: from)
        let place = destination > from ? destination - 1 : destination
        order.insert(dragged, at: place)
        NowDrop(order: order, keys: order.map(\.looseSlot), anchors: [], place: place, slot: \.looseSlot).write()
        return true
    }

    /// ⌥↑/⌥↓ on the Mac in the block "no date" of "Loose ends" (#1067): `block` as the list renders it, the rule of
    /// "Now" (`NowKeyMove.resolve`, `locked` rows such as the struck-through one in its Done window in place of
    /// anchors), then `moveLoose`. No revision; the caller saves on `true`.
    @discardableResult
    static func moveLooseByKey(_ block: [TaskItem], selection: UUID?, direction: NowKeyMove.Direction,
                               locked: Set<UUID>, textFocused: Bool) -> Bool {
        guard let move = NowKeyMove.resolve(direction, selection: selection, shown: block.map(\.id), anchors: locked,
                                            textFocused: textFocused) else { return false }
        return moveLoose(block, from: IndexSet(integer: move.from), to: move.to)
    }

    /// Parking takes the Knäuel mark (#643): a parked task is not the one being avoided today.
    static func park(_ task: TaskItem, now: Date = Date()) {
        task.status = .parked
        task.parkedAt = now
        task.nextRank = nil
        task.nowSlot = nil
        task.looseSlot = nil
        if task.knaeuelAt != nil { releaseKnaeuel(task, contexts: [], projects: [], now: now) }
    }

    // MARK: - Das Knäuel and Zählt (#643, #645)

    /// Makes the task "Das Knäuel" (#643), taking the mark from any other task that holds it. Every
    /// change is a user revision (ADR-6). Returns the task the mark came from, if any.
    @discardableResult
    static func setKnaeuel(
        _ task: TaskItem,
        among all: [TaskItem],
        contexts: [TaskContext],
        projects: [Project],
        now: Date = Date()
    ) -> TaskItem? {
        let previous = ViewRules.knaeuel(in: all)
        if let previous, previous.id != task.id {
            RevisionService.set(.knaeuel, to: nil, on: previous, contexts: contexts, projects: projects, now: now)
        }
        guard task.knaeuelAt == nil else { return nil }
        RevisionService.set(.knaeuel, to: now.ISO8601Format(), on: task, contexts: contexts, projects: projects, now: now)
        return previous?.id == task.id ? nil : previous
    }

    /// "Kein Knäuel mehr" (#643): the mark goes, the task stays as it is. The catalogs are not read
    /// for this field, so Done, Park and Restore pass none.
    static func releaseKnaeuel(
        _ task: TaskItem,
        contexts: [TaskContext],
        projects: [Project],
        now: Date = Date()
    ) {
        RevisionService.set(.knaeuel, to: nil, on: task, contexts: contexts, projects: projects, now: now)
    }

    /// "Perle sammeln" on or off (#645), as a user revision. No limit on how many open tasks carry a
    /// bead (Henning, 2026-11-04, #818): a limit needed a dialog for "used up", and the string is
    /// what counts, not the number of marks.
    static func toggleCounts(
        _ task: TaskItem,
        contexts: [TaskContext],
        projects: [Project],
        now: Date = Date()
    ) {
        let encoded = task.countsAt == nil ? now.ISO8601Format() : nil
        RevisionService.set(.counts, to: encoded, on: task, contexts: contexts, projects: projects, now: now)
    }

    static func activate(_ task: TaskItem) {
        task.status = .active
        task.parkedAt = nil
    }

    /// Moves the due date to a day. Written as a user revision, so the correction is a learning
    /// example (ADR-5). Returns the new due date.
    @discardableResult
    static func move(
        _ task: TaskItem,
        to target: MoveTarget,
        contexts: [TaskContext],
        projects: [Project],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Date {
        let day = dueDate(for: target, now: now, calendar: calendar)
        RevisionService.set(.dueDate, to: day.ISO8601Format(), on: task, contexts: contexts, projects: projects, now: now)
        task.dueHasTime = false
        return day
    }

    /// A due date with or without a time, as a user revision (#548): a day-only date is stored at the
    /// start of its day, like the due editor does. Nil clears the date.
    static func setDue(
        _ task: TaskItem,
        to date: Date?,
        hasTime: Bool,
        contexts: [TaskContext],
        projects: [Project],
        now: Date = Date(),
        calendar: Calendar = .current
    ) {
        let stored = date.map { hasTime ? $0 : calendar.startOfDay(for: $0) }
        RevisionService.set(.dueDate, to: stored?.ISO8601Format(), on: task, contexts: contexts, projects: projects, now: now)
        task.dueHasTime = stored != nil && hasTime
    }

    /// Where the date picker of "Move → Date…" starts (#33): the current due day while it lies
    /// ahead, otherwise tomorrow — moving to today or into the past is never the likely intent.
    static func suggestedMoveDate(for task: TaskItem, now: Date = Date(), calendar: Calendar = .current) -> Date {
        let tomorrow = dueDate(for: .tomorrow, now: now, calendar: calendar)
        guard let due = task.dueDate else { return tomorrow }
        let day = calendar.startOfDay(for: due)
        return day >= tomorrow ? day : tomorrow
    }

    /// Tomorrow, the coming Saturday, the coming Monday, or a chosen day; always at start of day.
    static func dueDate(for target: MoveTarget, now: Date, calendar: Calendar) -> Date {
        let today = calendar.startOfDay(for: now)
        switch target {
        case .tomorrow:
            return calendar.date(byAdding: .day, value: 1, to: today) ?? today
        case .weekend:
            return next(weekday: 7, after: today, calendar: calendar)
        case .nextWeek:
            return next(weekday: 2, after: today, calendar: calendar)
        case .date(let date):
            return calendar.startOfDay(for: date)
        }
    }

    /// The next `weekday` (Calendar numbering, 1 = Sunday) strictly after `day`.
    private static func next(weekday: Int, after day: Date, calendar: Calendar) -> Date {
        let current = calendar.component(.weekday, from: day)
        var delta = (weekday - current + 7) % 7
        if delta == 0 { delta = 7 }
        return calendar.date(byAdding: .day, value: delta, to: day) ?? day
    }
}

/// The keys a drop in "Now" writes (#1045, spec steps 3–6). `order` is the list after the move, `keys` its keys
/// before it (`ViewRules.nowKey`), `place` the dragged row's index. Apart from the dragged row `order` is sorted
/// as `ViewRules.mix` sorts: keys ascending, timed rows first on a tie, rows without a key last. So the dragged row
/// stands at the drop once its key lies between its neighbours'; only where none fits are neighbours rekeyed.
/// Without anchors it is the general form of `ViewRules.bySlotThenWeight` (#1066); `slot` is the field it writes
/// (`nowSlot` for "Now", `looseSlot` for "Loose ends").
struct NowDrop {
    let order: [TaskItem]
    let keys: [Double?]
    let anchors: Set<UUID>
    let place: Int
    let slot: ReferenceWritableKeyPath<TaskItem, Double?>

    /// Writes the keys of `slots()` into `slot`.
    func write() {
        for (task, key) in slots() { task[keyPath: slot] = key }
    }

    private var dragged: TaskItem { order[place] }
    private func key(_ index: Int) -> Double? { order.indices.contains(index) ? keys[index] : nil }
    private func isFree(_ index: Int) -> Bool { order.indices.contains(index) && !anchors.contains(order[index].id) }

    func slots() -> [(TaskItem, Double)] {
        guard place > 0 else { return [(dragged, key(1).map { $0 - 1 } ?? -1)] }
        guard let lo = key(place - 1) else { return tail() }
        guard let hi = key(place + 1) else { return [(dragged, lo + 1)] }
        let mean = (lo + hi) / 2
        if lo < mean && mean < hi { return [(dragged, mean)] }
        if isFree(place + 1) { return spread(from: place + 1, key: hi) }
        guard lo == hi else { return [(dragged, lo)] }
        // Two anchors of one minute: no value fits between them, the row stands behind every anchor of it.
        var end = place + 1
        while key(end) == lo, !isFree(end) { end += 1 }
        return key(end) == lo ? spread(from: end, key: lo) : [(dragged, lo)]
    }

    /// A tie below: the dragged row and the free rows of key `k` from `start` on get keys spread evenly between
    /// `k` and the next larger key (none: `k + 1`), in this order.
    private func spread(from start: Int, key k: Double) -> [(TaskItem, Double)] {
        var end = start
        while isFree(end), key(end) == k { end += 1 }
        let upper = key(end) ?? k + 1
        let rows = [dragged] + order[start..<end]
        let step = (upper - k) / Double(rows.count + 1)
        return rows.enumerated().map { ($0.element, k + step * Double($0.offset + 1)) }
    }

    /// Variant (b): the rows without a key above the drop are numbered on from the last key (none: 0), the
    /// dragged row after them; the rows below keep none.
    private func tail() -> [(TaskItem, Double)] {
        let start = (0..<place).first { keys[$0] == nil } ?? place
        let base = start > 0 ? keys[start - 1] ?? 0 : 0
        return (start...place).map { (order[$0], base + Double($0 - start + 1)) }
    }
}
