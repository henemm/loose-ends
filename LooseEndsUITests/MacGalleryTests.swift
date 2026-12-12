#if os(macOS)
import AppKit
import CoreGraphics
import XCTest

/// #511: photographs the Mac app, light and dark, so the Mac tickets (#477–#480) get a picture of
/// "today" and a proof without Henning's Mac. Runs only in the CI job "Mac Gallery (macOS)", which
/// exports the attachments named `mac-gallery-*` as the `MacGallery` artifact. Asserts only that each
/// screen is reached and the window has room for sidebar and list; the pictures are the point.
final class MacGalleryTests: XCTestCase {
    private static let tasks = ["Steuerbescheid morgen prüfen", "Anna wegen Sonntag anrufen", "Rasen mähen"]
    /// Sidebar (from 220 pt) plus a readable list. The full start page with its right column needs
    /// about 1120 pt (220 + 900, `StartPage`, #473); that is judged on the picture, not asserted.
    private static let minimumWidth: CGFloat = 700

    override func setUp() {
        continueAfterFailure = false
    }

    // Launch, window, capture and photo helpers: `MacUITestSupport` (shared with #544).

    /// Start page with three tasks, the Loose ends list and a detail; the window size goes along as text.
    /// #1000: the sidebar lists Loose ends and Completed, and no New.
    @MainActor
    private func photograph(dark: Bool) {
        let label = dark ? "dark" : "light"
        let app = macLaunch(dark: dark)
        let hadWindow = macOpenMainWindowIfNeeded(app)
        XCTAssertTrue(macElement("startCaptureField", in: app).waitForExistence(timeout: 20), "No start page")
        for text in Self.tasks {
            macCapture(text, in: app)
        }
        let window = macMainWindow(of: app)
        let looseEnds = macElement("viewRow_open", in: window)
        XCTAssertTrue(looseEnds.waitForExistence(timeout: 10), "Sidebar shows no Loose ends")
        XCTAssertTrue(macElement("viewRow_done", in: window).exists, "Sidebar shows no Completed")
        XCTAssertFalse(macElement("viewRow_new", in: window).exists, "The sidebar lists no New (#1000)")
        macShot(window, "mac-gallery-\(label)-1-start")

        let size = window.frame.size
        addWindowSizeNote(size, hadWindow: hadWindow, name: "mac-gallery-\(label)-window-size")

        looseEnds.click()
        let row = window.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "taskRow_"))
            .firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Loose ends shows no task")
        macShot(window, "mac-gallery-\(label)-2-list-open")

        row.click()
        XCTAssertTrue(macElement("detailRawTextMarker", in: window).waitForExistence(timeout: 10), "Detail did not open")
        macShot(window, "mac-gallery-\(label)-3-detail")

        // The sidebar's first line leads back to the start page (#583).
        let startRow = macElement("viewRow_start", in: window)
        XCTAssertTrue(startRow.waitForExistence(timeout: 10), "Sidebar shows no Start")
        startRow.click()
        XCTAssertTrue(macElement("startCaptureField", in: window).waitForExistence(timeout: 10), "Start page did not come back")
        macShot(window, "mac-gallery-\(label)-4-start-again")

        // "Completed" by weeks (#646): one task done from its detail, then the list with the week's head and string.
        looseEnds.click()
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Loose ends shows no task for Completed")
        row.click()
        // Complete stands in the detail's bar on the Mac (#831).
        let complete = macElement("detailCompleteButton", in: window)
        XCTAssertTrue(complete.waitForExistence(timeout: 10), "Detail's bar offers no Complete")
        complete.click()
        let doneRow = macElement("viewRow_done", in: window)
        XCTAssertTrue(doneRow.waitForExistence(timeout: 10), "Sidebar shows no Completed")
        // The Done window (#32) takes three seconds; the list fills after it.
        RunLoop.current.run(until: Date().addingTimeInterval(4))
        doneRow.click()
        let doneTask = window.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "taskRow_"))
            .firstMatch
        XCTAssertTrue(doneTask.waitForExistence(timeout: 10), "Completed shows no task")
        macShot(window, "mac-gallery-\(label)-5-completed-weeks")

        // After the pictures, so a narrow window still delivers them.
        XCTAssertGreaterThanOrEqual(size.width, Self.minimumWidth, "Window \(size) too narrow for sidebar and list")
        app.terminate()
    }

    /// Window and screen size as text, with the way the window opened (#593, AC-6).
    @MainActor
    private func addWindowSizeNote(_ size: CGSize, hadWindow: Bool, name: String) {
        let screen = macScreenSize()
        let sizeNote = XCTAttachment(
            string: "\(Int(size.width)) x \(Int(size.height)) pt on screen \(Int(screen.width)) x \(Int(screen.height)) pt; "
                + "window at launch: \(hadWindow ? "yes" : "no, opened from the menu bar")"
        )
        sizeNote.name = name
        sizeNote.lifetime = .keepAlways
        add(sizeNote)
    }

    /// #593 AC-6: which way `photograph` opens the window is up to the CI Mac, so this test forces the
    /// menu bar way in every run. It closes the main window (the app stays, it lives in the menu bar),
    /// opens it again via the symbol and "Open Loose Ends", and checks that it fits the screen.
    @MainActor
    func testWindowFromMenuBarFitsScreen() throws {
        let app = macLaunch(dark: false)
        _ = macOpenMainWindowIfNeeded(app)
        let first = macMainWindow(of: app)
        app.activate()
        app.typeKey("w", modifierFlags: .command)
        let closed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: first)
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 10), .completed, "⌘W did not close the main window")

        XCTAssertFalse(macOpenMainWindowIfNeeded(app), "The window came back without the menu bar")
        let window = macMainWindow(of: app)
        addWindowSizeNote(window.frame.size, hadWindow: false, name: "mac-gallery-menu-bar-window-size")
        macShot(window, "mac-gallery-menu-bar-window")
        app.terminate()
    }

    /// #566 (Henning, 2026-10-19): the top of "Loose ends" on the Mac showed a light box over the list's
    /// column and "Needs a new date" in a style of its own. A task due today at 1:00 has passed (#548),
    /// so the list opens with that section; nine more let it scroll. Photographed at rest and scrolled a
    /// little, because the Mac draws its scroll edge only once content slides under the toolbar.
    @MainActor
    private func photographLooseEnds(dark: Bool) {
        let label = dark ? "dark" : "light"
        let app = macLaunch(dark: dark)
        _ = macOpenMainWindowIfNeeded(app)
        XCTAssertTrue(macElement("startCaptureField", in: app).waitForExistence(timeout: 20), "No start page")
        macCapture("Heute um 1 Uhr Rechnung bezahlen", in: app)
        for text in ["Rasen mähen", "Anna anrufen", "Steuer prüfen", "Fahrrad putzen", "Keller aufräumen",
                     "Brot kaufen", "Zahnarzt anrufen", "Blumen gießen", "Paket abholen",
                     // More than a window full, so the list really scrolls under its head (#566 round 3).
                     "Fenster putzen", "Auto waschen", "Oma schreiben", "Regal bauen", "Kuchen backen",
                     "Lampe tauschen", "Bücher sortieren", "Schuhe putzen"] {
            macCapture(text, in: app)
        }
        let window = macMainWindow(of: app)
        let openRow = macElement("viewRow_open", in: window)
        XCTAssertTrue(openRow.waitForExistence(timeout: 10), "Sidebar shows no Loose ends")
        openRow.click()
        let row = window.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "taskRow_"))
            .firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Loose ends shows no task")
        macShot(window, "mac-gallery-\(label)-4-loose-ends")

        let list = window.scrollViews.containing(.any, identifier: row.identifier).firstMatch
        if list.exists { list.scroll(byDeltaX: 0, deltaY: -60) }
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        macShot(window, "mac-gallery-\(label)-5-loose-ends-scrolled")

        // Henning's screenshot had the sidebar hidden and the list scrolled further (2026-10-19):
        // the light box sat over the list's column up to the toolbar. ⌃⌘S hides the sidebar.
        app.typeKey("s", modifierFlags: [.command, .control])
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        macShot(window, "mac-gallery-\(label)-6-loose-ends-no-sidebar")
        if list.exists { list.scroll(byDeltaX: 0, deltaY: -240) }
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        macShot(window, "mac-gallery-\(label)-7-loose-ends-no-sidebar-scrolled")
        app.terminate()
    }

    /// #574 (Henning, 2026-10-19): "Add to calendar" on the Mac was a column of wide grey buttons with
    /// ticks. A task with a day but no time asks for the timing; photographed as it opens and after
    /// "At a time", the sheet on its own.
    @MainActor
    private func photographCalendarAsk(dark: Bool) {
        let label = dark ? "dark" : "light"
        let app = macLaunch(dark: dark)
        let window = macOpenDetail(of: "Zahnarzt anrufen morgen", in: app)
        let word = macElement("field_calendar", in: window)
        let scroll = window.scrollViews.containing(.any, identifier: "detailRawTextMarker").firstMatch
        for _ in 0..<8 where !(word.exists && word.isHittable) {
            if scroll.exists { scroll.scroll(byDeltaX: 0, deltaY: -200) }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        XCTAssertTrue(word.waitForExistence(timeout: 5), "Detail offers no Calendar")
        word.click()
        let sheet = app.sheets.firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: 10), "Calendar should ask first for a day without a time")
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        macShot(sheet, "mac-gallery-\(label)-8-calendar-ask")

        let timed = sheet.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "At a time")).firstMatch
        XCTAssertTrue(timed.waitForExistence(timeout: 5), "The sheet offers no \"At a time\"")
        timed.click()
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        macShot(sheet, "mac-gallery-\(label)-9-calendar-ask-timed")
        app.terminate()
    }

    /// #637 (Henning, 2026-10-23: one number on every platform): Henning's case from `--ui-testing-leftovers`,
    /// four deadlines passed (one lined up) and one more lined up. "Now" and the sidebar's "Start" both say 5,
    /// the icon's number; the four left ones offer "New date".
    @MainActor
    private func photographStartNumber(dark: Bool) {
        let label = dark ? "dark" : "light"
        let app = macLaunch(dark: dark, extra: ["--ui-testing-leftovers"])
        _ = macOpenMainWindowIfNeeded(app)
        let window = macMainWindow(of: app)
        let number = macElement("nowCount", in: window)
        XCTAssertTrue(number.waitForExistence(timeout: 20), "Now shows no number")
        macShot(window, "mac-gallery-\(label)-10-start-number")
        // A Mac `Text` may report its words as value with an empty label (#479), so both are read.
        XCTAssertTrue(number.label == "5" || (number.value as? String) == "5",
                      "The number over Now is not 5: label \(number.label), value \(String(describing: number.value))")
        let start = macElement("viewRow_start", in: window)
        XCTAssertTrue(start.waitForExistence(timeout: 10), "Sidebar shows no Start")
        let words = start.label + " " + ((start.value as? String) ?? "")
        XCTAssertTrue(words.contains("5"), "Start in the sidebar does not carry the 5: \(words)")
        // The row combines its children (`TaskRow`), so on the Mac the button may only show in the row's
        // words; a separately reachable `newDate_` element counts as well.
        let rows = window.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "startNowRow_")).allElementsBoundByIndex
        let rowWords = rows.map { "\($0.identifier): label \"\($0.label)\", value \"\(($0.value as? String) ?? "")\"" }
        let rowsOffering = rows.filter { $0.label.contains("New date") || (($0.value as? String) ?? "").contains("New date") }.count
        let buttons = window.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "newDate_")).count
        XCTAssertTrue(rowsOffering == 4 || buttons == 4,
                      "The four left tasks do not offer a new date (rows \(rowsOffering), buttons \(buttons)): \(rowWords)")
        app.terminate()
    }

    @MainActor
    func testStartNumberLight() throws {
        photographStartNumber(dark: false)
    }

    @MainActor
    func testStartNumberDark() throws {
        photographStartNumber(dark: true)
    }

    @MainActor
    func testCalendarAskLight() throws {
        photographCalendarAsk(dark: false)
    }

    @MainActor
    func testCalendarAskDark() throws {
        photographCalendarAsk(dark: true)
    }

    /// #1047 AC-1 (Epic #1042 S4), wording from #1045: the start page's "Now" rows (`macNowRow`) can be dragged
    /// with the mouse, the row's click does not swallow the drag and opens no task. `--ui-testing-now-order`
    /// seeds five tasks with the clock of "Now" fixed at 08:00; "Wäsche" (last) dropped on "Anna anrufen"
    /// stands between the anchor "Zahnarzt" (09:30) and Anna. Gesture as in the diagnosis run 47628302367.
    @MainActor
    func testNowRowDraggedWithTheMouse() throws {
        let app = macLaunch(dark: false, extra: ["--ui-testing-now-order"])
        _ = macOpenMainWindowIfNeeded(app)
        let window = macMainWindow(of: app)
        XCTAssertTrue(macElement("nowCount", in: window).waitForExistence(timeout: 20), "Now shows no number")
        let countBefore = macElement("nowCount", in: window).label
        func words(_ row: XCUIElement) -> String { row.label + " " + ((row.value as? String) ?? "") }
        func rows() -> [XCUIElement] {
            window.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier BEGINSWITH %@", "startNowRow_")).allElementsBoundByIndex
                .filter { $0.exists }
                .sorted { $0.frame.minY < $1.frame.minY }
        }
        func order() -> [String] {
            rows().map { row in
                ["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"]
                    .first { words(row).contains($0) } ?? words(row)
            }
        }
        XCTAssertEqual(order(), ["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"], "Before the drag")
        macShot(window, "mac-gallery-now-before-drag")

        let source = rows().first { words($0).contains("Wäsche") }
        let target = rows().first { words($0).contains("Anna anrufen") }
        XCTAssertNotNil(source, "Now shows no Wäsche")
        XCTAssertNotNil(target, "Now shows no Anna anrufen")
        guard let source, let target else { return }
        source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .click(forDuration: 0.5, thenDragTo: target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)),
                   withVelocity: .slow, thenHoldForDuration: 0.5)

        let expected = ["Zahnarzt", "Wäsche", "Anna anrufen", "Telefonat", "Steuerbescheid"]
        macWait(timeout: 5) { order() == expected }
        macShot(window, "mac-gallery-now-dragged")
        XCTAssertFalse(macElement("detailRawTextMarker", in: window).waitForExistence(timeout: 1.5),
                       "The drag opened the task instead")
        XCTAssertTrue(macElement("startCaptureField", in: window).exists, "The start page is gone after the drag")
        XCTAssertEqual(order(), expected, "The dragged row does not stand where it was dropped")
        XCTAssertEqual(order().first, "Zahnarzt", "The anchor left the top")
        XCTAssertEqual(order()[3], "Telefonat", "The anchor Telefonat (14:00) left its place")
        XCTAssertEqual(macElement("nowCount", in: window).label, countBefore, "The number over Now changed")
        app.terminate()
    }

    /// #1053 (Epic #1042): the rows of "Next up" can be dragged with the mouse, up and down, and no drag opens a
    /// task. The seed with `--ui-testing-now-passed` lines up three: Anna anrufen, Wäsche, Blumen gießen.
    @MainActor
    func testNextUpRowDraggedWithTheMouse() throws {
        let app = macLaunch(dark: false, extra: ["--ui-testing-now-order", "--ui-testing-now-passed"])
        _ = macOpenMainWindowIfNeeded(app)
        let window = macMainWindow(of: app)
        let nextUp = macElement("viewRow_next", in: window)
        XCTAssertTrue(nextUp.waitForExistence(timeout: 20), "Sidebar shows no Next up")
        nextUp.click()
        let titles = ["Anna anrufen", "Wäsche", "Blumen gießen"]
        func title(_ row: XCUIElement) -> String {
            let words = row.label + " " + ((row.value as? String) ?? "")
            return titles.first { words.contains($0) } ?? words
        }
        func rows() -> [XCUIElement] {
            window.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier BEGINSWITH %@", "taskRow_")).allElementsBoundByIndex
                .filter { $0.exists }
                .sorted { $0.frame.minY < $1.frame.minY }
        }
        func order() -> [String] { rows().map(title) }
        /// Drops `source` near the upper edge of `target` (it lands before it) or on its lower part (after it). The list
        /// puts the line above a row only in about its top quarter: measured in run 48837135744, 8 of 44 pt before, 11
        /// after. The words begin 11 pt below the row's edge, so "before" aims 7 pt above them.
        func drag(_ source: String, to target: String, after: Bool, expecting expected: [String]) {
            guard let from = rows().first(where: { title($0) == source }),
                  let onto = rows().first(where: { title($0) == target }) else {
                return XCTFail("Next up shows no \(source) or no \(target): \(order())")
            }
            from.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .click(forDuration: 0.5,
                       thenDragTo: onto.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: after ? 0.8 : 0))
                           .withOffset(CGVector(dx: 0, dy: after ? 0 : -7)),
                       withVelocity: .slow, thenHoldForDuration: 0.5)
            macWait(timeout: 5) { order() == expected }
            XCTAssertFalse(macElement("detailRawTextMarker", in: window).waitForExistence(timeout: 1.5),
                           "Dragging \(source) opened the task instead")
            XCTAssertEqual(order(), expected, "\(source) does not stand where it was dropped")
        }

        macWait(timeout: 10) { order() == titles }
        macShot(window, "mac-gallery-next-before-drag")
        XCTAssertEqual(order(), titles, "Before the drag")
        drag("Blumen gießen", to: "Anna anrufen", after: false, expecting: ["Blumen gießen", "Anna anrufen", "Wäsche"])
        macShot(window, "mac-gallery-next-dragged-up")
        drag("Blumen gießen", to: "Wäsche", after: true, expecting: titles)
        let final = ["Wäsche", "Anna anrufen", "Blumen gießen"]
        drag("Anna anrufen", to: "Wäsche", after: true, expecting: final)
        macShot(window, "mac-gallery-next-dragged-down")

        // The order is written, not only shown: another list and back.
        macElement("viewRow_open", in: window).click()
        XCTAssertTrue(macWait(timeout: 10) { rows().count > titles.count }, "Loose ends did not open")
        nextUp.click()
        macWait(timeout: 10) { order() == final }
        XCTAssertEqual(order(), final, "The order did not outlive the change of list")
        app.terminate()
    }

    /// #1067 AC-1 (Epic #1064 S3): in "Loose ends" a row of the block "no date" is dragged with the mouse and stays
    /// where it was dropped; the drag opens no task, and the dated row above the block keeps its place.
    /// `--ui-testing-loose-order` seeds "Steuer abgeben" (dated) above Fenster putzen, Rad flicken, Keller räumen and
    /// Buch zurückgeben. "Buch zurückgeben" dropped above "Rad flicken" (its top quarter means "before it", #1053).
    @MainActor
    func testLooseRowDraggedWithTheMouse() throws {
        let app = macLaunch(dark: false, extra: ["--ui-testing-loose-order"])
        _ = macOpenMainWindowIfNeeded(app)
        let window = macMainWindow(of: app)
        let titles = ["Steuer abgeben", "Fenster putzen", "Rad flicken", "Keller räumen", "Buch zurückgeben"]
        func words(_ row: XCUIElement) -> String { row.label + " " + ((row.value as? String) ?? "") }
        func rows() -> [XCUIElement] {
            window.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier BEGINSWITH %@", "taskRow_")).allElementsBoundByIndex
                .filter { $0.exists }
                .sorted { $0.frame.minY < $1.frame.minY }
        }
        func order() -> [String] { rows().map { row in titles.first { words(row).contains($0) } ?? words(row) } }
        let open = macElement("viewRow_open", in: window)
        XCTAssertTrue(open.waitForExistence(timeout: 20), "Sidebar shows no Loose ends")
        open.click()
        macWait(timeout: 10) { order() == titles }
        XCTAssertEqual(order(), titles, "Before the drag")
        macShot(window, "mac-gallery-1067-loose-before-drag")

        let source = rows().first { words($0).contains("Buch zurückgeben") }
        let target = rows().first { words($0).contains("Rad flicken") }
        XCTAssertNotNil(source, "Loose ends shows no Buch zurückgeben")
        XCTAssertNotNil(target, "Loose ends shows no Rad flicken")
        guard let source, let target else { return }
        source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .click(forDuration: 0.5, thenDragTo: target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0))
                       .withOffset(CGVector(dx: 0, dy: -7)),
                   withVelocity: .slow, thenHoldForDuration: 0.5)

        let expected = ["Steuer abgeben", "Fenster putzen", "Buch zurückgeben", "Rad flicken", "Keller räumen"]
        macWait(timeout: 5) { order() == expected }
        macShot(window, "mac-gallery-1067-loose-dragged")
        XCTAssertFalse(macElement("detailRawTextMarker", in: window).waitForExistence(timeout: 1.5),
                       "The drag opened the task instead")
        XCTAssertEqual(order(), expected, "The dragged row does not stand where it was dropped")

        // Written, not only shown: another list and back.
        macElement("viewRow_next", in: window).click()
        _ = macWait(timeout: 5) { order() != expected }
        open.click()
        macWait(timeout: 10) { order() == expected }
        XCTAssertEqual(order(), expected, "The order did not outlive the change of list")
        app.terminate()
    }

    @MainActor
    func testLooseEndsTopLight() throws {
        photographLooseEnds(dark: false)
    }

    @MainActor
    func testLooseEndsTopDark() throws {
        photographLooseEnds(dark: true)
    }

    @MainActor
    func testGalleryLight() throws {
        photograph(dark: false)
    }

    @MainActor
    func testGalleryDark() throws {
        photograph(dark: true)
    }

    /// #478: the settings window (⌘,) on paper. Asserts every entry is there and the window is 640 pt wide
    /// (the board's width); that it reads as paper with hairlines is judged on the pictures.
    @MainActor
    private func photographSettings(dark: Bool) {
        let label = dark ? "dark" : "light"
        let app = macLaunch(dark: dark)
        _ = macOpenMainWindowIfNeeded(app)
        XCTAssertTrue(macElement("startCaptureField", in: app).waitForExistence(timeout: 20), "No start page")
        app.typeKey(",", modifierFlags: .command)
        let window = app.windows.containing(.any, identifier: "reminderTimePicker").firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 10), "⌘, opened no settings window")
        for id in ["reminderTimePicker", "eveningToggle", "morningToggle", "iCloudSyncRow",
                   "defaultCalendarRow", "fieldsRow", "openAtLoginToggle", "appVersionRow"] {
            XCTAssertTrue(macElement(id, in: window).waitForExistence(timeout: 5), "Settings show no \(id)")
        }
        let size = window.frame.size
        let note = XCTAttachment(string: "\(Int(size.width)) x \(Int(size.height)) pt")
        note.name = "mac-gallery-settings-\(label)-window-size"
        note.lifetime = .keepAlways
        add(note)
        macShot(window, "mac-gallery-settings-\(label)")
        XCTAssertEqual(size.width, 640, accuracy: 2, "Settings window is not 640 pt wide")
        app.terminate()
    }

    @MainActor
    func testSettingsLight() throws {
        photographSettings(dark: false)
    }

    @MainActor
    func testSettingsDark() throws {
        photographSettings(dark: true)
    }

    /// #479: the menu bar panel on paper. Asserts what can be measured: the head with the knot, the resting
    /// hint, a field of at least five lines, and that Cancel, Done and both footer rows lie inside the panel
    /// and can be hit (#400). That it reads as paper without a grey box is judged on the pictures.
    @MainActor
    private func photographPanel(dark: Bool) {
        let label = dark ? "dark" : "light"
        let app = macLaunch(dark: dark)
        guard let panel = openPanel(in: app, label: label) else { return }
        for id in ["capturePanelHeader", "captureRestHint", "captureTextField", "micButton",
                   "captureCancelButton", "captureDoneButton", "menuBarOpenApp", "menuBarQuit"] {
            XCTAssertTrue(macElement(id, in: panel).waitForExistence(timeout: 5), "Panel shows no \(id)")
        }
        macShot(panel, "mac-gallery-panel-\(label)")
        assertPanelFits(panel, label: label)
        app.terminate()
    }

    /// Clicks the menu bar symbol briefly (`shortClick`, #978 S5) and returns the window, popover or group holding
    /// the panel. The footer row is found directly (as `macOpenMainWindowIfNeeded` does); the hierarchy goes along as text.
    /// Without a panel the one retry path decides (#978 S5 v6): a second short click only after a read hold from 0.4 s.
    @MainActor
    private func openPanel(in app: XCUIApplication, label: String) -> XCUIElement? {
        let statusItem = app.statusItems.firstMatch
        XCTAssertTrue(statusItem.waitForExistence(timeout: 20), "No menu bar symbol")
        let before = MacPanelHold.round(of: statusItem)
        _ = shortClick(statusItem)
        var appeared = app.buttons["menuBarOpenApp"].waitForExistence(timeout: 10)
        var hold = "not read (panel open)"
        if !appeared {
            let outcome = retryAfterLongHold(statusItem, after: before)
            hold = outcome.hold.text
            if let second = outcome.second {
                let note = XCTAttachment(string: "\(second.line)\nclick: \(String(format: "%.3f", second.at.timeIntervalSince1970))\n")
                note.name = "mac-gallery-panel-\(label)-retry"
                note.lifetime = .keepAlways
                add(note)
                appeared = app.buttons["menuBarOpenApp"].waitForExistence(timeout: 10)
            }
        }
        XCTAssertTrue(appeared, "The symbol opened no panel (hold \(hold))")
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = "mac-gallery-panel-\(label)-hierarchy"
        tree.lifetime = .keepAlways
        add(tree)
        let holders = [app.windows, app.popovers, app.groups]
            .map { $0.containing(.any, identifier: "menuBarOpenApp").firstMatch }
        guard let panel = holders.first(where: { $0.exists }) else {
            XCTFail("No window, popover or group holds the panel")
            return nil
        }
        return panel
    }

    /// Five lines of the panel's 22 pt serif field, as the CI Mac measures them at the least (#596).
    private static let fiveLinesHeight: CGFloat = 105

    /// #400, AC-6/AC-7: Cancel, Done and both footer rows can be hit inside the panel, the field keeps
    /// its five lines; the panel's size goes along as text so the states can be compared.
    @MainActor
    private func assertPanelFits(_ panel: XCUIElement, label: String) {
        let frame = panel.frame
        for id in ["captureCancelButton", "captureDoneButton", "menuBarOpenApp", "menuBarQuit"] {
            let element = macElement(id, in: panel)
            XCTAssertTrue(element.isHittable, "\(id) cannot be hit")
            XCTAssertTrue(frame.contains(element.frame), "\(id) lies outside the panel: \(element.frame) in \(frame)")
        }
        // The product promises five lines (`lineLimit(5...10)`, 22 pt serif), not a point value: the CI Mac
        // measures those five lines at 107 pt in one run and 110 pt in the next, also after a 5 s wait
        // (runs 39486128730 and 39509147972, #596). Five lines are at least 105 pt; four would be under 90.
        let field = macElement("captureTextField", in: panel)
        macWait(timeout: 5) { field.frame.height >= Self.fiveLinesHeight }
        XCTAssertGreaterThanOrEqual(field.frame.height, Self.fiveLinesHeight, "Field is lower than five lines")
        let note = XCTAttachment(string: "\(Int(frame.width)) x \(Int(frame.height)) pt")
        note.name = "mac-gallery-panel-\(label)-size"
        note.lifetime = .keepAlways
        add(note)
    }

    @MainActor
    func testPanelLight() throws {
        photographPanel(dark: false)
    }

    @MainActor
    func testPanelDark() throws {
        photographPanel(dark: true)
    }

    /// #479 AC-6: the wave and the diagnosis line push nothing out; compare the sizes with `light`.
    @MainActor
    private func photographPanelState(_ argument: String, label: String, shows id: String) {
        let app = macLaunch(dark: false, extra: [argument])
        guard let panel = openPanel(in: app, label: label) else { return }
        XCTAssertTrue(macElement(id, in: panel).waitForExistence(timeout: 5), "Panel shows no \(id) under \(argument)")
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        macShot(panel, "mac-gallery-panel-\(label)")
        assertPanelFits(panel, label: label)
        app.terminate()
    }

    @MainActor
    func testPanelListening() throws {
        photographPanelState("--ui-testing-speech-listening", label: "listening", shows: "listeningHint")
    }

    @MainActor
    func testPanelDiagnosis() throws {
        photographPanelState("--ui-testing-speech-diagnosis", label: "diagnosis", shows: "speechDiagnosisLabel")
    }

    /// #479 AC-9, AC-12: in German the panel reads "Neue Aufgabe", "Abbrechen", "Fertig"; typed text turns
    /// Done on, and Return saves and closes the panel. The task then shows in Loose ends (#1000: no New).
    @MainActor
    func testPanelTypedGerman() throws {
        let app = macLaunch(dark: false, locale: "de_DE")
        guard let panel = openPanel(in: app, label: "typed-de") else { return }
        let hint = macElement("captureRestHint", in: panel)
        XCTAssertTrue(hint.waitForExistence(timeout: 5), "Panel shows no resting hint")
        macShot(panel, "mac-gallery-panel-de")
        // A Mac `Text` reports its words as value with an empty label (run 39407681767: hint and head are
        // static texts with only a value; buttons carry a label, the field only a placeholder value).
        XCTAssertEqual(hint.value as? String, "Sprich los oder tippe. Return speichert.", "Resting hint is not in German")
        XCTAssertEqual(macElement("capturePanelHeader", in: panel).value as? String, "Neue Aufgabe", "Head is not in German")
        let field = macElement("captureTextField", in: panel)
        field.click()
        field.typeText("Müll rausbringen")
        let done = macElement("captureDoneButton", in: panel)
        let enabled = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: done)
        XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 5), .completed, "Done is not on after typing")
        XCTAssertTrue(done.isHittable, "Done cannot be hit after typing")
        for (id, text) in [("captureDoneButton", "Fertig"), ("captureCancelButton", "Abbrechen"),
                           ("menuBarOpenApp", "Loose Ends öffnen"), ("menuBarQuit", "Loose Ends beenden")] {
            XCTAssertEqual(macElement(id, in: panel).label, text, "\(id) is not in German")
        }
        macShot(panel, "mac-gallery-panel-typed-de")
        assertPanelFits(panel, label: "typed-de")

        // The panel's field is vertical: Return arrives as a newline, which `submitOnReturn` saves.
        field.typeText("\n")
        // Closing the panel takes its window away, so its elements leave the tree.
        let closed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.buttons["menuBarOpenApp"])
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 10), .completed, "Return did not close the panel")
        _ = macOpenMainWindowIfNeeded(app)
        let window = macMainWindow(of: app)
        let looseEnds = macElement("viewRow_open", in: window)
        XCTAssertTrue(looseEnds.waitForExistence(timeout: 10), "Sidebar shows no Loose ends")
        // With the panel gone no window may be key; activate, so the first click selects Loose ends.
        app.activate()
        looseEnds.click()
        let row = window.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "taskRow_")).firstMatch
        if !row.waitForExistence(timeout: 5) { looseEnds.click() }
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Loose ends shows no task after Return")
        // Only once Loose ends shows rows, so the start page's recent list cannot answer. Label or value as in
        // `MacDetailClickTests.shows`: a combined row may keep its words as value.
        let saved = window.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", "Müll rausbringen", "Müll rausbringen"))
            .firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 10), "Loose ends shows no \"Müll rausbringen\" after Return")
        macShot(window, "mac-gallery-panel-de-saved-in-loose-ends")
        app.terminate()
    }

    // MARK: - #862: the symbol opens the panel with one click after it closed

    /// #862 AC-1: Return saves and closes the panel; the next single click on the symbol opens it again.
    /// Before the fix the panel closed its window only, and the first click after that showed nothing.
    @MainActor
    func testMenuBarReopensAfterReturnWithOneClick() throws {
        let app = macLaunch(dark: false)
        guard let panel = openPanel(in: app, label: "reopen-return") else { return }
        let field = macElement("captureTextField", in: panel)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Panel shows no field")
        field.click()
        field.typeText("Blumen gießen")
        field.typeText("\n")
        let closed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.buttons["menuBarOpenApp"])
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 10), .completed, "Return did not close the panel")
        assertSymbolOpensPanelWithOneClick(app, label: "reopen-return")
        app.terminate()
    }

    /// #862 AC-2: "Open Loose Ends" closes the panel and opens the main window; once that window is closed
    /// with ⌘W, a single click on the symbol opens the panel again.
    /// #978: the panel must still stand 3 s after it opened, and the check is hard, like the Return arm. Since S5 the
    /// symbol is clicked briefly (`shortClick`), as a person does.
    @MainActor
    func testMenuBarReopensAfterOpenAppWithOneClick() throws {
        let app = macLaunch(dark: false)
        guard openPanel(in: app, label: "reopen-open-app") != nil else { return }
        app.buttons["menuBarOpenApp"].click()
        let window = macMainWindow(of: app)
        app.activate()
        app.typeKey("w", modifierFlags: .command)
        let closed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: window)
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 10), .completed, "⌘W did not close the main window")
        assertSymbolOpensPanelWithOneClick(app, label: "reopen-open-app")
        app.terminate()
    }

    /// #978 Schnitt 2, control arm: the same way as `testMenuBarReopensAfterReturnWithOneClick`, but the symbol
    /// is clicked by mouse CGEvents on the middle of its frame instead of `statusItem.click()`. A failure rate
    /// like the user arms points at app or system, rate zero at the test tool's click synthesis. Diagnosis only:
    /// runs only with `LE_PANEL_CONTROL_ARM` set (the repeat workflow), never in the required job.
    @MainActor
    func testMenuBarReopensAfterReturnWithControlClick() throws {
        guard ProcessInfo.processInfo.environment["LE_PANEL_CONTROL_ARM"] != nil else {
            throw XCTSkip("#978 control arm runs only with LE_PANEL_CONTROL_ARM (mac-panel-repeat.yml)")
        }
        let app = macLaunch(dark: false)
        guard let panel = openPanel(in: app, label: "reopen-return-control") else { return }
        let field = macElement("captureTextField", in: panel)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Panel shows no field")
        field.click()
        field.typeText("Blumen gießen")
        field.typeText("\n")
        let closed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.buttons["menuBarOpenApp"])
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 10), .completed, "Return did not close the panel")
        assertSymbolOpensPanelWithOneClick(app, label: "reopen-return-control", click: Self.coordinateClick)
        app.terminate()
    }

    /// #978 Schnitt 3 v4, hold probe: does the panel close when the mouse is held too long on the symbol? Per run one
    /// click held 1.0 s and one held 0.1 s, each from the state of the Return arm (fresh launch, panel opened, Return
    /// saved and closed it), on the middle of the symbol via `click(forDuration:thenDragTo:)` onto the same coordinate.
    /// The panel's state is read 3 s after the click. A measurement, not a guard: the result goes into the attachment,
    /// never into the test's outcome. Runs only with `LE_PANEL_HOLD_PROBE` set (mac-panel-repeat.yml, `halteprobe`).
    @MainActor
    func testHoldDurationProbe() throws {
        guard ProcessInfo.processInfo.environment["LE_PANEL_HOLD_PROBE"] != nil else {
            throw XCTSkip("#978 hold probe runs only with LE_PANEL_HOLD_PROBE (mac-panel-repeat.yml)")
        }
        for (n, d) in [1.0, 0.1].enumerated() {
            holdClick(seconds: d, index: n)
        }
    }

    /// One click of the hold probe: the Return arm's start state, a click held `seconds` on the symbol's middle, the
    /// state 3 s later, and the attachment `mac-gallery-hold-<d>-<n>-click` with d, result and the monitor's hold.
    @MainActor
    private func holdClick(seconds: TimeInterval, index: Int) {
        let label = "hold-\(String(format: "%.1f", seconds))-\(index)"
        let app = macLaunch(dark: false)
        guard let panel = openPanel(in: app, label: label) else { return }
        let field = macElement("captureTextField", in: panel)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Panel shows no field")
        field.click()
        field.typeText("Blumen gießen")
        field.typeText("\n")
        let closed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.buttons["menuBarOpenApp"])
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 10), .completed, "Return did not close the panel")
        let statusItem = app.statusItems.firstMatch
        XCTAssertTrue(statusItem.waitForExistence(timeout: 10), "No menu bar symbol")
        let middle = statusItem.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let monitor = HoldMonitor()
        let before = MacPanelHold.round(of: statusItem)
        let clickedAt = Date()
        middle.click(forDuration: seconds, thenDragTo: middle)
        RunLoop.current.run(until: Date().addingTimeInterval(3))
        let open = app.buttons["menuBarOpenApp"].exists
        let hold = monitor.stop()
        let read = MacPanelHold.read(statusItem, after: before)
        let note = XCTAttachment(string: [
            "click: \(String(format: "%.3f", clickedAt.timeIntervalSince1970)) (seconds since 1970)",
            "d: \(String(format: "%.1f", seconds))",
            "result: \(open ? "open" : "closed")",
            hold.map { "monitor hold: \(String(format: "%.3f", $0))" } ?? "monitor saw nothing",
            "read hold: \(read.text)"
        ].joined(separator: "\n") + "\n")
        note.name = "mac-gallery-hold-\(String(format: "%.1f", seconds))-\(index)-click"
        note.lifetime = .keepAlways
        add(note)
        app.terminate()
    }

    /// Global monitor in the test runner for the hold probe: the first mouse down after the start and the first mouse up
    /// after it; `stop()` removes the monitor and returns up − down in seconds (event timestamps), nil if it saw nothing.
    /// Whether the runner sees these events at all is open (#978 S3 v4); the attachment says so.
    @MainActor
    private final class HoldMonitor {
        private var token: Any?
        private var down: TimeInterval?
        private var up: TimeInterval?

        init() {
            token = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { [weak self] event in
                let type = event.type
                let stamp = event.timestamp
                MainActor.assumeIsolated { self?.note(type, at: stamp) }
            }
        }

        private func note(_ type: NSEvent.EventType, at stamp: TimeInterval) {
            if type == .leftMouseDown, down == nil {
                down = stamp
            } else if type == .leftMouseUp, down != nil, up == nil {
                up = stamp
            }
        }

        func stop() -> TimeInterval? {
            if let token { NSEvent.removeMonitor(token) }
            token = nil
            guard let down, let up else { return nil }
            return up - down
        }
    }

    /// Mouse down and up as CGEvents on the middle of the element's frame (screen points, top left origin,
    /// as CGEvent takes them). Without the right to post events it falls back to `XCUICoordinate.click()`,
    /// which uses the same synthesis as `click()`; `how` says so, so the finding can name it.
    @MainActor
    private static func coordinateClick(_ element: XCUIElement) -> String {
        let frame = element.frame
        let point = CGPoint(x: frame.midX, y: frame.midY)
        guard CGPreflightPostEventAccess(),
              let down = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point,
                                 mouseButton: .left),
              let up = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: point,
                               mouseButton: .left) else {
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
            return "control: XCUICoordinate click, no right to post events"
        }
        down.post(tap: .cghidEventTap)
        Thread.sleep(forTimeInterval: 0.05)
        up.post(tap: .cghidEventTap)
        return "control: CGEvent at \(Int(point.x)),\(Int(point.y))"
    }

    /// #978 S5: a click like a person's: 0.1 s on the middle of the element, dragged onto the same coordinate, so the
    /// mouse goes up where it went down. `click()` held the symbol 0.7 to 0.9 s under load, and letting go after so long
    /// closes the panel like a system menu (hold probe v4, run 45602877961). Exactly one click; a retry is decided only
    /// by `retryAfterLongHold`.
    @MainActor
    private func shortClick(_ element: XCUIElement) -> String {
        let middle = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        middle.click(forDuration: 0.1, thenDragTo: middle)
        return "user: short click 0.1 s"
    }

    /// Hold from which a failed short click counts as the test tool's stretched click, not the app's (#978 S5 v6):
    /// panels that closed were held 0.616 to 0.93 s from `key`, short clicks that held stayed at 0.147 s at most.
    private static let retryHold: TimeInterval = 0.4

    /// A second short click and the line its attachment carries.
    private struct SecondClick {
        let at: Date
        let how: String
        let line: String
    }

    /// The one retry path (#978 S5 v6), shared by `openPanel` and `assertSymbolOpensPanelWithOneClick`: reads the failed
    /// click's hold from the status item's value (round `before`, read before the click), and only for read seconds from `retryHold` on clicks once more, briefly.
    /// Short, unknown or below the threshold: no second click, the caller stays hard red with the reading.
    @MainActor
    private func retryAfterLongHold(_ statusItem: XCUIElement,
                                    after before: Int) -> (hold: MacPanelHold.Reading, second: SecondClick?) {
        let hold = MacPanelHold.read(statusItem, after: before)
        guard case .seconds(let held) = hold, held >= Self.retryHold else { return (hold, nil) }
        let at = Date()
        let how = shortClick(statusItem)
        return (hold, SecondClick(at: at, how: how, line: "retry: hold \(String(format: "%.3f", held)) s"))
    }

    /// Clicks the symbol and expects the panel within 10 s and still there 3 s later. A failed user click goes through
    /// `retryAfterLongHold` (at most one second click, only after a read hold from 0.4 s); every other failure is hard.
    /// Each click leaves an attachment with its time, way, read hold and the hierarchy, so a red run in CI can be read.
    /// Without `click` the symbol is clicked like a user does (`shortClick`, #978 S5); the control arm passes its own
    /// click and is never retried.
    @MainActor
    private func assertSymbolOpensPanelWithOneClick(_ app: XCUIApplication, label: String,
                                                    click: (@MainActor (XCUIElement) -> String)? = nil) {
        let statusItem = app.statusItems.firstMatch
        XCTAssertTrue(statusItem.waitForExistence(timeout: 10), "No menu bar symbol")
        func watch(_ clickedAt: Date) -> (appeared: Bool, opened: Bool, duration: TimeInterval, after: TimeInterval) {
            let duration = Date().timeIntervalSince(clickedAt)
            let appeared = app.buttons["menuBarOpenApp"].waitForExistence(timeout: 10)
            var stayed = false
            if appeared {
                RunLoop.current.run(until: Date().addingTimeInterval(3))
                stayed = app.buttons["menuBarOpenApp"].exists
            }
            return (appeared, appeared && stayed, duration, Date().timeIntervalSince(clickedAt))
        }
        func attach(_ clickedAt: Date, how: String, attempt: String, hold: String,
                    seen: (appeared: Bool, opened: Bool, duration: TimeInterval, after: TimeInterval)) {
            let note = XCTAttachment(string: """
                click: \(String(format: "%.3f", clickedAt.timeIntervalSince1970)) (seconds since 1970)
                how: \(how)
                \(attempt)
                hold: \(hold)
                \(app.debugDescription)
                click duration: \(String(format: "%.3f", seen.duration)) s
                after: \(String(format: "%.2f", seen.after)) s, panel \(seen.opened ? "open" : "not open")
                """)
            note.name = "mac-gallery-\(label)-click"
            note.lifetime = .keepAlways
            add(note)
        }
        let before = MacPanelHold.round(of: statusItem)
        let clickedAt = Date()
        let how: String
        if let click { how = click(statusItem) } else { how = shortClick(statusItem) }
        var seen = watch(clickedAt)
        var hold = seen.opened ? "not read (panel open)" : "not read (control click)"
        var second: SecondClick?
        if !seen.opened, click == nil {
            let outcome = retryAfterLongHold(statusItem, after: before)
            hold = outcome.hold.text
            second = outcome.second
        }
        attach(clickedAt, how: how, attempt: "first click", hold: hold, seen: seen)
        if let second {
            seen = watch(second.at)
            attach(second.at, how: second.how, attempt: second.line, hold: "not read (second click)", seen: seen)
        }
        let opened = seen.opened
        XCTAssertTrue(opened, seen.appeared
                      ? "The panel closed again within 3 s (\(label), hold \(hold))"
                      : "One click on the symbol opened no panel (\(label), hold \(hold))")
    }
}
#endif
