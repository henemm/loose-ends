#if os(macOS)
import XCTest

/// #480 Schnitt 1 (Epic #467, board "Zeiger und Tastatur"): a list row is chosen with the arrow keys, Space
/// finishes it through the Undo window (#32), Delete asks first, and none of it touches a text field.
/// A click still opens the task and now also marks its row. The marked row exposes the selected trait on
/// the element that carries `taskRow_<id>`.
///
/// On the Mac the detail takes the list's place (one column, "Back" leads on), and the list has no text
/// field: the keys reach the list after a click on its paper, the text-focus case uses the capture field
/// that ⌘N opens.
/// Runs in the CI job "Mac Gallery (macOS)", in the sandbox of the real app, next to `MacDetailClickTests`;
/// its pictures leave as `mac-gallery-480-*`.
final class MacKeyboardTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: - Helpers

    /// A fresh app with three tasks, Loose ends open. Rows come back top to bottom.
    @MainActor
    private func openList(dark: Bool = false) -> (XCUIApplication, XCUIElement, [XCUIElement]) {
        let app = macLaunch(dark: dark)
        _ = macOpenMainWindowIfNeeded(app)
        XCTAssertTrue(macElement("startCaptureField", in: app).waitForExistence(timeout: 20), "No start page")
        for text in ["Rasen mähen", "Schlüssel abholen", "Vertrag ablegen"] {
            macCapture(text, in: app)
        }
        let window = macMainWindow(of: app)
        let listRow = macElement("viewRow_open", in: window)
        XCTAssertTrue(listRow.waitForExistence(timeout: 10), "Sidebar shows no viewRow_open")
        listRow.click()
        let rows = waitForRows(3, in: window)
        XCTAssertEqual(rows.count, 3, "Loose ends should list the three captured tasks")
        return (app, window, rows)
    }

    /// The task rows from one snapshot of the window, top to bottom (#631): identifier, frame and selection
    /// come from one read. Rows bound by index re-resolve per attribute, and a row that left between `exists`
    /// and `frame` (the completed row animating out while `waitForRows` polls) threw "Failed to get matching
    /// snapshot" instead of returning false (PR #628, run 39857377394).
    @MainActor
    private func taskRowSnapshots(in window: XCUIElement) -> [any XCUIElementSnapshot] {
        let root: any XCUIElementSnapshot
        do {
            root = try window.snapshot()
        } catch {
            XCTFail("No snapshot of the window: \(error)")
            return []
        }
        var rows: [any XCUIElementSnapshot] = []
        var pending = root.children
        while let next = pending.popLast() {
            if next.identifier.hasPrefix("taskRow_") { rows.append(next) }
            pending.append(contentsOf: next.children)
        }
        return rows.sorted { $0.frame.minY < $1.frame.minY }
    }

    /// The rows as elements, for clicks; each resolves by its identifier when it is used.
    @MainActor
    private func taskRows(in window: XCUIElement) -> [XCUIElement] {
        taskRowSnapshots(in: window).map { window.descendants(matching: .any).matching(identifier: $0.identifier).firstMatch }
    }

    @MainActor
    private func waitForRows(_ count: Int, in window: XCUIElement, timeout: TimeInterval = 10) -> [XCUIElement] {
        _ = waitUntil(timeout) { taskRowSnapshots(in: window).count == count }
        return taskRows(in: window)
    }

    @MainActor
    private func waitUntil(_ timeout: TimeInterval = 5, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        return condition()
    }

    @MainActor
    private func id(of row: XCUIElement) -> String { row.identifier }

    @MainActor
    private func undoButtons(in scope: XCUIElement) -> XCUIElementQuery {
        scope.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "undoComplete_"))
    }

    /// A click opens the task: on the Mac the detail takes the list's place.
    @MainActor
    private func clickRow(_ row: XCUIElement, in window: XCUIElement) {
        row.click()
        XCTAssertTrue(macElement("detailRawTextMarker", in: window).waitForExistence(timeout: 10), "Detail did not open")
    }

    /// "Back" from the detail to the list: the toolbar button named so, else the first toolbar button.
    @MainActor
    private func goBack(in window: XCUIElement) {
        let named = window.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Back' OR identifier CONTAINS[c] 'Back'")).firstMatch
        let button = named.waitForExistence(timeout: 3) ? named : window.toolbars.buttons.firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), "The detail shows no way back to the list")
        macShot(window, "mac-gallery-480-2-before-back")
        button.click()
        // The list is back when the detail's marker is gone, not merely when rows can be found.
        let gone = macElement("detailRawTextMarker", in: window).waitForNonExistence(timeout: 10)
        macShot(window, "mac-gallery-480-3-after-back")
        XCTAssertTrue(gone, "Back did not leave the detail (clicked: \(button.label) / \(button.identifier))")
        XCTAssertTrue(waitUntil(10) { !taskRows(in: window).isEmpty }, "The list did not come back")
    }

    /// Gives the list the keys the way a person does: a click on the paper below the last row.
    @MainActor
    private func focusList(_ rows: [XCUIElement], in window: XCUIElement) {
        guard let last = rows.last else { return XCTFail("No rows to focus") }
        // Inside the window: in run 39786681337 the point 80 pt below the last row lay under the window, on the
        // Dock, and the click started Contacts, so the keys never reached the app.
        let below = min(last.frame.maxY + 80, window.frame.maxY - 10)
        XCTAssertGreaterThan(below, last.frame.maxY + 10, "No paper below the last row inside the window: row ends at \(last.frame.maxY), window \(window.frame)")
        let origin = window.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: last.frame.midX - window.frame.minX, dy: below - window.frame.minY)).click()
    }

    /// Where the keys went, for a failure message: the writing line's focus and whether the app is in front.
    @MainActor
    private func keyNote(_ app: XCUIApplication, _ window: XCUIElement) -> String {
        let field = macElement("startCaptureField", in: window)
        let focused = field.exists ? ((field.value(forKey: "hasKeyboardFocus") as? Bool) ?? false) : false
        return "writing line focused: \(focused), app in front: \(app.state == .runningForeground)"
    }

    @MainActor
    private func selectedRows(in window: XCUIElement) -> [String] {
        taskRowSnapshots(in: window).filter { $0.isSelected }.map { $0.identifier }
    }

    // MARK: - Arrows, Space

    @MainActor
    func testArrowsSelectAndSpaceCompletes() throws {
        let (app, window, rows) = openList()
        let ids = rows.map { id(of: $0) }
        focusList(rows, in: window)

        app.typeKey(.downArrow, modifierFlags: [])
        XCTAssertTrue(waitUntil { selectedRows(in: window) == [ids[0]] }, "Down without a choice should take the first row, marked: \(selectedRows(in: window))")
        app.typeKey(.downArrow, modifierFlags: [])
        XCTAssertTrue(waitUntil { selectedRows(in: window) == [ids[1]] }, "Down should choose the second row, marked: \(selectedRows(in: window))")
        app.typeKey(.upArrow, modifierFlags: [])
        XCTAssertTrue(waitUntil { selectedRows(in: window) == [ids[0]] }, "Up should go back to the first row")
        app.typeKey(.downArrow, modifierFlags: [])
        XCTAssertTrue(waitUntil { selectedRows(in: window) == [ids[1]] }, "Down should choose the second row again")

        app.typeKey(" ", modifierFlags: [])
        let undo = undoButtons(in: window).firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "Space should start the Done window with Undo")
        XCTAssertEqual(undo.identifier, "undoComplete_" + String(ids[1].dropFirst("taskRow_".count)), "Undo should belong to the chosen row")
        macShot(window, "mac-gallery-480-1-space-undo-window")

        let left = waitForRows(2, in: window, timeout: 12).map { id(of: $0) }
        XCTAssertEqual(left, [ids[0], ids[2]], "Only the chosen task should be done; the others stay")
        app.terminate()
    }

    // MARK: - Delete

    @MainActor
    func testDeleteAsksFirst() throws {
        let (app, window, rows) = openList()
        let ids = rows.map { id(of: $0) }
        focusList(rows, in: window)
        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(.downArrow, modifierFlags: [])
        XCTAssertTrue(waitUntil { selectedRows(in: window) == [ids[1]] }, "Two downs should choose the second row, marked: \(selectedRows(in: window))")

        app.typeKey(.delete, modifierFlags: [])
        let confirm = macElement("confirmDeleteButton", in: app)
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Delete should ask \"Delete this task?\" first")
        XCTAssertEqual(taskRows(in: window).count, 3, "Nothing is deleted before the answer")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 5), "Escape should close the question")
        XCTAssertEqual(taskRows(in: window).count, 3, "Cancelling deletes nothing")

        app.typeKey(.delete, modifierFlags: [])
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Delete should ask again")
        confirm.click()
        let left = waitForRows(2, in: window).map { id(of: $0) }
        XCTAssertEqual(left, [ids[0], ids[2]], "Only the chosen task should be deleted")
        app.terminate()
    }

    // MARK: - Text focus

    /// The list has no text field and the detail takes its place, so the text focus is the one ⌘N brings:
    /// with a row chosen, Delete goes to the capture field and touches no task.
    @MainActor
    func testTextFocusKeepsKeys() throws {
        let (app, window, rows) = openList()
        let ids = rows.map { id(of: $0) }
        focusList(rows, in: window)
        // The row is chosen first, so that a text field which lets the keys through would do harm.
        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(.downArrow, modifierFlags: [])
        XCTAssertTrue(waitUntil { selectedRows(in: window) == [ids[1]] }, "Two downs should choose the second row, marked: \(selectedRows(in: window))")

        app.typeKey("n", modifierFlags: .command)
        let field = macElement("captureTextField", in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 10), "⌘N opened no capture")
        field.typeText("a b")
        app.typeKey(.delete, modifierFlags: [])
        let value = (field.value as? String) ?? ""
        XCTAssertTrue(value.hasPrefix("a") && !value.contains("b"), "Delete should take the last letter out of the field, it holds \"\(value)\"")

        XCTAssertFalse(undoButtons(in: app).firstMatch.exists, "Space in a text field must not finish a task")
        XCTAssertFalse(macElement("confirmDeleteButton", in: app).exists, "Delete in a text field must not ask to delete a task")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), "Escape should close the capture")
        XCTAssertEqual(taskRows(in: window).count, 3, "No task should have gone")
        app.terminate()
    }

    // MARK: - Click

    @MainActor
    func testClickOpensAndMarks() throws {
        let (app, window, rows) = openList()
        let ids = rows.map { id(of: $0) }
        clickRow(rows[1], in: window)
        XCTAssertTrue(macElement("detailTitleField", in: window).waitForExistence(timeout: 5), "The click should still open the task")
        goBack(in: window)
        let marked = waitUntil { selectedRows(in: window) == [ids[1]] }
        if !marked {
            let hierarchy = XCTAttachment(string: app.debugDescription)
            hierarchy.name = "mac-gallery-480-hierarchy-after-back"
            hierarchy.lifetime = .keepAlways
            add(hierarchy)
        }
        XCTAssertTrue(marked, "The opened row should be marked on the way back: \(selectedRows(in: window)) of \(taskRows(in: window).count) rows")
        app.terminate()
    }

    // MARK: - Shortcuts that stay (AC-8)

    @MainActor
    func testShortcutsAndContextMenu() throws {
        let (app, _, rows) = openList()

        // ⌘N from a list opens the capture sheet (on the start page it goes into the field).
        app.typeKey("n", modifierFlags: .command)
        XCTAssertTrue(macElement("captureTextField", in: app).waitForExistence(timeout: 10), "⌘N opened no capture")
        app.typeKey(.escape, modifierFlags: [])

        // ⌘, opens the settings window.
        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows.containing(.any, identifier: "reminderTimePicker").firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 10), "⌘, opened no settings window")
        app.typeKey("w", modifierFlags: .command)

        // The right click shows the row's menu, the same entries as on the iPhone.
        rows[0].rightClick()
        XCTAssertTrue(app.menuItems["Delete"].firstMatch.waitForExistence(timeout: 5)
                      || macElement("menuDelete", in: app).waitForExistence(timeout: 5),
                      "Right click should show the row's menu with Delete")
        app.typeKey(.escape, modifierFlags: [])
        app.terminate()
    }

    // MARK: - Pictures (AC-3)

    @MainActor
    private func photographSelection(dark: Bool, name: String) {
        let (app, window, rows) = openList(dark: dark)
        let ids = rows.map { id(of: $0) }
        focusList(rows, in: window)
        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(.downArrow, modifierFlags: [])
        XCTAssertTrue(waitUntil { selectedRows(in: window) == [ids[1]] }, "Two downs should choose the second row")
        macShot(window, name)
        app.terminate()
    }

    @MainActor
    func testSelectionPhotoLight() throws {
        photographSelection(dark: false, name: "mac-gallery-480-selection-light")
    }

    @MainActor
    func testSelectionPhotoDark() throws {
        photographSelection(dark: true, name: "mac-gallery-480-selection-dark")
    }

    // MARK: - Start page (#480 Schnitt 2)

    /// A fresh app with `count` tasks due today, start page open. The "Now" rows come back top to bottom,
    /// at most five while the block is folded.
    @MainActor
    private func openStart(_ count: Int = 4, dark: Bool = false) -> (XCUIApplication, XCUIElement, [XCUIElement]) {
        let app = macLaunch(dark: dark)
        _ = macOpenMainWindowIfNeeded(app)
        XCTAssertTrue(macElement("startCaptureField", in: app).waitForExistence(timeout: 20), "No start page")
        for number in 1...count {
            macCapture("Heute Aufgabe \(number)", in: app)
        }
        let window = macMainWindow(of: app)
        // Return keeps the cursor in the line and the drawer open (#601); its rows push Now down. A person leaves
        // the line with Escape, the drawer folds, and Now stands where the paper below it is in the window.
        app.typeKey(.escape, modifierFlags: [])
        let drawerRow = window.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "drawerRow_")).firstMatch
        XCTAssertTrue(drawerRow.waitForNonExistence(timeout: 10), "Escape should fold the drawer")
        let rows = waitForNowRows(min(count, 5), in: window)
        XCTAssertEqual(rows.count, min(count, 5), "Now should show the tasks due today")
        return (app, window, rows)
    }

    /// The Now rows from one snapshot of the window, top to bottom. One read for identifier, frame and selection:
    /// rows bound by index re-resolve per attribute, and a row that left meanwhile failed the test with "Failed to
    /// get matching snapshot" (run 39811214025, a completed row animating out).
    @MainActor
    private func nowRowSnapshots(in window: XCUIElement) -> [any XCUIElementSnapshot] {
        let root: any XCUIElementSnapshot
        do {
            root = try window.snapshot()
        } catch {
            XCTFail("No snapshot of the window: \(error)")
            return []
        }
        var rows: [any XCUIElementSnapshot] = []
        var pending = root.children
        while let next = pending.popLast() {
            if next.identifier.hasPrefix("startNowRow_") { rows.append(next) }
            pending.append(contentsOf: next.children)
        }
        return rows.sorted { $0.frame.minY < $1.frame.minY }
    }

    @MainActor
    private func nowRows(in window: XCUIElement) -> [XCUIElement] {
        nowRowSnapshots(in: window).map { window.descendants(matching: .any).matching(identifier: $0.identifier).firstMatch }
    }

    @MainActor
    private func waitForNowRows(_ count: Int, in window: XCUIElement, timeout: TimeInterval = 10) -> [XCUIElement] {
        _ = waitUntil(timeout) { nowRowSnapshots(in: window).count == count }
        return nowRows(in: window)
    }

    @MainActor
    private func selectedNowRows(in window: XCUIElement) -> [String] {
        nowRowSnapshots(in: window).filter { $0.isSelected }.map { $0.identifier }
    }

    /// The task id behind a row, for the Undo button's identifier.
    private func taskID(_ rowID: String) -> String {
        String(rowID.dropFirst("startNowRow_".count))
    }

    /// Back to the start page through its sidebar entry; the start page is built anew.
    @MainActor
    private func backToStart(in window: XCUIElement) {
        let start = macElement("viewRow_start", in: window)
        XCTAssertTrue(start.waitForExistence(timeout: 5), "Sidebar shows no Start page")
        start.click()
        XCTAssertTrue(macElement("detailRawTextMarker", in: window).waitForNonExistence(timeout: 10), "Start page did not come back")
        XCTAssertTrue(waitUntil(10) { !nowRows(in: window).isEmpty }, "Now did not come back")
    }

    /// Chooses the row at `index` with the keys: a click on the paper below the rows, then Down.
    @MainActor
    private func chooseNow(_ index: Int, in app: XCUIApplication, window: XCUIElement) -> [String] {
        let rows = nowRows(in: window)
        let ids = rows.map(\.identifier)
        focusList(rows, in: window)
        for _ in 0...index {
            app.typeKey(.downArrow, modifierFlags: [])
        }
        XCTAssertTrue(waitUntil { selectedNowRows(in: window) == [ids[index]] },
                      "\(index + 1) downs should choose Now row \(index + 1), marked: \(selectedNowRows(in: window)); \(keyNote(app, window))")
        return ids
    }

    @MainActor
    func testStartArrowsSelectAndSpaceCompletes() throws {
        let (app, window, rows) = openStart()
        let ids = rows.map(\.identifier)
        clickRow(rows[0], in: window)
        backToStart(in: window)
        XCTAssertTrue(waitUntil { selectedNowRows(in: window) == [ids[0]] }, "The opened row should be marked")
        focusList(nowRows(in: window), in: window)

        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(.upArrow, modifierFlags: [])
        XCTAssertTrue(waitUntil { selectedNowRows(in: window) == [ids[1]] }, "Down down up should choose the second row, marked: \(selectedNowRows(in: window))")
        app.typeKey(.upArrow, modifierFlags: [])
        app.typeKey(.upArrow, modifierFlags: [])
        XCTAssertTrue(waitUntil { selectedNowRows(in: window) == [ids[0]] }, "Up at the top should stay on the first row")
        app.typeKey(.downArrow, modifierFlags: [])

        app.typeKey(" ", modifierFlags: [])
        let undo = undoButtons(in: window).firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "Space should start the Done window with Undo")
        XCTAssertEqual(undo.identifier, "undoComplete_" + taskID(ids[1]), "Undo should belong to the chosen row")
        app.typeKey(" ", modifierFlags: [])
        XCTAssertEqual(undoButtons(in: window).count, 1, "A second Space must not plan anything twice")
        macShot(window, "mac-gallery-480-s2-1-space-undo-window")

        let left = waitForNowRows(3, in: window, timeout: 12).map(\.identifier)
        XCTAssertEqual(left, [ids[0], ids[2], ids[3]], "Only the chosen task should be done; the others stay")
        app.terminate()
    }

    @MainActor
    func testStartMoreExtendsRows() throws {
        let (app, window, rows) = openStart(7)
        let ids = rows.map(\.identifier)
        focusList(rows, in: window)
        for _ in 0..<7 { app.typeKey(.downArrow, modifierFlags: []) }
        XCTAssertTrue(waitUntil { selectedNowRows(in: window) == [ids[4]] }, "Folded, Down should stop on row 5, marked: \(selectedNowRows(in: window)); \(keyNote(app, window))")

        let more = macElement("nowMore", in: window)
        XCTAssertTrue(more.waitForExistence(timeout: 5), "Seven tasks should leave a more row")
        more.click()
        let all = waitForNowRows(7, in: window).map(\.identifier)
        XCTAssertEqual(all.count, 7, "More should show all seven")
        focusList(nowRows(in: window), in: window)
        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(.downArrow, modifierFlags: [])
        XCTAssertTrue(waitUntil { selectedNowRows(in: window) == [all[6]] }, "Unfolded, Down should reach row 7, marked: \(selectedNowRows(in: window)); \(keyNote(app, window))")
        app.terminate()
    }

    @MainActor
    func testStartDeleteAsksFirst() throws {
        let (app, window, _) = openStart()
        let ids = chooseNow(1, in: app, window: window)

        app.typeKey(.delete, modifierFlags: [])
        let confirm = macElement("confirmDeleteButton", in: app)
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Delete should ask \"Delete this task?\" first")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 5), "Escape should close the question")
        XCTAssertEqual(nowRows(in: window).count, 4, "Cancelling deletes nothing")

        app.typeKey(.delete, modifierFlags: [])
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Delete should ask again")
        confirm.click()
        let left = waitForNowRows(3, in: window).map(\.identifier)
        XCTAssertEqual(left, [ids[0], ids[2], ids[3]], "Only the chosen task should be deleted")
        app.terminate()
    }

    /// The writing line sits in the same list as Now: its keys stay in the field.
    @MainActor
    func testStartWritingLineKeepsKeys() throws {
        let (app, window, _) = openStart()
        let ids = chooseNow(1, in: app, window: window)

        let field = macElement("startCaptureField", in: window)
        field.click()
        let chosenBefore = selectedNowRows(in: window)
        XCTAssertEqual(chosenBefore, [ids[1]], "The chosen row should still be marked while the writing line holds the focus")
        field.typeText("a b")
        app.typeKey(.delete, modifierFlags: [])
        app.typeKey(.downArrow, modifierFlags: [])
        let value = (field.value as? String) ?? ""
        XCTAssertTrue(value.hasPrefix("a") && !value.contains("b"), "Delete should take the last letter out of the field, it holds \"\(value)\"")
        XCTAssertFalse(undoButtons(in: window).firstMatch.exists, "Space in the writing line must not finish a task")
        XCTAssertFalse(macElement("confirmDeleteButton", in: app).exists, "Delete in the writing line must not ask to delete a task")
        XCTAssertEqual(selectedNowRows(in: window), chosenBefore, "Down in the writing line must not move the choice")
        XCTAssertEqual(nowRows(in: window).count, 4, "No task should have gone")
        app.terminate()
    }

    @MainActor
    func testStartNewTaskShortcutFocusesWritingLine() throws {
        let (app, window, _) = openStart()
        _ = chooseNow(0, in: app, window: window)
        app.typeKey("n", modifierFlags: .command)
        app.typeKey("x", modifierFlags: [])
        let field = macElement("startCaptureField", in: window)
        XCTAssertTrue(waitUntil { ((field.value as? String) ?? "").contains("x") }, "⌘N should put the cursor in the writing line (#472)")
        XCTAssertFalse(undoButtons(in: window).firstMatch.exists, "Nothing should be finished")
        app.terminate()
    }

    @MainActor
    func testStartHasNoListFocusOnAppear() throws {
        let (app, window, _) = openStart()
        let open = macElement("viewRow_open", in: window)
        XCTAssertTrue(open.waitForExistence(timeout: 10), "Sidebar shows no viewRow_open")
        open.click()
        XCTAssertTrue(waitUntil(10) { !taskRows(in: window).isEmpty }, "Loose ends did not open")
        backToStart(in: window)
        app.typeKey(" ", modifierFlags: [])
        app.typeKey(.downArrow, modifierFlags: [])
        XCTAssertTrue(selectedNowRows(in: window).isEmpty, "No row should be chosen when the start page appears")
        XCTAssertFalse(undoButtons(in: window).firstMatch.exists, "Space on a fresh start page must not finish a task")
        app.terminate()
    }

    @MainActor
    func testStartSelectionSurvivesDetail() throws {
        let (app, window, _) = openStart()
        let ids = chooseNow(2, in: app, window: window)
        let open = macElement("viewRow_open", in: window)
        XCTAssertTrue(open.waitForExistence(timeout: 10), "Sidebar shows no viewRow_open")
        open.click()
        XCTAssertTrue(waitUntil(10) { !taskRows(in: window).isEmpty }, "Loose ends did not open")
        backToStart(in: window)
        XCTAssertTrue(waitUntil { selectedNowRows(in: window) == [ids[2]] }, "The choice should survive leaving the start page, marked: \(selectedNowRows(in: window))")
        app.terminate()
    }

    @MainActor
    func testStartSelectionClearsWhenRowGoes() throws {
        let (app, window, _) = openStart()
        _ = chooseNow(1, in: app, window: window)
        app.typeKey(" ", modifierFlags: [])
        XCTAssertEqual(waitForNowRows(3, in: window, timeout: 12).count, 3, "The chosen task should be done")
        XCTAssertTrue(selectedNowRows(in: window).isEmpty, "No row should be chosen once the chosen one is gone")
        app.typeKey(" ", modifierFlags: [])
        XCTAssertFalse(undoButtons(in: window).firstMatch.waitForExistence(timeout: 2), "Space must not move on to another row")
        app.terminate()
    }

    // MARK: - ⌥↑/⌥↓ move a row of Now (#1047, Epic #1042 S4)

    static let nowOrderTitles = ["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"]

    /// The start page with the seed of `--ui-testing-now-order`: Zahnarzt (anchor 09:30), Anna anrufen, Telefonat
    /// (anchor 14:00), Steuerbescheid, Wäsche; clock of "Now" fixed at 08:00. Five rows, nothing folded away.
    @MainActor
    private func openNowOrder() -> (XCUIApplication, XCUIElement) {
        let app = macLaunch(dark: false, extra: ["--ui-testing-now-order"])
        _ = macOpenMainWindowIfNeeded(app)
        let window = macMainWindow(of: app)
        XCTAssertTrue(macElement("startCaptureField", in: window).waitForExistence(timeout: 20), "No start page")
        XCTAssertEqual(waitForNowRows(5, in: window).count, 5, "Now should show the five seeded tasks")
        XCTAssertEqual(nowTitles(in: window), Self.nowOrderTitles, "The seed's order of Now")
        return (app, window)
    }

    /// The titles of the Now rows from one snapshot, top to bottom.
    @MainActor
    private func nowTitles(in window: XCUIElement) -> [String] {
        nowRowSnapshots(in: window).map { row in
            let words = row.label + " " + ((row.value as? String) ?? "")
            return Self.nowOrderTitles.first { words.contains($0) } ?? words
        }
    }

    /// The row id of the Now row titled `title`.
    @MainActor
    private func nowRowID(_ title: String, in window: XCUIElement) -> String {
        nowRowSnapshots(in: window).first { ($0.label + " " + (($0.value as? String) ?? "")).contains(title) }?.identifier ?? ""
    }

    /// Chooses the Now row titled `title` with the keys, as a person does: a click on the paper, then Down.
    @MainActor
    private func chooseNow(_ title: String, in app: XCUIApplication, window: XCUIElement) -> String {
        guard let index = nowTitles(in: window).firstIndex(of: title) else {
            XCTFail("Now shows no \(title): \(nowTitles(in: window))")
            return ""
        }
        return chooseNow(index, in: app, window: window)[index]
    }

    @MainActor
    func testStartOptionArrowsMoveOnePlace() throws {
        let (app, window) = openNowOrder()
        let anna = chooseNow("Anna anrufen", in: app, window: window)

        app.typeKey(.downArrow, modifierFlags: .option)
        let overAnchor = ["Zahnarzt", "Telefonat", "Anna anrufen", "Steuerbescheid", "Wäsche"]
        XCTAssertTrue(waitUntil { nowTitles(in: window) == overAnchor },
                      "⌥↓ should move Anna one place, over the anchor Telefonat: \(nowTitles(in: window)); \(keyNote(app, window))")
        macShot(window, "mac-gallery-1047-option-down")
        XCTAssertEqual(selectedNowRows(in: window), [anna], "The choice should stay on the moved row")

        app.typeKey(.upArrow, modifierFlags: .option)
        XCTAssertTrue(waitUntil { nowTitles(in: window) == Self.nowOrderTitles },
                      "⌥↑ should move Anna back in front of Telefonat: \(nowTitles(in: window))")
        app.typeKey(.upArrow, modifierFlags: .option)
        let top = ["Anna anrufen", "Zahnarzt", "Telefonat", "Steuerbescheid", "Wäsche"]
        XCTAssertTrue(waitUntil { nowTitles(in: window) == top },
                      "⌥↑ should move Anna in front of the anchor Zahnarzt: \(nowTitles(in: window))")
        app.typeKey(.upArrow, modifierFlags: .option)
        XCTAssertFalse(waitUntil(1.5) { nowTitles(in: window) != top }, "⌥↑ at the top must not move anything")
        XCTAssertEqual(selectedNowRows(in: window), [anna], "The choice should still be on Anna")
        XCTAssertFalse(macElement("detailRawTextMarker", in: window).exists, "A key move must not open the task")
        app.terminate()
    }

    @MainActor
    func testStartOptionArrowsLeaveAnchorsAndEdges() throws {
        let (app, window) = openNowOrder()
        let dentist = chooseNow("Zahnarzt", in: app, window: window)
        app.typeKey(.downArrow, modifierFlags: .option)
        XCTAssertFalse(waitUntil(1.5) { nowTitles(in: window) != Self.nowOrderTitles }, "⌥↓ on an anchor must not move it")
        XCTAssertEqual(selectedNowRows(in: window), [dentist], "The anchor should stay chosen")

        // On from the anchor with the bare arrows to the last row.
        for _ in 0..<4 { app.typeKey(.downArrow, modifierFlags: []) }
        let laundry = nowRowID("Wäsche", in: window)
        XCTAssertTrue(waitUntil { selectedNowRows(in: window) == [laundry] }, "Four downs should choose Wäsche: \(selectedNowRows(in: window))")
        app.typeKey(.downArrow, modifierFlags: .option)
        XCTAssertFalse(waitUntil(1.5) { nowTitles(in: window) != Self.nowOrderTitles }, "⌥↓ on the last row must not move it")
        XCTAssertEqual(selectedNowRows(in: window), [laundry], "The last row should stay chosen")

        // ⌥ with another modifier is not the move (AC-8).
        app.typeKey(.upArrow, modifierFlags: [.option, .shift])
        app.typeKey(.upArrow, modifierFlags: [.option, .command])
        XCTAssertFalse(waitUntil(1.5) { nowTitles(in: window) != Self.nowOrderTitles }, "⌥ with ⇧ or ⌘ must not move the row")
        XCTAssertFalse(undoButtons(in: window).firstMatch.exists, "Nothing should be finished")
        app.terminate()
    }

    /// AC-7: without the `Button` the row still opens on a click and marks itself, and it stays a button for
    /// VoiceOver.
    @MainActor
    func testStartClickOpensAndMarks() throws {
        let (app, window) = openNowOrder()
        let anna = nowRowID("Anna anrufen", in: window)
        let row = macElement(anna, in: window)
        XCTAssertTrue(row.waitForExistence(timeout: 5), "Now shows no Anna anrufen")
        let isButton = row.elementType == .button
            || window.buttons.matching(NSPredicate(format: "identifier == %@ OR label CONTAINS %@", anna, "Anna anrufen")).count > 0
        XCTAssertTrue(isButton, "The row should still be a button for VoiceOver, type \(row.elementType.rawValue)")
        clickRow(row, in: window)
        backToStart(in: window)
        XCTAssertTrue(waitUntil { selectedNowRows(in: window) == [anna] }, "The opened row should be marked: \(selectedNowRows(in: window))")
        XCTAssertEqual(nowTitles(in: window), Self.nowOrderTitles, "A click must not move a row")
        app.terminate()
    }

    // MARK: - Next up (#1053)

    static let nextTitles = ["Anna anrufen", "Wäsche", "Blumen gießen"]

    /// "Next up" with the three lined-up tasks of `--ui-testing-now-order --ui-testing-now-passed`.
    @MainActor
    private func openNextUp() -> (XCUIApplication, XCUIElement, [XCUIElement]) {
        let app = macLaunch(dark: false, extra: ["--ui-testing-now-order", "--ui-testing-now-passed"])
        _ = macOpenMainWindowIfNeeded(app)
        let window = macMainWindow(of: app)
        chooseList("viewRow_next", in: window)
        let rows = waitForRows(3, in: window)
        XCTAssertEqual(nextOrder(in: window), Self.nextTitles, "The seed's order of Next up")
        return (app, window, rows)
    }

    @MainActor
    private func chooseList(_ id: String, in window: XCUIElement) {
        let entry = macElement(id, in: window)
        XCTAssertTrue(entry.waitForExistence(timeout: 20), "Sidebar shows no \(id)")
        entry.click()
    }

    /// The titles of the list's rows from one snapshot, top to bottom.
    @MainActor
    private func nextOrder(in window: XCUIElement) -> [String] {
        taskRowSnapshots(in: window).map { row in
            let words = row.label + " " + ((row.value as? String) ?? "")
            return Self.nextTitles.first { words.contains($0) } ?? words
        }
    }

    /// AC-2, AC-5: a click opens the task and it stays open, "Back" leads to the list with the row marked and
    /// nothing moved; the row is a button for VoiceOver.
    @MainActor
    func testNextUpClickOpensAndMarks() throws {
        let (app, window, rows) = openNextUp()
        guard rows.count == 3 else { return XCTFail("Next up should show three rows") }
        let laundry = id(of: rows[1])
        let isButton = rows[1].elementType == .button
            || window.buttons.matching(NSPredicate(format: "identifier == %@ OR label CONTAINS %@", laundry, "Wäsche")).count > 0
        XCTAssertTrue(isButton, "The row should be a button for VoiceOver, type \(rows[1].elementType.rawValue)")

        clickRow(rows[1], in: window)
        let title = macElement("detailTitleField", in: window)
        XCTAssertTrue(title.waitForExistence(timeout: 5), "The click should open the task")
        XCTAssertFalse(waitUntil(2) { !title.exists }, "The detail closed by itself")
        macShot(window, "mac-gallery-1053-detail")
        goBack(in: window)
        XCTAssertTrue(waitUntil { selectedRows(in: window) == [laundry] },
                      "The opened row should be marked on the way back: \(selectedRows(in: window))")
        XCTAssertEqual(nextOrder(in: window), Self.nextTitles, "A click must not move a row")
        app.terminate()
    }

    /// AC-3: one view instance serves every list of the sidebar, so the open detail must not outlive the change.
    @MainActor
    func testNextUpDetailClosesWithAnotherList() throws {
        let (app, window, rows) = openNextUp()
        guard let first = rows.first else { return XCTFail("Next up shows no row") }
        clickRow(first, in: window)
        chooseList("viewRow_open", in: window)
        let marker = macElement("detailRawTextMarker", in: window)
        XCTAssertTrue(marker.waitForNonExistence(timeout: 10), "The other list should take the detail's place")
        XCTAssertTrue(waitUntil(10) { taskRowSnapshots(in: window).count > 3 }, "Loose ends should show its tasks")

        chooseList("viewRow_next", in: window)
        XCTAssertTrue(waitUntil(10) { nextOrder(in: window) == Self.nextTitles }, "Next up should show its list: \(nextOrder(in: window))")
        XCTAssertFalse(marker.waitForExistence(timeout: 1.5), "The old detail came back with the list")
        app.terminate()
    }

    /// AC-4: the keys of #480 hold in "Next up", after a drag with the mouse too.
    @MainActor
    func testNextUpKeysAfterDrag() throws {
        let (app, window, rows) = openNextUp()
        guard rows.count == 3 else { return XCTFail("Next up should show three rows") }
        rows[2].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            // 7 pt above the words: only the row's top quarter means "before it" (see `MacGalleryTests`).
            .click(forDuration: 0.5, thenDragTo: rows[0].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0))
                       .withOffset(CGVector(dx: 0, dy: -7)),
                   withVelocity: .slow, thenHoldForDuration: 0.5)
        let dragged = ["Blumen gießen", "Anna anrufen", "Wäsche"]
        XCTAssertTrue(waitUntil { nextOrder(in: window) == dragged }, "The drag should move the row: \(nextOrder(in: window))")
        let moved = taskRows(in: window)
        let ids = moved.map { id(of: $0) }
        focusList(moved, in: window)

        app.typeKey(.downArrow, modifierFlags: [])
        XCTAssertTrue(waitUntil { selectedRows(in: window) == [ids[0]] }, "Down should choose the first row: \(selectedRows(in: window))")
        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(.upArrow, modifierFlags: [])
        XCTAssertTrue(waitUntil { selectedRows(in: window) == [ids[1]] }, "The arrows should choose the second row: \(selectedRows(in: window))")

        app.typeKey(.delete, modifierFlags: [])
        let confirm = macElement("confirmDeleteButton", in: app)
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Delete should ask first")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 5), "Escape should close the question")
        XCTAssertEqual(nextOrder(in: window), dragged, "Cancelling deletes nothing")

        app.typeKey(" ", modifierFlags: [])
        let undo = undoButtons(in: window).firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "Space should start the Done window with Undo")
        XCTAssertEqual(undo.identifier, "undoComplete_" + String(ids[1].dropFirst("taskRow_".count)), "Undo should belong to the chosen row")
        macShot(window, "mac-gallery-1053-space-undo-window")
        let left = waitForRows(2, in: window, timeout: 12).map { id(of: $0) }
        XCTAssertEqual(left, [ids[0], ids[2]], "Only the chosen task should be done")
        app.terminate()
    }

    /// AC-6: "New date" in the margin keeps its own click; the row around it must not open the task. The row is one
    /// combined element, so the click goes to the margin (54 pt wide) at its left edge.
    @MainActor
    func testNextUpNewDateButtonKeepsItsClick() throws {
        let app = macLaunch(dark: false, extra: ["--ui-testing-leftovers"])
        _ = macOpenMainWindowIfNeeded(app)
        let window = macMainWindow(of: app)
        chooseList("viewRow_next", in: window)
        let rows = waitForRows(2, in: window)
        guard let row = rows.first else { return XCTFail("Next up shows no row") }
        XCTAssertTrue(row.label.contains("Altpapier") || ((row.value as? String) ?? "").contains("Altpapier"),
                      "The first row should be the passed one: \(row.label)")
        row.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: 30, dy: row.frame.height / 2)).click()
        XCTAssertTrue(macElement("newDateTomorrow", in: app).waitForExistence(timeout: 10), "New date should open its sheet")
        macShot(window, "mac-gallery-1053-new-date")
        XCTAssertFalse(macElement("detailRawTextMarker", in: window).exists, "The button must not open the task")
        app.terminate()
    }

    @MainActor
    func testWindowMinimumSize() throws {
        let (app, window, _) = openStart(1)
        // Run 39776539157: the window filled the 1024 x 768 screen (0, 31, 1024, 674), so its side edges and
        // corners lay on the screen's edge, and `press` (XCUICoordinate.h files it under touch events) moved
        // nothing at any grip. The mouse API `click(forDuration:thenDragTo:)` first pulls the title bar sideways
        // only: run 39786681337 pulled it down by 80 and the bottom edge left the screen (784 > 768), and its top
        // edge grip caught the title bar. So the left edge (proven there: width down to 760) and the bottom edge,
        // each pulled far into the window. The bottom grip sits 2 pt below the window (705 there), above the Dock's
        // bar, which the recording of that run shows from about 708.
        var notes = ["screen \(XCUIScreen.main.screenshot().image.size), window \(window.frame)"]
        let titleBar = window.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0)).withOffset(CGVector(dx: 0, dy: 14))
        titleBar.click(forDuration: 0.3, thenDragTo: titleBar.withOffset(CGVector(dx: 150, dy: 0)),
                       withVelocity: .slow, thenHoldForDuration: 0.3)
        _ = macWait(timeout: 2) { window.frame.minX > 50 }
        notes.append("moved: \(window.frame)")
        let before = window.frame.size
        let grips: [(String, CGVector, CGVector, CGVector)] = [
            ("left edge", CGVector(dx: 0, dy: 0.5), CGVector(dx: -3, dy: 0), CGVector(dx: 700, dy: 0)),
            ("bottom edge", CGVector(dx: 0.5, dy: 1), CGVector(dx: 0, dy: 2), CGVector(dx: 0, dy: -500)),
        ]
        for (name, point, offset, pull) in grips {
            let grip = window.coordinate(withNormalizedOffset: point).withOffset(offset)
            let last = window.frame.size
            grip.click(forDuration: 0.5, thenDragTo: grip.withOffset(pull), withVelocity: .slow, thenHoldForDuration: 0.3)
            _ = macWait(timeout: 2) { window.frame.size != last }
            notes.append("\(name): \(window.frame)")
        }
        let log = XCTAttachment(string: notes.joined(separator: "\n"))
        log.name = "mac-gallery-480-s2-window-drag"
        log.lifetime = .keepAlways
        add(log)
        macShot(window, "mac-gallery-480-s2-window-after-drag")
        let size = window.frame.size
        let trace = notes.joined(separator: " | ")
        XCTAssertGreaterThanOrEqual(size.width, 760, "The window should not get narrower than 760 pt, it is \(size); tries: \(trace)")
        XCTAssertGreaterThanOrEqual(size.height, 520, "The window should not get lower than 520 pt, it is \(size); tries: \(trace)")
        XCTAssertLessThan(size.width, before.width - 100, "The drag should have shrunk the window from \(before), it is \(size); tries: \(trace)")
        XCTAssertLessThan(size.height, before.height - 100, "The drag should have lowered the window from \(before), it is \(size); tries: \(trace)")
        app.terminate()
    }

    @MainActor
    private func photographStartSelection(dark: Bool, name: String) {
        let (app, window, _) = openStart(dark: dark)
        let ids = chooseNow(1, in: app, window: window)
        let other = nowRows(in: window).first { $0.identifier == ids[3] }
        other?.hover()
        macShot(window, name)
        app.terminate()
    }

    @MainActor
    func testStartSelectionPhotoLight() throws {
        photographStartSelection(dark: false, name: "mac-gallery-480-start-selection-light")
    }

    @MainActor
    func testStartSelectionPhotoDark() throws {
        photographStartSelection(dark: true, name: "mac-gallery-480-start-selection-dark")
    }

    // MARK: - ⌥↑/⌥↓ move a row of "no date" in Loose ends (#1067, Epic #1064 S3)

    static let looseTitles = ["Steuer abgeben", "Fenster putzen", "Rad flicken", "Keller räumen", "Buch zurückgeben"]

    /// "Loose ends" with the seed of `--ui-testing-loose-order`: the dated "Steuer abgeben" above the block "no date"
    /// (Fenster putzen, Rad flicken, Keller räumen, Buch zurückgeben).
    @MainActor
    private func openLooseOrder() -> (XCUIApplication, XCUIElement) {
        let app = macLaunch(dark: false, extra: ["--ui-testing-loose-order"])
        _ = macOpenMainWindowIfNeeded(app)
        let window = macMainWindow(of: app)
        chooseList("viewRow_open", in: window)
        XCTAssertTrue(waitUntil(10) { looseOrder(in: window) == Self.looseTitles },
                      "The seed's order of Loose ends: \(looseOrder(in: window))")
        return (app, window)
    }

    @MainActor
    private func looseOrder(in window: XCUIElement) -> [String] {
        taskRowSnapshots(in: window).map { row in
            let words = row.label + " " + ((row.value as? String) ?? "")
            return Self.looseTitles.first { words.contains($0) } ?? words
        }
    }

    /// Chooses the row at `index` with the keys, as a person does: a click on the paper, then Down `index + 1` times.
    @MainActor
    private func chooseLoose(_ index: Int, in app: XCUIApplication, window: XCUIElement) -> String {
        let rows = taskRows(in: window)
        focusList(rows, in: window)
        for _ in 0...index { app.typeKey(.downArrow, modifierFlags: []) }
        let id = rows[index].identifier
        XCTAssertTrue(waitUntil { selectedRows(in: window) == [id] },
                      "Down should choose row \(index): \(selectedRows(in: window)); \(keyNote(app, window))")
        return id
    }

    /// AC-2, AC-3: ⌥↓/⌥↑ move the chosen row of "no date" one place, the choice stays on it; the block's top edge
    /// (the dated row above) stops it, a dated row does not move, ⌥ with ⇧ or ⌘ moves nothing.
    @MainActor
    func testLooseOptionArrowsMoveOnePlace() throws {
        let (app, window) = openLooseOrder()
        let bike = chooseLoose(2, in: app, window: window)

        app.typeKey(.downArrow, modifierFlags: .option)
        let down = ["Steuer abgeben", "Fenster putzen", "Keller räumen", "Rad flicken", "Buch zurückgeben"]
        XCTAssertTrue(waitUntil { looseOrder(in: window) == down },
                      "⌥↓ should move Rad flicken one place: \(looseOrder(in: window)); \(keyNote(app, window))")
        macShot(window, "mac-gallery-1067-option-down")
        XCTAssertEqual(selectedRows(in: window), [bike], "The choice should stay on the moved row")

        app.typeKey(.upArrow, modifierFlags: .option)
        app.typeKey(.upArrow, modifierFlags: .option)
        let top = ["Steuer abgeben", "Rad flicken", "Fenster putzen", "Keller räumen", "Buch zurückgeben"]
        XCTAssertTrue(waitUntil { looseOrder(in: window) == top }, "Two ⌥↑ should lead to the top: \(looseOrder(in: window))")
        app.typeKey(.upArrow, modifierFlags: .option)
        XCTAssertFalse(waitUntil(1.5) { looseOrder(in: window) != top }, "⌥↑ at the block's top must not cross into the dated rows")
        app.typeKey(.upArrow, modifierFlags: [.option, .shift])
        app.typeKey(.downArrow, modifierFlags: [.option, .command])
        XCTAssertFalse(waitUntil(1.5) { looseOrder(in: window) != top }, "⌥ with ⇧ or ⌘ must not move the row")
        XCTAssertEqual(selectedRows(in: window), [bike], "The choice should still be on Rad flicken")

        // The dated row: chosen with the bare arrow, ⌥↓ leaves it.
        app.typeKey(.upArrow, modifierFlags: [])
        XCTAssertTrue(waitUntil { selectedRows(in: window).count == 1 && selectedRows(in: window) != [bike] }, "Up should choose the dated row")
        app.typeKey(.downArrow, modifierFlags: .option)
        XCTAssertFalse(waitUntil(1.5) { looseOrder(in: window) != top }, "⌥↓ on a dated row must not move anything")
        XCTAssertFalse(macElement("detailRawTextMarker", in: window).exists, "A key move must not open the task")
        XCTAssertFalse(undoButtons(in: window).firstMatch.exists, "Nothing should be finished")
        app.terminate()
    }
}
#endif
