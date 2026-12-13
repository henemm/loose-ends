#if os(iOS)
import XCTest

/// The one drag helper of the list tests (#1050, moved out of `StartNumberTests` for #1066): hold a row, drag it onto
/// another row and drop it there (`onMove`, no edit mode). `rows` gives the rows of the list in question top to bottom
/// (by place on the screen); "the order" is their labels.
///
/// #1050: in CI a drag sometimes lifts the row and reaches the target, but the list makes no room and the row flies
/// back. Only then, when the order is exactly the one before the drag, the drag is repeated with a slower move, at most
/// twice (`velocities`). Any changed order ends it at once: a wrong drop is never repeated, the test's own order check
/// names it. Each extra attempt is the activity `LE_DRAG_EXTRA_ATTEMPT <n>`, one line in xcodebuild's log, which
/// `scripts/now_drag_repeat_summary.py` counts.
@MainActor
struct ListDrag {
    let app: XCUIApplication
    let rows: () -> [XCUIElement]

    /// How long a drag holds the row before it moves. Measured in #1050 with `now-drag-repeat.yml` on the CI runner
    /// (iPhone 17, iOS 27.0, de). 1.5 s is the value against the first failure, "the row does not lift", under CPU
    /// load (`last=true`): 0.5 s 62 of 84 (run 47684687229), 1.5 s 0 of 55 (run 47684701199). It does not cure the
    /// second failure (the row lifts and reaches the target, the list makes no room, the row flies back): without
    /// load 3 of 230 at 1.5 s, and the first iteration of the first arm failed in 7 of 10 runs. The extra attempts
    /// of `drag` are there for that one.
    static let defaultDragHold: TimeInterval = 1.5

    /// The hold of every drag: `LE_DRAG_HOLD` (seconds, set by the repeat workflow as `TEST_RUNNER_LE_DRAG_HOLD`),
    /// else `defaultDragHold`; a value that is not finite or not above 0 is ignored.
    static var dragHold: TimeInterval {
        guard let hold = ProcessInfo.processInfo.environment["LE_DRAG_HOLD"].flatMap(TimeInterval.init),
              hold.isFinite, hold > 0 else { return defaultDragHold }
        return hold
    }

    /// How fast the finger moves, in points per second: the first attempt (`.slow` = 250), then the two extra
    /// attempts of `drag`.
    static let dragVelocities: [CGFloat] = [250, 100, 50]

    /// The labels of the rows top to bottom.
    func order() -> [String] { rows().map(\.label) }

    /// The row whose label contains `title`; a missing row fails the test and stands in as the app.
    func row(_ title: String) -> XCUIElement {
        let row = rows().first { $0.label.contains(title) }
        XCTAssertNotNil(row, "\(title) does not stand in the list")
        return row ?? app
    }

    /// Whether the drop changed the order. A drop that worked shows at once or within the animation, so this reads
    /// for up to 1 s: changed counts once two reads in a row agree, unchanged only after the whole second.
    func orderChanged(from before: [String]) -> Bool {
        let deadline = Date().addingTimeInterval(1)
        var last = order()
        repeat {
            Thread.sleep(forTimeInterval: 0.1)
            let next = order()
            if next == last, next != before { return true }
            last = next
        } while Date() < deadline
        return last != before
    }

    /// Waits until the rows lie again after a drop that did not take: all `count` rows there and two reads in a
    /// row at the same places, for at most 3 s.
    func awaitRowsAtRest(count: Int) {
        let deadline = Date().addingTimeInterval(3)
        var last: [CGRect] = []
        while Date() < deadline {
            let frames = rows().map(\.frame)
            if frames.count == count, frames == last { return }
            last = frames
            Thread.sleep(forTimeInterval: 0.2)
        }
    }

    /// Drag `title` onto the row `target` of the same list, looked up afresh on every attempt. `targetOffsetY` is
    /// where on the target row the drop lands (0.2 = its top, 0.9 = its bottom). `extraAttempts: false` is for a drag
    /// that must leave the order as it was.
    func drag(_ title: String, ontoRow target: String, targetOffsetY: CGFloat = 0.2, extraAttempts: Bool = true) {
        drag(title, onto: { row(target) }, targetOffsetY: targetOffsetY, extraAttempts: extraAttempts)
    }

    /// Drag `title` onto whatever `target` finds on each attempt, a row or any element outside the list (a block
    /// boundary).
    func drag(_ title: String, onto target: @escaping () -> XCUIElement, targetOffsetY: CGFloat = 0.2,
              extraAttempts: Bool = true) {
        let dragOnce = { (velocity: CGFloat) in
            row(title).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: Self.dragHold,
                       thenDragTo: target().coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: targetOffsetY)),
                       withVelocity: XCUIGestureVelocity(rawValue: velocity), thenHoldForDuration: 0.5)
        }
        let before = order()
        dragOnce(Self.dragVelocities[0])
        guard extraAttempts else { return }
        for (attempt, velocity) in Self.dragVelocities.enumerated().dropFirst() {
            if orderChanged(from: before) { return }
            awaitRowsAtRest(count: before.count)
            XCTContext.runActivity(named: "LE_DRAG_EXTRA_ATTEMPT \(attempt)") { _ in dragOnce(velocity) }
        }
    }
}
#endif
