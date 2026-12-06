import Foundation

/// ⌥↑/⌥↓ on the Mac's "Now" rows (#1047): which place the chosen row moves to, as the indices
/// `TaskActions.moveNow` takes (`onMove` semantics), or `nil` when the key is not taken. Pure, writes nothing.
enum NowKeyMove {
    enum Direction: Sendable { case up, down }

    struct Move: Equatable, Sendable {
        let from: Int
        let to: Int
    }

    /// `shown` are the rows as shown, top to bottom (folded: the first five of `now.all`), so their indices
    /// are those of `now.all`. A row moves exactly one place; over an anchor it lands on the anchor's other side.
    static func resolve(_ direction: Direction, selection: UUID?, shown: [UUID], anchors: Set<UUID>,
                        textFocused: Bool) -> Move? {
        guard !textFocused, let selection, let index = shown.firstIndex(of: selection),
              !anchors.contains(selection) else { return nil }
        switch direction {
        case .up:
            return index > 0 ? Move(from: index, to: index - 1) : nil
        case .down:
            return index < shown.count - 1 ? Move(from: index, to: index + 2) : nil
        }
    }
}
