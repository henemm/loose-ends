#if os(iOS)
import XCTest

/// Dragging in "Loose ends" (#1066, Epic #1064 S2, draft A „Halten und ziehen“): on iPhone and iPad a row of the
/// block "no date" is held and dragged to another place of that block, and stays there; the hold opens no menu there
/// (Henning, 2026-12-12: „Ziehen statt Menü“). Dated rows keep their menu, the blocks keep their bounds.
///
/// `--ui-testing-loose-order` seeds the block "no date" with four tasks, "Fenster putzen" (place 1), "Rad flicken"
/// (place 2), "Keller räumen" (no place, urgent) and "Buch zurückgeben" (no place), in that order, and the task
/// "Steuer abgeben", due in three days (block "later", above "no date").
final class LooseOrderTests: XCTestCase {
    static let undated = ["Fenster putzen", "Rad flicken", "Keller räumen", "Buch zurückgeben"]
    static let dated = "Steuer abgeben"

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launchLooseEnds(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-loose-order"] + extra + LaunchLanguage.arguments
        app.launch()
        openLooseEnds(in: app)
        return app
    }

    @MainActor
    private func openLooseEnds(in app: XCUIApplication) {
        let looseEnds = app.descendants(matching: .any).matching(identifier: "viewRow_open").firstMatch
        for _ in 0..<3 where !looseEnds.waitForExistence(timeout: 2) { app.swipeUp() }
        XCTAssertTrue(looseEnds.waitForExistence(timeout: 5), "Start screen shows no Loose ends")
        looseEnds.tap()
        XCTAssertTrue(taskRow(Self.undated[0], in: app).waitForExistence(timeout: 10),
                      "Loose ends shows no seeded task without a date")
    }

    @MainActor
    private func taskRow(_ title: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "taskRow_", title))
            .firstMatch
    }

    /// The seeded rows of the list (all four undated and the dated one), top to bottom by place on the screen.
    @MainActor
    private func listRows(in app: XCUIApplication) -> [XCUIElement] {
        (Self.undated + [Self.dated]).map { taskRow($0, in: app) }
            .filter { $0.exists }
            .sorted { $0.frame.minY < $1.frame.minY }
    }

    @MainActor
    private func undatedRows(in app: XCUIApplication) -> [XCUIElement] {
        listRows(in: app).filter { row in Self.undated.contains { row.label.contains($0) } }
    }

    @MainActor
    private func assertOrder(_ expected: [String], of rows: [XCUIElement], _ message: String) {
        XCTAssertEqual(rows.count, expected.count, "\(message): not every seeded row stands in the list")
        for (row, title) in zip(rows, expected) {
            XCTAssertTrue(row.label.contains(title), "\(message): expected \(title) here, found \(row.label)")
        }
    }

    @MainActor
    private func attachScreenshot(of app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Any entry of the menu (`TaskInteractions.menu`) appearing within 1.5 s fails.
    @MainActor
    private func assertNoMenuAppears(in app: XCUIApplication, _ message: String) {
        let entry = menuEntry(in: app)
        XCTAssertFalse(entry.waitForExistence(timeout: 1.5), "\(message): the menu opened (\(entry.identifier))")
    }

    @MainActor
    private func menuEntry(in app: XCUIApplication) -> XCUIElement {
        let ids = ["menuDone", "menuDelete", "menuKnaeuel", "menuKnaeuelRelease", "menuMoveDate"]
        return app.descendants(matching: .any).matching(NSPredicate(format: "identifier IN %@", ids)).firstMatch
    }

    // MARK: AC-1: the dragged row stays

    /// "Buch zurückgeben" (last, no place) held and dropped on "Rad flicken" stands there afterwards, and still
    /// after the list is built again (back to the start page and in again).
    @MainActor
    func testDraggedRowStaysWhereItWasDropped() throws {
        let app = launchLooseEnds()
        assertOrder(Self.undated, of: undatedRows(in: app), "Before the drag")

        ListDrag(app: app) { self.undatedRows(in: app) }.drag("Buch zurückgeben", ontoRow: "Rad flicken")

        let want = ["Fenster putzen", "Buch zurückgeben", "Rad flicken", "Keller räumen"]
        assertOrder(want, of: undatedRows(in: app), "After the drag")
        attachScreenshot(of: app, named: "loose-dragged")

        let back = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5), "No way back from Loose ends")
        back.tap()
        openLooseEnds(in: app)
        assertOrder(want, of: undatedRows(in: app), "After building the list again")
        attachScreenshot(of: app, named: "loose-dragged-rebuilt")
    }

    // MARK: AC-6: the block bound holds

    /// A row of "no date" dragged onto the dated row above leaves every block as it was.
    @MainActor
    func testDragAcrossTheBlockBoundChangesNothing() throws {
        let app = launchLooseEnds()
        let before = listRows(in: app).map(\.label)
        XCTAssertTrue(before.first?.contains(Self.dated) == true, "The dated row does not stand above the block")

        ListDrag(app: app) { self.listRows(in: app) }
            .drag("Fenster putzen", onto: { self.taskRow(Self.dated, in: app) }, targetOffsetY: 0.5, extraAttempts: false)

        Thread.sleep(forTimeInterval: 1)   // let a drop that took settle before reading
        assertOrder([Self.dated] + Self.undated, of: listRows(in: app), "After the drag across the bound")
        assertNoMenuAppears(in: app, "Dragged across the bound")
        attachScreenshot(of: app, named: "loose-bound-holds")
    }

    // MARK: AC-7: no menu under "no date"

    /// Holding a row of "no date" 0.5, 1.0 or 1.5 s, without moving, opens no menu and picks nothing: every row
    /// stays, in its order.
    @MainActor
    func testLongPressUnderNoDateOpensNoMenu() throws {
        let app = launchLooseEnds()
        for hold in [0.5, 1.0, 1.5] {
            taskRow("Rad flicken", in: app).press(forDuration: hold)
            assertNoMenuAppears(in: app, "Held \(hold) s")
            if !taskRow(Self.undated[0], in: app).exists {
                // A row that is not lifted takes the release as a tap and opens its task: back to the list.
                app.navigationBars.buttons.firstMatch.tap()
            }
            assertOrder(Self.undated, of: undatedRows(in: app), "Held \(hold) s")
        }
        attachScreenshot(of: app, named: "loose-hold-no-menu")
    }

    /// Pressing and dragging, 0.5, 1.0 or 1.5 s held, never opens a menu and never picks an entry; nothing leaves.
    @MainActor
    func testPressAndDragUnderNoDateOpensNoMenu() throws {
        let app = launchLooseEnds()
        for hold in [0.5, 1.0, 1.5] {
            let source = taskRow("Keller räumen", in: app)
            let target = taskRow("Fenster putzen", in: app)
            source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: hold, thenDragTo: target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
                       withVelocity: .slow, thenHoldForDuration: 0.5)
            assertNoMenuAppears(in: app, "Pressed and dragged after \(hold) s")
            XCTAssertEqual(undatedRows(in: app).count, Self.undated.count, "After \(hold) s a row left the block")
        }
    }

    // MARK: AC-9: dated rows keep their menu

    @MainActor
    func testDatedRowKeepsItsMenu() throws {
        let app = launchLooseEnds()
        let row = taskRow(Self.dated, in: app)
        let entry = menuEntry(in: app)
        for duration in [1.2, 2.0, 3.0] where !entry.exists {
            row.press(forDuration: duration)
            _ = entry.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(entry.exists, "The dated row of Loose ends opens no menu")
        attachScreenshot(of: app, named: "loose-dated-menu")
    }

    // MARK: AC-8: the struck-through row

    /// A row of "no date" completed by swipe stands struck through for the Done window: held 1.0 or 3.0 s it opens
    /// no menu and Undo still takes the completion back.
    @MainActor
    func testStruckThroughRowUnderNoDateOpensNoMenu() throws {
        let app = launchLooseEnds(["--ui-testing-long-done-window"])
        for hold in [1.0, 3.0] {
            taskRow("Rad flicken", in: app).swipeRight()
            let complete = app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier BEGINSWITH %@", "swipeDone_")).firstMatch
            XCTAssertTrue(complete.waitForExistence(timeout: 5), "Swipe right offers no Complete")
            complete.tap()
            let undo = app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier BEGINSWITH %@", "undoComplete_")).firstMatch
            XCTAssertTrue(undo.waitForExistence(timeout: 5), "No struck-through row with Undo")

            taskRow("Rad flicken", in: app).press(forDuration: hold)
            assertNoMenuAppears(in: app, "Struck-through row held \(hold) s")
            if hold == 3.0 { attachScreenshot(of: app, named: "loose-struck-through-no-menu") }
            XCTAssertTrue(undo.exists, "Held \(hold) s: the struck-through row is gone")

            undo.tap()
            XCTAssertTrue(undo.waitForNonExistence(timeout: 5), "Undo did not take the completion back")
        }
        assertOrder(Self.undated, of: undatedRows(in: app), "After Undo")
    }
}
#endif
