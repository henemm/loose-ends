import SwiftData
import SwiftUI
#if os(macOS)
import AppKit
#endif

/// What the wide window shows while no view is chosen (#408, draft "Papier und Faden", cut 1): the
/// sentence of the day, a field to say something, and "Now". iPad in a wide window and the Mac;
/// the iPhone opens its start list instead.
struct StartPage: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(CompletionPulse.self) private var completionPulse: CompletionPulse?
    @Environment(PendingCompletions.self) private var pendingCompletions: PendingCompletions?
    @Query(sort: \TaskContext.sortOrder) private var contexts: [TaskContext]
    @Query(sort: \Project.sortOrder) private var projects: [Project]
    @Binding var selection: ViewSelection?
    let tasks: [TaskItem]
    /// ⌘N on the start page: each change puts the cursor in the writing line (#472).
    var focusRequest = 0
    @State private var pendingTaskDelete: TaskItem?
    @State private var confirmingTaskDelete = false
    @State private var datingTask: TaskItem?
    /// "New date" on a row in "Now" whose deadline passed (#637): the date choice "Due" uses.
    @State private var redating: TaskItem?
    /// Complete with open subtasks asks first (#565).
    @State private var askingSubtasks: TaskItem?
    /// A second Knäuel asks first (#643).
    @State private var askingKnaeuel: TaskItem?
    /// "The Knäuel" and "Counts" stand in the menu only while on (#538).
    @Environment(FieldSettingsStore.self) private var fieldSettings: FieldSettingsStore?
    /// "Analyze again" in the long-press menu (#667); nil in previews, then it is not offered.
    @Environment(\.enrichment) private var enrichment: EnrichmentCoordinator?
    #if os(macOS)
    /// "N more" unfolded; here, so the Mac's keys choose among the rows "Now" shows (#480).
    @State private var nowExpanded = false
    /// Never set on appear (#480): the writing line and ⌘N (#472) come first on the start page.
    @FocusState private var listFocused: Bool
    /// The writing line holds the focus: the row keys stay in the field.
    @State private var writingFocused = false

    /// The chosen "Now" row (#480); in `ChosenRows`, since the page is built anew on the way back from a task.
    private var selectedID: UUID? {
        get { ChosenRows.shared.start }
        nonmutating set { ChosenRows.shared.start = newValue }
    }
    #endif

    var body: some View {
        // The right column needs room: from about 900 pt of width it stands next to the list (#473).
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                listColumn
                SideColumnView(tasks: tasks, selection: $selection)
            }
            .frame(minWidth: 900)
            listColumn
        }
        .accessibilityIdentifier("startPage")
        .taskInteractionDialogs(actions)
        .sheet(item: $redating) { task in
            NewDateSheet(task: task) { redating = nil }
        }
    }

    private var listColumn: some View {
        let metrics = StartMetrics(typeSize)
        return keyed(List {
            StartHeaderRows(tasks: tasks, openDone: { selection = .system(.done) })
            // "New" with the writing line under it (#601): Return makes a task, the button opens
            // into a drawer that shows it, leaving the line folds it.
            InboxDrawerView(tasks: tasks, open: { selection = $0 }, selection: selection, focusRequest: focusRequest,
                            onWritingFocus: writingFocusChanged)
                .listRowSeparator(.hidden)
                .startRow(metrics)
                .paperRow()
            let stringLength = fieldSettings?.stringLength ?? ViewRules.stringLength
            let string = ViewRules.currentString(in: tasks, length: stringLength, since: fieldSettings?.stringSince)
            // Nothing under "Now" but the list's end: its last row keeps a line, as the list drew it (#1045).
            NowBlock(tasks: tasks, expanded: nowExpandedBinding, onReorder: { actions.save("reorder") },
                     lineUnderLast: !WeekStringRows.inUse(string, reward: fieldSettings?.reward ?? "")) {
                nowRow($0, metrics)
            } knaeuelRow: { task, head in
                knaeuelRow(task, head, metrics)
            }
            WeekStringRows(string: string, all: tasks, length: stringLength)
        })
        .listStyle(.plain)
        .paperGround()
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity)
        // The paper runs edge to edge: outside the 720 pt column the window showed white bars (build 71).
        .background(Paper.ground.ignoresSafeArea())
    }

    /// The "Now" rows act as on the iPhone (#472): Done with the Undo window, swipes, the menu on
    /// right click. One set of actions, the one "Next up" uses (#303).
    private var actions: TaskInteractions {
        TaskInteractions(
            kind: .next, tasks: tasks, contexts: contexts, projects: projects, modelContext: modelContext,
            pendingCompletions: pendingCompletions, completionPulse: completionPulse,
            pendingDelete: $pendingTaskDelete, confirmingDelete: $confirmingTaskDelete, datingTask: $datingTask,
            askingSubtasks: $askingSubtasks, askingKnaeuel: $askingKnaeuel,
            didDelete: { id in if selection == .task(id) { selection = nil } },
            fields: fieldSettings?.settings ?? .standard,
            analyze: TaskInteractions.listAnalysis(enrichment)
        )
    }

    /// The Knäuel's row, first under "Now" (#643, #644, #703): a tap opens the task, swipe right
    /// completes it, the Mac's menu holds the rest (no menu on iPhone and iPad, #1045); no Mac keys (they
    /// stay with the other rows).
    @ViewBuilder
    private func knaeuelRow(_ task: TaskItem, _ head: KnaeuelHead, _ metrics: StartMetrics) -> some View {
        let actions = self.actions
        if actions.isPending(task) {
            actions.pendingRow(task, head, inNow: true)
                .listRowSeparator(.hidden)
                .startRow(metrics)
        } else {
            Button { selection = .task(task.id) } label: {
                head.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .listRowSeparator(.hidden)
            .startRow(metrics)
            .swipeActions(edge: .leading, allowsFullSwipe: true) { actions.leadingActions(task) }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) { actions.trailingActions(task) }
            .nowRowMenu { actions.menu(task) }
            .paperRow()
        }
    }

    /// The fold state of "Now": the page's on the Mac (#480), `NowBlock`'s own elsewhere, as before.
    private var nowExpandedBinding: Binding<Bool>? {
        #if os(macOS)
        $nowExpanded
        #else
        nil
        #endif
    }

    @ViewBuilder
    private func nowRow(_ task: TaskItem, _ metrics: StartMetrics) -> some View {
        #if os(macOS)
        macNowRow(task)
        #else
        let actions = self.actions
        let row = TaskRow(task: task, identifierPrefix: "startNowRow_", onNewDate: { redating = task })
        if actions.isPending(task) {
            actions.pendingRow(task, row, inNow: true).nowStruckRow()
        } else {
            Button { selection = .task(task.id) } label: {
                row
                    .padding(.vertical, 11)
                    .environment(\.startMetrics, metrics)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .startRow(metrics)
            .swipeActions(edge: .leading, allowsFullSwipe: true) { actions.leadingActions(task) }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) { actions.trailingActions(task) }
            // No menu: the long press drags the row (#1045).
            .paperRow()
        }
        #endif
    }

    #if os(macOS)
    /// The Mac's "Now" row (#480): the chosen row is tinted and carries the selected trait.
    @ViewBuilder
    private func macNowRow(_ task: TaskItem) -> some View {
        let actions = self.actions
        let row = TaskRow(task: task, identifierPrefix: "startNowRow_", onNewDate: { redating = task })
        if actions.isPending(task) {
            actions.pendingRow(task, row).wideListRow(selected: isChosen(task))
        } else {
            // No `Button`: on the Mac it keeps the list's `onMove` from dragging the row (#1047). VoiceOver still
            // hears a button and opens the task with the default action.
            row
                .contentShape(Rectangle())
                .accessibilityAddTraits(isChosen(task) ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { open(task) }
                .swipeActions(edge: .leading, allowsFullSwipe: true) { actions.leadingActions(task) }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) { actions.trailingActions(task) }
                .contextMenu { actions.menu(task) }
                .paperRow()
                .wideListRow(selected: isChosen(task))
                // The whole row, the 11 pt above and below too, opens the task.
                .contentShape(Rectangle())
                .onTapGesture { open(task) }
        }
    }

    private func open(_ task: TaskItem) {
        // A click marks the row too (#480), so the arrows go on from there after the task.
        selectedID = task.id
        selection = .task(task.id)
    }

    /// Whether the row is the one chosen on the Mac (#480).
    private func isChosen(_ task: TaskItem) -> Bool {
        selectedID == task.id
    }
    #endif

    private func writingFocusChanged(_ focused: Bool) {
        #if os(macOS)
        writingFocused = focused
        #endif
    }

    /// The Mac's keys on the "Now" rows (#480), as in `TaskListView`: arrows choose, Space finishes,
    /// Delete asks first. The list only gets the focus from a click, never on appear.
    @ViewBuilder
    private func keyed(_ list: some View) -> some View {
        #if os(macOS)
        ScrollViewReader { proxy in
            list
                .focused($listFocused)
                // Only the bare keys: ⌘⌫, ⇧Space or ⌥↓ mean something else.
                .onKeyPress(keys: [.upArrow, .downArrow, .space, .delete]) { press in
                    // ⌥↑/⌥↓ with the Option key alone move the chosen row (#1047). Arrows may carry numericPad.
                    if press.modifiers.intersection([.command, .shift, .option, .control]) == .option,
                       press.key == .upArrow || press.key == .downArrow {
                        return moveChosen(press.key == .upArrow ? .up : .down)
                    }
                    guard press.modifiers.isDisjoint(with: [.command, .shift, .option, .control]) else { return .ignored }
                    switch press.key {
                    case .upArrow: return handle(.up)
                    case .downArrow: return handle(.down)
                    case .space: return handle(.space)
                    default: return handle(.delete)
                    }
                }
                // Fallbacks should the list take the keys before `onKeyPress` (Apple forums 667366, 772806).
                .onMoveCommand { direction in
                    if Self.optionOnly {
                        switch direction {
                        case .up: _ = moveChosen(.up)
                        case .down: _ = moveChosen(.down)
                        default: break
                        }
                        return
                    }
                    guard Self.bareKey else { return }
                    switch direction {
                    case .up: _ = handle(.up)
                    case .down: _ = handle(.down)
                    default: break
                    }
                }
                .onDeleteCommand { if Self.bareKey { _ = handle(.delete) } }
                .onChange(of: selectedID) { _, id in
                    if let id { proxy.scrollTo(id) }
                }
                // A row that left "Now" (done, moved, deleted) takes the choice with it; nothing jumps on.
                .onChange(of: rowIDs) { _, ids in
                    if let chosen = selectedID, !ids.contains(chosen) { selectedID = nil }
                }
        }
        #else
        list
        #endif
    }

    #if os(macOS)
    /// Carries out what `RowKeyAction` decided, with the "Now" rows' existing actions only.
    private func handle(_ key: RowKey) -> KeyPress.Result {
        // The writing line sits in the same list: while it holds the focus, its keys stay in the field.
        let action = RowKeyAction.resolve(key, textFocused: writingFocused, selection: selectedID, ids: rowIDs) { id in
            tasks.first { $0.id == id }.map { RowKeyAction.spaceCompletes(in: .next, status: $0.status) } ?? false
        }
        let actions = self.actions
        switch action {
        case .select(let id):
            selectedID = id
        case .complete(let id):
            // A row in its Done window (#32) is not scheduled twice.
            if let task = tasks.first(where: { $0.id == id }), !actions.isPending(task) {
                actions.complete(task)
            }
        case .delete(let id):
            guard let task = tasks.first(where: { $0.id == id }) else { return .ignored }
            pendingTaskDelete = task
            confirmingTaskDelete = true
        case .ignore:
            return .ignored
        }
        return .handled
    }

    /// Moves the chosen free row one place in "Now" (#1047), as the drag does: `moveNow`, saved without a revision.
    /// The choice stays on the moved row.
    private func moveChosen(_ direction: NowKeyMove.Direction) -> KeyPress.Result {
        let now = ViewRules.now(in: tasks)
        guard let move = NowKeyMove.resolve(direction, selection: selectedID, shown: rowIDs, anchors: now.anchorIDs,
                                            textFocused: writingFocused),
              TaskActions.moveNow(now.all, anchors: now.anchorIDs, from: IndexSet(integer: move.from), to: move.to)
        else { return .ignored }
        actions.save("reorder")
        return .handled
    }

    /// The move and delete commands carry no key press; the modifiers come from the current event.
    private static var bareKey: Bool {
        NSEvent.modifierFlags.isDisjoint(with: [.command, .shift, .option, .control])
    }

    /// The Option key alone, for ⌥↑/⌥↓ should the list take them before `onKeyPress`. Arrow keys carry
    /// `.function` and `.numericPad` in the device-independent flags, so only the four modifier keys count.
    private static var optionOnly: Bool {
        NSEvent.modifierFlags.intersection(.deviceIndependentFlagsMask)
            .intersection([.command, .shift, .option, .control]) == .option
    }

    /// The "Now" rows as shown, top to bottom: the first five while folded. Not "New" nor the right column.
    private var rowIDs: [UUID] {
        let now = ViewRules.now(in: tasks).all
        return (nowExpanded ? now : Array(now.prefix(NowBlock<EmptyView, EmptyView>.limit))).map(\.id)
    }
    #endif
}
