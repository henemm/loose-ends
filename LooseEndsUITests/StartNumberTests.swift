#if os(iOS)
import XCTest

/// One number everywhere (#637): the number on the app icon stands over "Now" on the start screen, and every
/// task it counts stands there. `--ui-testing-leftovers` puts Henning's case into the in-memory store: four
/// deadlines passed (one of them lined up) and one more task lined up, so the icon says 5.
final class StartNumberTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-leftovers"] + LaunchLanguage.arguments
        app.launch()
        return app
    }

    @MainActor
    private func elements(prefix: String, in app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
    }

    @MainActor
    private func attachScreenshot(of app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// #1044 S1: the default order of "Now". `--ui-testing-now-order` seeds five tasks and fixes the clock of
    /// "Now" at 08:00 today, so the two appointments (09:30, 14:00) are anchors at any hour the test runs:
    /// the appointments in time order, "Anna anrufen" (slot 10:00) between them, then today without a time,
    /// then the lined-up one.
    @MainActor
    func testDefaultOrderPutsTimedAppointmentsFirst() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-now-order"] + LaunchLanguage.arguments
        app.launch()

        let number = app.descendants(matching: .any).matching(identifier: "nowCount").firstMatch
        XCTAssertTrue(number.waitForExistence(timeout: 10), "Now shows no number")
        XCTAssertEqual(number.label, "5", "The number over Now changed with the order")
        let rows = elements(prefix: "nowRow_", in: app).allElementsBoundByIndex
            .filter { $0.exists }
            .sorted { $0.frame.minY < $1.frame.minY }
        XCTAssertEqual(rows.count, 5, "Not every counted task stands in Now")
        let expected = ["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"]
        for (row, title) in zip(rows, expected) {
            XCTAssertTrue(row.label.contains(title), "Expected \(title) at this place in Now, found: \(row.label)")
        }
        attachScreenshot(of: app, named: "now-default-order")
    }

    @MainActor
    func testNumberOverNowIsTheNumberOfRows() throws {
        let app = launch()

        let number = app.descendants(matching: .any).matching(identifier: "nowCount").firstMatch
        XCTAssertTrue(number.waitForExistence(timeout: 10), "Now shows no number")
        XCTAssertEqual(number.label, "5", "The number over Now is not the icon's number")
        XCTAssertEqual(elements(prefix: "nowRow_", in: app).count, 5, "Not every counted task stands in Now")
        XCTAssertEqual(elements(prefix: "newDate_", in: app).count, 4, "The four left tasks do not offer a new date")
        attachScreenshot(of: app, named: "start-number-5")
    }

    @MainActor
    func testNewDateFromNowLowersTheNumber() throws {
        let app = launch()

        let number = app.descendants(matching: .any).matching(identifier: "nowCount").firstMatch
        XCTAssertTrue(number.waitForExistence(timeout: 10), "Now shows no number")
        // The one that is not lined up: its new date moves it out of Now.
        let button = elements(prefix: "newDate_", in: app).element(boundBy: 3)
        XCTAssertTrue(button.waitForExistence(timeout: 5), "No new-date button in Now")
        button.tap()
        let tomorrow = app.buttons["newDateTomorrow"]
        XCTAssertTrue(tomorrow.waitForExistence(timeout: 5), "The new-date sheet did not open")
        tomorrow.tap()

        XCTAssertTrue(tomorrow.waitForNonExistence(timeout: 5), "The new-date sheet did not close")
        XCTAssertEqual(number.label, "4", "The number did not follow the new date")
        XCTAssertEqual(elements(prefix: "nowRow_", in: app).count, 4)
        attachScreenshot(of: app, named: "start-number-4")
    }

    // MARK: Dragging in "Now" (#1045 S2)

    @MainActor
    private func launchNowOrder() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-now-order"] + LaunchLanguage.arguments
        app.launch()
        let number = app.descendants(matching: .any).matching(identifier: "nowCount").firstMatch
        XCTAssertTrue(number.waitForExistence(timeout: 10), "Now shows no number")
        return app
    }

    /// The rows of "Now" top to bottom, read by place on the screen, not by the order of the query.
    @MainActor
    private func nowRows(in app: XCUIApplication) -> [XCUIElement] {
        elements(prefix: "nowRow_", in: app).allElementsBoundByIndex
            .filter { $0.exists }
            .sorted { $0.frame.minY < $1.frame.minY }
    }

    @MainActor
    private func row(_ title: String, in app: XCUIApplication) -> XCUIElement {
        let row = nowRows(in: app).first { $0.label.contains(title) }
        XCTAssertNotNil(row, "\(title) does not stand in Now")
        return row ?? app
    }

    @MainActor
    private func assertOrder(_ expected: [String], in app: XCUIApplication, _ message: String) {
        let rows = nowRows(in: app)
        XCTAssertEqual(rows.count, expected.count, "Not every counted task stands in Now")
        for (row, title) in zip(rows, expected) {
            XCTAssertTrue(row.label.contains(title), "\(message): expected \(title) here, found \(row.label)")
        }
    }

    /// How long a drag holds the row before it moves. Measured in #1050 with `now-drag-repeat.yml` on the CI runner
    /// (iPhone 17, iOS 27.0, de). 1.5 s is the value against the first failure, "the row does not lift", under CPU
    /// load (`last=true`): 0.5 s 62 of 84 (run 47684687229), 1.5 s 0 of 55 (run 47684701199). It does not cure the
    /// second failure (the row lifts and reaches the target, the list makes no room, the row flies back): without
    /// load 3 of 230 at 1.5 s, and the first iteration of the first arm failed in 7 of 10 runs. The extra attempts
    /// of `drag` are there for that one.
    private static let defaultDragHold: TimeInterval = 1.5

    /// The hold of every drag: `LE_DRAG_HOLD` (seconds, set by the repeat workflow as `TEST_RUNNER_LE_DRAG_HOLD`),
    /// else `defaultDragHold`; a value that is not finite or not above 0 is ignored.
    private var dragHold: TimeInterval {
        guard let hold = ProcessInfo.processInfo.environment["LE_DRAG_HOLD"].flatMap(TimeInterval.init),
              hold.isFinite, hold > 0 else { return Self.defaultDragHold }
        return hold
    }

    /// How fast the finger moves, in points per second: the first attempt as before (`.slow` = 250), then the two
    /// extra attempts of `drag`.
    private static let dragVelocities: [CGFloat] = [250, 100, 50]

    /// The labels of the rows of "Now" top to bottom: what "the order" means to `drag`.
    @MainActor
    private func nowOrder(in app: XCUIApplication) -> [String] {
        nowRows(in: app).map(\.label)
    }

    /// Whether the drop changed the order. A drop that worked shows at once or within the animation, so this reads
    /// for up to 1 s: changed counts once two reads in a row agree, unchanged only after the whole second.
    @MainActor
    private func orderChanged(from before: [String], in app: XCUIApplication) -> Bool {
        let deadline = Date().addingTimeInterval(1)
        var last = nowOrder(in: app)
        repeat {
            Thread.sleep(forTimeInterval: 0.1)
            let next = nowOrder(in: app)
            if next == last, next != before { return true }
            last = next
        } while Date() < deadline
        return last != before
    }

    /// Waits until the rows lie again after a drop that did not take: all `count` rows there and two reads in a
    /// row at the same places, for at most 3 s.
    @MainActor
    private func awaitRowsAtRest(count: Int, in app: XCUIApplication) {
        let deadline = Date().addingTimeInterval(3)
        var last: [CGRect] = []
        while Date() < deadline {
            let frames = nowRows(in: app).map(\.frame)
            if frames.count == count, frames == last { return }
            last = frames
            Thread.sleep(forTimeInterval: 0.2)
        }
    }

    /// Hold a row, then drag it onto another row and drop it there (`onMove`, no edit mode). The rows of "Now"
    /// carry no menu on iPhone and iPad (#1045), so the hold only lifts the row. `targetOffsetY` is where on the
    /// target row the drop lands (0.2 = its top, 0.9 = its bottom).
    ///
    /// #1050: in CI a drag sometimes lifts the row and reaches the target, but the list makes no room and the row
    /// flies back. Only then, when the order is exactly the one before the drag, the drag is repeated with a slower
    /// move, at most twice (`dragVelocities`). Any changed order ends it at once: a wrong drop is never repeated,
    /// the test's `assertOrder` names it. Each extra attempt is the activity `LE_DRAG_EXTRA_ATTEMPT <n>`, one line
    /// in xcodebuild's log, which `scripts/now_drag_repeat_summary.py` counts. `extraAttempts: false` is for a drag
    /// that must leave the order as it was.
    @MainActor
    private func drag(_ title: String, onto target: String, in app: XCUIApplication, targetOffsetY: CGFloat = 0.2,
                      extraAttempts: Bool = true) {
        // One press, drag and drop; source and target are looked up afresh on every attempt.
        let dragOnce = { (velocity: CGFloat) in
            let source = self.row(title, in: app)
            let destination = self.row(target, in: app)
            source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: self.dragHold,
                       thenDragTo: destination.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: targetOffsetY)),
                       withVelocity: XCUIGestureVelocity(rawValue: velocity), thenHoldForDuration: 0.5)
        }
        let before = nowOrder(in: app)
        dragOnce(Self.dragVelocities[0])
        guard extraAttempts else { return }
        for (attempt, velocity) in Self.dragVelocities.enumerated().dropFirst() {
            if orderChanged(from: before, in: app) { return }
            awaitRowsAtRest(count: before.count, in: app)
            XCTContext.runActivity(named: "LE_DRAG_EXTRA_ATTEMPT \(attempt)") { _ in dragOnce(velocity) }
        }
    }

    /// AC-1, AC-9: "Wäsche" (lined up, last) held and dropped on "Anna anrufen" stands there afterwards,
    /// between the dentist (09:30) and Anna; the number over "Now" stays 5. The clock is fixed at 08:00.
    @MainActor
    func testDraggedRowStaysWhereItWasDropped() throws {
        let app = launchNowOrder()
        assertOrder(["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"], in: app, "Before the drag")

        drag("Wäsche", onto: "Anna anrufen", in: app)

        assertOrder(["Zahnarzt", "Wäsche", "Anna anrufen", "Telefonat", "Steuerbescheid"], in: app, "After the drag")
        let number = app.descendants(matching: .any).matching(identifier: "nowCount").firstMatch
        XCTAssertEqual(number.label, "5", "The number over Now changed with the drag")
        attachScreenshot(of: app, named: "now-dragged")
        // A second picture once the list has settled: the lines between the rows are back after the drop.
        _ = app.wait(for: .notRunning, timeout: 2)
        attachScreenshot(of: app, named: "now-dragged-settled")
    }

    /// The other direction: "Anna anrufen" (free, in the middle) dropped under "Wäsche" stands last. The
    /// picture shows the lines between the rows as a list built fresh in that order would.
    @MainActor
    func testMiddleRowDraggedToTheEnd() throws {
        let app = launchNowOrder()
        assertOrder(["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"], in: app, "Before the drag")

        drag("Anna anrufen", onto: "Wäsche", in: app, targetOffsetY: 0.9)

        assertOrder(["Zahnarzt", "Telefonat", "Steuerbescheid", "Wäsche", "Anna anrufen"], in: app, "After the drag")
        _ = app.wait(for: .notRunning, timeout: 2)
        attachScreenshot(of: app, named: "now-dragged-to-end")
    }

    /// Middle onto middle: "Steuerbescheid" dropped on "Anna anrufen" stands second. The picture after 2 s of
    /// rest shows a line under every row but the last, as a list built fresh in that order would (#1045).
    @MainActor
    func testMiddleRowDraggedToTheMiddle() throws {
        let app = launchNowOrder()
        drag("Steuerbescheid", onto: "Anna anrufen", in: app)

        assertOrder(["Zahnarzt", "Steuerbescheid", "Anna anrufen", "Telefonat", "Wäsche"], in: app, "After the drag")
        _ = app.wait(for: .notRunning, timeout: 2)
        attachScreenshot(of: app, named: "now-dragged-middle")
    }

    /// More than five rows: two more tasks due today make seven, "Now" shows five and "2 more". The picture
    /// shows the lines of the folded list (#1045: every row but the last draws its own).
    @MainActor
    func testMoreThanFiveRowsFolded() throws {
        let app = launchNowOrder()
        for number in 1...2 {
            let captureButton = app.buttons["captureButton"]
            XCTAssertTrue(captureButton.waitForExistence(timeout: 10), "No capture button")
            captureButton.tap()
            let field = app.descendants(matching: .any).matching(identifier: "captureTextField").firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 5), "Capture sheet did not open")
            field.tap()
            field.typeText("Heute Aufgabe \(number)")
            app.buttons["captureDoneButton"].tap()
            XCTAssertTrue(field.waitForNonExistence(timeout: 5), "Capture sheet did not close")
        }
        let more = app.descendants(matching: .any).matching(identifier: "nowMore").firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 15), "Seven tasks should leave a \"more\" row")
        XCTAssertEqual(nowRows(in: app).count, 5, "Five rows while folded")
        _ = app.wait(for: .notRunning, timeout: 2)
        attachScreenshot(of: app, named: "now-folded")
    }

    /// AC-3: a row with a time (anchor) does not move when dragged.
    @MainActor
    func testAnchorDoesNotMove() throws {
        let app = launchNowOrder()

        drag("Zahnarzt", onto: "Steuerbescheid", in: app, extraAttempts: false)

        assertOrder(["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"], in: app, "Anchor dragged")
        attachScreenshot(of: app, named: "now-anchor-stays")
    }

    /// #1060: a time that passed keeps its place. `--ui-testing-now-passed` adds "Bäcker" (00:01 today, behind both
    /// the fixed 08:00 and the real clock the margin reads) and "Blumen gießen" at the very top (slot 0): the passed
    /// row stands second, not first and not behind "2 more", offers a new date, and stays where it is dropped.
    @MainActor
    func testPassedTimeKeepsItsPlaceAndCanBeDragged() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-now-order", "--ui-testing-now-passed"] + LaunchLanguage.arguments
        app.launch()
        let number = app.descendants(matching: .any).matching(identifier: "nowCount").firstMatch
        XCTAssertTrue(number.waitForExistence(timeout: 10), "Now shows no number")
        XCTAssertEqual(number.label, "7", "The passed task does not count")
        assertOrder(["Blumen gießen", "Bäcker", "Zahnarzt", "Anna anrufen", "Telefonat"], in: app, "Before the drag")
        // Asked row by row, not as one number: the margin reads `Date()`, so the seeded appointments (09:30, 14:00)
        // pass during the day and offer a new date as well.
        XCTAssertEqual(newDateCount(at: "Bäcker", in: app), 1, "The passed task does not offer a new date")
        for title in ["Blumen gießen", "Anna anrufen"] {
            XCTAssertEqual(newDateCount(at: title, in: app), 0, "\(title) has no time but offers a new date")
        }
        attachScreenshot(of: app, named: "now-passed-keeps-place")

        drag("Bäcker", onto: "Anna anrufen", in: app, targetOffsetY: 0.9)

        assertOrder(["Blumen gießen", "Zahnarzt", "Anna anrufen", "Bäcker", "Telefonat"], in: app, "After the drag")
        XCTAssertEqual(newDateCount(at: "Bäcker", in: app), 1, "The dragged task does not offer a new date")
        XCTAssertEqual(number.label, "7", "The number over Now changed with the drag")
        _ = app.wait(for: .notRunning, timeout: 2)
        attachScreenshot(of: app, named: "now-passed-dragged")
    }

    /// How many new-date buttons stand at the row: their middle lies within its height.
    @MainActor
    private func newDateCount(at title: String, in app: XCUIApplication) -> Int {
        let frame = row(title, in: app).frame
        return elements(prefix: "newDate_", in: app).allElementsBoundByIndex
            .filter { (frame.minY...frame.maxY).contains($0.frame.midY) }.count
    }

    // MARK: No menu in "Now" (#1045, AC-10 as changed 2026-12-05)

    /// The holds of AC-10: below, at and beyond the point where the system used to open the menu.
    private static let holds: [TimeInterval] = [0.5, 1.0, 1.5]

    /// Any entry of the menu (`TaskInteractions.menu`) appearing within 1.5 s fails, so a menu that opens
    /// late is caught too (#1045).
    @MainActor
    private func assertNoMenuAppears(in app: XCUIApplication, _ message: String) {
        let ids = ["menuDone", "menuDelete", "menuKnaeuel", "menuKnaeuelRelease", "menuMoveDate"]
        let entry = app.descendants(matching: .any).matching(NSPredicate(format: "identifier IN %@", ids)).firstMatch
        XCTAssertFalse(entry.waitForExistence(timeout: 1.5), "\(message): the menu opened (\(entry.identifier))")
    }

    /// After a press: no menu entry appears within 1.5 s and the number over "Now" is still 5 (the old
    /// failure picked "Park" on release and the number fell to 4). A row that cannot be lifted (anchor,
    /// Knäuel) takes the release as a tap and opens its task, as any tap does: then the detail is
    /// photographed and left, and the number is read on the start page again.
    @MainActor
    private func assertNoMenuNoMisstep(in app: XCUIApplication, _ message: String, shot: String? = nil) {
        assertNoMenuAppears(in: app, message)
        let number = app.descendants(matching: .any).matching(identifier: "nowCount").firstMatch
        if !number.exists {
            if let shot { attachScreenshot(of: app, named: shot) }
            let back = app.navigationBars.buttons.firstMatch
            XCTAssertTrue(back.waitForExistence(timeout: 5), "\(message): neither the start page nor a detail stands")
            back.tap()
            XCTAssertTrue(number.waitForExistence(timeout: 5), "\(message): no way back to the start page")
        }
        XCTAssertEqual(number.label, "5", "\(message): the number over Now changed, a task was parked or moved")
    }

    /// Opens "Loose ends" and makes "Steuerbescheid" the Knäuel through that list's menu (it keeps its
    /// menu), then goes back: the Knäuel's row stands first under "Now", the number stays 5.
    @MainActor
    private func makeKnaeuel(in app: XCUIApplication) -> XCUIElement {
        let looseEnds = app.descendants(matching: .any).matching(identifier: "viewRow_open").firstMatch
        for _ in 0..<3 where !looseEnds.waitForExistence(timeout: 2) { app.swipeUp() }
        XCTAssertTrue(looseEnds.waitForExistence(timeout: 5), "Start screen shows no Loose ends")
        looseEnds.tap()
        let listRow = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "taskRow_", "Steuerbescheid"))
            .firstMatch
        XCTAssertTrue(listRow.waitForExistence(timeout: 10), "Loose ends shows no Steuerbescheid")
        let entry = app.descendants(matching: .any).matching(identifier: "menuKnaeuel").firstMatch
        for duration in [1.2, 2.0, 3.0] where !entry.exists {
            listRow.press(forDuration: duration)
            _ = entry.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(entry.exists, "The menu of Loose ends shows no Knäuel entry")
        entry.tap()
        let back = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5), "No back button")
        back.tap()
        let knaeuel = elements(prefix: "knaeuelRow_", in: app).firstMatch
        XCTAssertTrue(knaeuel.waitForExistence(timeout: 5), "The Knäuel does not stand under Now")
        for _ in 0..<3 where !knaeuel.isHittable { app.swipeDown() }
        let number = app.descendants(matching: .any).matching(identifier: "nowCount").firstMatch
        XCTAssertEqual(number.label, "5", "The Knäuel should count in Now")
        return knaeuel
    }

    /// AC-10: holding a free row, an anchor or the Knäuel without moving, 0.5, 1.0 or 1.5 s, opens no menu,
    /// picks nothing and leaves the order as it was.
    @MainActor
    func testLongPressWithoutMovingOpensNoMenu() throws {
        let app = launchNowOrder()
        let order = ["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"]
        for title in ["Anna anrufen", "Zahnarzt"] {
            for hold in Self.holds {
                row(title, in: app).press(forDuration: hold)
                assertNoMenuNoMisstep(in: app, "\(title) held \(hold) s", shot: "now-hold-opened-\(title)-\(hold)")
                assertOrder(order, in: app, "\(title) held \(hold) s")
            }
        }
        attachScreenshot(of: app, named: "now-hold-no-menu")

        let knaeuel = makeKnaeuel(in: app)
        for hold in Self.holds {
            knaeuel.press(forDuration: hold)
            assertNoMenuNoMisstep(in: app, "Knäuel held \(hold) s", shot: "now-hold-opened-knaeuel-\(hold)")
            XCTAssertTrue(knaeuel.waitForExistence(timeout: 2), "Knäuel held \(hold) s: its row is gone")
        }
        attachScreenshot(of: app, named: "now-hold-knaeuel-no-menu")
    }

    /// AC-10: pressing and dragging, 0.5, 1.0 or 1.5 s held, never opens a menu and never picks an entry;
    /// a free row may move (the system's limit for 0.5 s varies, so its place is not asserted), an anchor stays.
    @MainActor
    func testPressAndDragOpensNoMenu() throws {
        let app = launchNowOrder()
        for hold in Self.holds {
            let source = row("Wäsche", in: app)
            let target = row("Anna anrufen", in: app)
            source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: hold, thenDragTo: target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)),
                       withVelocity: .slow, thenHoldForDuration: 0.5)
            assertNoMenuNoMisstep(in: app, "Wäsche dragged after \(hold) s", shot: "now-drag-opened-waesche-\(hold)")
            XCTAssertEqual(nowRows(in: app).first?.label.contains("Zahnarzt"), true, "Wäsche dragged after \(hold) s: the anchor moved")
        }
        for hold in Self.holds {
            let source = row("Zahnarzt", in: app)
            let target = row("Steuerbescheid", in: app)
            source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: hold, thenDragTo: target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
                       withVelocity: .slow, thenHoldForDuration: 0.5)
            assertNoMenuNoMisstep(in: app, "Zahnarzt dragged after \(hold) s", shot: "now-drag-opened-zahnarzt-\(hold)")
            XCTAssertEqual(nowRows(in: app).first?.label.contains("Zahnarzt"), true, "Zahnarzt dragged after \(hold) s: the anchor moved")
        }
        attachScreenshot(of: app, named: "now-drag-no-menu")
    }

    /// AC-10: the swipes stay. Swipe right on a row in "Now" offers Complete; once its Done window ran
    /// out the task leaves "Now" and the number falls to 4.
    @MainActor
    func testSwipeStillCompletesInNow() throws {
        let app = launchNowOrder()

        row("Steuerbescheid", in: app).swipeRight()
        let complete = elements(prefix: "swipeDone_", in: app).firstMatch
        XCTAssertTrue(complete.waitForExistence(timeout: 5), "Swipe right offers no Complete in Now")
        complete.tap()

        let number = app.descendants(matching: .any).matching(identifier: "nowCount").firstMatch
        let four = NSPredicate(format: "label == %@", "4")
        wait(for: [XCTNSPredicateExpectation(predicate: four, object: number)], timeout: 30)
        assertOrder(["Zahnarzt", "Anna anrufen", "Telefonat", "Wäsche"], in: app, "After the swipe")
        attachScreenshot(of: app, named: "now-swipe-completes")
    }

    /// AC-10 (#1045): the struck-through row of the Done window in "Now" holds no menu either. The window is
    /// 600 s here (`--ui-testing-held-done-window`): with 20 s the lookups alone used up the window on a slow
    /// runner and the row was gone before the check (#1057). Afterwards "Undo" still takes the completion back
    /// and the number is 5 again.
    @MainActor
    func testStruckThroughRowInNowOpensNoMenu() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-now-order", "--ui-testing-held-done-window"]
            + LaunchLanguage.arguments
        app.launch()
        let number = app.descendants(matching: .any).matching(identifier: "nowCount").firstMatch
        XCTAssertTrue(number.waitForExistence(timeout: 10), "Now shows no number")

        // One Done window per hold (CI run of 2026-12-05: with all three holds in one window the row was gone
        // at the end on the runner, in both languages): the message then names the hold that lost the row.
        for hold in [1.0, 1.5, 3.0] {
            row("Steuerbescheid", in: app).swipeRight()
            let complete = elements(prefix: "swipeDone_", in: app).firstMatch
            XCTAssertTrue(complete.waitForExistence(timeout: 5), "Swipe right offers no Complete in Now")
            complete.tap()
            let undo = elements(prefix: "undoComplete_", in: app).firstMatch
            XCTAssertTrue(undo.waitForExistence(timeout: 5), "No struck-through row with Undo in Now")
            let began = Date()

            row("Steuerbescheid", in: app).press(forDuration: hold)
            assertNoMenuAppears(in: app, "Struck-through row held \(hold) s")
            if hold == 3.0 { attachScreenshot(of: app, named: "now-struck-through-no-menu") }
            let took = String(format: "%.1f", Date().timeIntervalSince(began))
            XCTAssertTrue(undo.exists, "Held \(hold) s: the struck-through row is gone \(took) s into its 600 s window")

            undo.tap()
            XCTAssertTrue(undo.waitForNonExistence(timeout: 5), "Undo did not take the completion back")
            XCTAssertEqual(number.label, "5", "After Undo the number over Now is not 5")
        }
        assertOrder(["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"], in: app, "After Undo")
    }
}
#endif
