import XCTest

/// The detail as the approved draft shows it (#538, Henning 2026-10-18), run with the standard switches
/// (`--ui-testing-fields-standard`), not with everything on as the other smoke tests do. Before this
/// change the detail showed nine sections, seven of them empty with a head and a button each; now a
/// new task shows only its title and one line of words, and a section comes with its word.
final class FieldsSmokeTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-fields-standard"] + LaunchLanguage.arguments
        app.launch()
        return app
    }

    @MainActor
    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Captures `text`, opens it from "Loose ends" (#1000: no "New" any more) and returns once the detail stands.
    @MainActor
    private func captureAndOpenDetail(_ text: String, in app: XCUIApplication) {
        let captureButton = app.buttons["captureButton"]
        XCTAssertTrue(captureButton.waitForExistence(timeout: 10))
        captureButton.tap()
        let field = element("captureTextField", in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(text)
        app.buttons["captureDoneButton"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        openLooseEnds(in: app)
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'taskRow_'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "Captured task should appear in Loose ends")
        row.tap()
        XCTAssertTrue(element("detailTitleField", in: app).waitForExistence(timeout: 5), "Detail should open")
    }

    /// Opens "Loose ends" from the start page; it stands low in the index.
    @MainActor
    private func openLooseEnds(in app: XCUIApplication) {
        let looseEnds = element("viewRow_open", in: app)
        for _ in 0..<3 where !looseEnds.waitForExistence(timeout: 2) { app.swipeUp() }
        XCTAssertTrue(looseEnds.waitForExistence(timeout: 5), "Start screen shows no Loose ends")
        looseEnds.tap()
    }

    @MainActor
    private func backToStart(in app: XCUIApplication) {
        let gear = app.buttons["settingsButton"]
        for _ in 0..<4 where !(gear.exists && gear.isHittable) {
            let back = app.navigationBars.buttons.firstMatch
            guard back.waitForExistence(timeout: 5) else { break }
            back.tap()
            _ = gear.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(gear.waitForExistence(timeout: 5), "Should be back at the start screen")
    }

    @MainActor
    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Draft "Morgen": a new task without a date offers Note, Attachment · Due · Duration · Tags and
    /// nothing else; no empty section stands on the page; the word opens the section.
    @MainActor
    func testNewTaskShowsOnlyTheStandardWordsAndNoEmptySection() throws {
        let app = launch()
        captureAndOpenDetail("Reher ansprechen wegen Roberts Nachricht", in: app)

        let line = element("wordLine", in: app)
        XCTAssertTrue(line.waitForExistence(timeout: 5), "The detail should offer its empty fields as one line of words")
        for word in ["field_notes", "field_attachments", "field_dueDate", "field_duration", "field_contexts"] {
            XCTAssertTrue(element(word, in: app).waitForExistence(timeout: 3), "The standard should offer \(word)")
        }
        // Off in the standard: not offered. Waiting for a date: not offered without one.
        for word in ["field_importance", "field_urgency", "field_energy", "field_project", "field_subtasks",
                     "field_waitingOn", "field_place", "field_repeatRule", "field_calendar"] {
            XCTAssertFalse(element(word, in: app).exists, "\(word) should not be offered on a new task with the standard")
        }
        // No empty section with its own head and button any more.
        for control in ["noteField", "editNoteButton", "addFileButton", "addPhotoButton", "showInCalendarToggle",
                        "addPlaceButton", "subtaskTextField", "chooseBlockerButton", "waitingOnHeader"] {
            XCTAssertFalse(element(control, in: app).exists, "An empty \(control) should not stand on the page")
        }
        shot(app, "538-1-new-task-standard-words")

        // The word opens the section ready for input; the word leaves the line.
        element("field_notes", in: app).tap()
        let note = element("noteField", in: app)
        XCTAssertTrue(note.waitForExistence(timeout: 5), "Tapping + Note should open the note field")
        XCTAssertFalse(element("field_notes", in: app).exists, "An opened section leaves the word line")
        note.typeText("Robert wartet auf Antwort")
        element("detailTitleField", in: app).tap()
        XCTAssertTrue(element("noteText", in: app).waitForExistence(timeout: 5), "Leaving the field should show the note as text")
        shot(app, "538-2-note-opened-from-the-word")
    }

    /// Draft rule 4: with a date, Calendar joins the When line; Repeat only once it is switched on.
    @MainActor
    func testCalendarWaitsForADate() throws {
        let app = launch()
        let captured = Date()
        captureAndOpenDetail("Steuerbescheid morgen prüfen", in: app)

        XCTAssertTrue(element("field_calendar", in: app).waitForExistence(timeout: 5), "A dated task should offer Calendar")
        let dueRow = element("field_dueDate", in: app)
        XCTAssertTrue(dueRow.waitForExistence(timeout: 5), "The set date stands as a line")
        let label = dueRow.label
        XCTAssertTrue(label.contains(Self.dueWord(capturedOn: captured, readAt: Date())), "Row label was \(label)")
        XCTAssertFalse(element("field_repeatRule", in: app).exists, "Repeat is off in the standard")
        XCTAssertFalse(element("showInCalendarToggle", in: app).exists, "The calendar section waits for its word")
        shot(app, "538-3-dated-task-offers-calendar")
    }

    /// Draft rule 7: Settings › Fields, one switch per field; switching Projects on offers the word in
    /// the detail and the group on the start page, which the standard leaves out.
    @MainActor
    func testFieldsSettingSwitchesWordAndStartPageGroup() throws {
        let app = launch()
        XCTAssertTrue(app.buttons["settingsButton"].waitForExistence(timeout: 10))
        XCTAssertFalse(element("projectsToggle", in: app).exists, "With Projects off the start page has no Projects group")
        XCTAssertTrue(element("contextsToggle", in: app).waitForExistence(timeout: 5), "Tags are on in the standard")

        app.buttons["settingsButton"].tap()
        let fieldsRow = element("fieldsRow", in: app)
        for _ in 0..<4 where !(fieldsRow.exists && fieldsRow.isHittable) { app.swipeUp() }
        XCTAssertTrue(fieldsRow.waitForExistence(timeout: 5), "Settings should offer Fields")
        fieldsRow.tap()
        XCTAssertTrue(element("fieldSettings", in: app).waitForExistence(timeout: 5), "The Fields page should open")
        shot(app, "538-4-fields-page")
        let projects = app.switches["fieldSwitch_project"]
        for _ in 0..<4 where !(projects.exists && projects.isHittable) { app.swipeUp() }
        XCTAssertTrue(projects.waitForExistence(timeout: 5), "The page should hold a switch for Projects")
        XCTAssertEqual(projects.value as? String, "0", "Projects are off in the standard")
        projects.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(projects.value as? String, "1")
        XCTAssertFalse(app.switches["fieldSwitch_dueDate"].exists, "Due is fixed and has no switch")

        app.navigationBars.buttons.firstMatch.tap()
        let done = app.buttons["settingsDoneButton"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        XCTAssertTrue(element("projectsToggle", in: app).waitForExistence(timeout: 5),
                      "With Projects on the start page shows the Projects group")

        captureAndOpenDetail("Keller entrümpeln", in: app)
        XCTAssertTrue(element("field_project", in: app).waitForExistence(timeout: 5), "The detail should now offer + Project")
        XCTAssertFalse(element("field_importance", in: app).exists, "The other switches stay off")
        shot(app, "538-5-project-offered-after-switch")
    }

    /// #1015 (draft A): switched-off contents entries stand under "N more" at the end of the contents; a tap
    /// brings them to their place, a second tap hides them again; after a restart the contents is folded.
    /// The two seeded series give Old and Repeating a task; Completed stands always.
    @MainActor
    func testHiddenContentsEntriesStandUnderMore() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-old-series",
                               "--ui-testing-index-hidden", "old,repeating,done"] + LaunchLanguage.arguments
        app.launch()
        XCTAssertTrue(app.buttons["settingsButton"].waitForExistence(timeout: 10))
        let more = element("indexMore", in: app)
        for _ in 0..<4 where !(more.exists && more.isHittable) { app.swipeUp() }
        XCTAssertTrue(more.waitForExistence(timeout: 5), "Hidden entries put the more line under the contents")
        XCTAssertTrue(more.label.contains("3"), "Three entries are hidden: \(more.label)")
        XCTAssertFalse(element("viewRow_old", in: app).exists, "Old is hidden")
        XCTAssertFalse(element("viewRow_repeating", in: app).exists, "Repeating is hidden")
        XCTAssertFalse(element("viewRow_done", in: app).exists, "Completed is hidden")
        XCTAssertTrue(element("viewRow_next", in: app).exists, "Next up stays")
        shot(app, "1015-1-folded")

        more.tap()
        XCTAssertTrue(element("viewRow_old", in: app).waitForExistence(timeout: 5), "Old comes out")
        XCTAssertTrue(element("viewRow_repeating", in: app).exists, "Repeating comes out")
        XCTAssertTrue(element("viewRow_done", in: app).exists, "Completed comes out")
        XCTAssertFalse(more.label.contains("3"), "Expanded the line says Show less: \(more.label)")
        shot(app, "1015-2-expanded")

        more.tap()
        XCTAssertTrue(element("viewRow_old", in: app).waitForNonExistence(timeout: 5), "A second tap hides them again")
        XCTAssertTrue(more.label.contains("3"))

        // The folding is not kept: a new launch starts folded.
        more.tap()
        XCTAssertTrue(element("viewRow_old", in: app).waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["settingsButton"].waitForExistence(timeout: 10))
        for _ in 0..<4 where !(more.exists && more.isHittable) { app.swipeUp() }
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        XCTAssertTrue(more.label.contains("3"), "After a restart the contents is folded again")
        XCTAssertFalse(element("viewRow_old", in: app).exists)
    }

    /// #1015 AC-9: the folding is not kept across a change of page either: unfolded, open a list and
    /// come back, the contents stands folded again.
    @MainActor
    func testContentsFoldsAgainAfterOpeningAList() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-old-series",
                               "--ui-testing-index-hidden", "old,repeating,done"] + LaunchLanguage.arguments
        app.launch()
        XCTAssertTrue(app.buttons["settingsButton"].waitForExistence(timeout: 10))
        let more = element("indexMore", in: app)
        for _ in 0..<4 where !(more.exists && more.isHittable) { app.swipeUp() }
        XCTAssertTrue(more.waitForExistence(timeout: 5), "Hidden entries put the more line under the contents")
        more.tap()
        XCTAssertTrue(element("viewRow_old", in: app).waitForExistence(timeout: 5), "Old comes out")

        let next = element("viewRow_next", in: app)
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        next.tap()
        backToStart(in: app)

        for _ in 0..<4 where !(more.exists && more.isHittable) { app.swipeUp() }
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        XCTAssertTrue(more.label.contains("3"), "After a change of page the contents is folded again: \(more.label)")
        XCTAssertFalse(element("viewRow_old", in: app).exists, "Old is hidden again")
        shot(app, "1015-3-folded-after-page")
    }

    /// #1015 AC-1, AC-2, AC-4, AC-6: without a choice nothing is hidden and no more line stands; Settings › Fields
    /// holds eleven contents switches, Projects locked while its field is off; switching Completed off puts
    /// it under "1 more".
    @MainActor
    func testContentsSwitchesInFieldSettings() throws {
        let app = launch()
        XCTAssertTrue(app.buttons["settingsButton"].waitForExistence(timeout: 10))
        XCTAssertFalse(element("indexMore", in: app).exists, "Nothing hidden: no more line")

        app.buttons["settingsButton"].tap()
        let fieldsRow = element("fieldsRow", in: app)
        for _ in 0..<4 where !(fieldsRow.exists && fieldsRow.isHittable) { app.swipeUp() }
        fieldsRow.tap()
        XCTAssertTrue(element("fieldSettings", in: app).waitForExistence(timeout: 5), "The Fields page should open")
        let entries = ["next", "due", "quick", "old", "waiting", "repeating", "parked", "tags", "projects", "open", "done"]
        for entry in entries {
            let toggle = app.switches["indexSwitch_\(entry)"]
            for _ in 0..<6 where !(toggle.exists && toggle.isHittable) { app.swipeUp() }
            XCTAssertTrue(toggle.waitForExistence(timeout: 3), "A contents switch for \(entry)")
        }
        XCTAssertFalse(app.switches["indexSwitch_start"].exists, "Start has no switch")
        XCTAssertFalse(app.switches["indexSwitch_projects"].isEnabled, "Projects is locked while its field is off")
        XCTAssertTrue(app.switches["indexSwitch_tags"].isEnabled, "Tags is on in the standard")
        shot(app, "1015-3-contents-switches")

        let done = app.switches["indexSwitch_done"]
        XCTAssertEqual(done.value as? String, "1")
        done.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(done.value as? String, "0")

        app.navigationBars.buttons.firstMatch.tap()
        let close = app.buttons["settingsDoneButton"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        close.tap()
        let more = element("indexMore", in: app)
        for _ in 0..<4 where !(more.exists && more.isHittable) { app.swipeUp() }
        XCTAssertTrue(more.waitForExistence(timeout: 5), "Completed off puts the more line under the contents")
        XCTAssertTrue(more.label.contains("1"))
        XCTAssertFalse(element("viewRow_done", in: app).exists)
    }

    /// #344: "Important" and "Urgent" in the list row are signs without words; the detail repeats each
    /// sign behind the value of its register line. The words are sorted in by rules at capture.
    /// The duration is read from "20 Minuten" by the rule (#673). Project does not become a register line here
    /// (projects are off in the standard); its sign is covered in FieldGlyphTests.
    @MainActor
    func testSignsStandInTheRowAndBehindTheValuesInTheDetail() throws {
        let app = launch()
        captureAndOpenDetail("Wichtig dringend Steuerbescheid morgen 20 Minuten prüfen", in: app)

        for field in ["importance", "urgency", "dueDate", "duration"] {
            let row = element("field_\(field)", in: app)
            XCTAssertTrue(row.waitForExistence(timeout: 5), "The detail should hold field_\(field)")
            XCTAssertTrue(element("fieldGlyph_\(field)", in: app).exists, "fieldGlyph_\(field) should stand in the line")
        }
        XCTAssertTrue(element("field_importance", in: app).label.contains("Importance"),
                      "The line keeps its name for VoiceOver, was \(element("field_importance", in: app).label)")
        shot(app, "344-1-detail-signs")

        backToStart(in: app)
        openLooseEnds(in: app)
        let importance = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'importanceMarker_'")).firstMatch
        let urgency = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'urgencyMarker_'")).firstMatch
        XCTAssertTrue(importance.waitForExistence(timeout: 5), "A high importance shows its sign in the row")
        XCTAssertTrue(urgency.exists, "A high urgency shows its sign in the row")
        XCTAssertEqual(importance.label, "Important")
        XCTAssertEqual(urgency.label, "Urgent")
        shot(app, "344-2-row-signs")
    }

    /// #344 UI test C (AC-4, AC-5): below High the row shows no sign, the detail still shows the ladder.
    /// The rules only ever set High (`ImportanceUrgencyRule`), so the task is captured as High/High and
    /// lowered in the register lines' editors to Medium, then Low, and its urgency to Low.
    @MainActor
    func testLowAndMediumShowNoSignInTheRowButTheLadderInTheDetail() throws {
        let app = launch()
        captureAndOpenDetail("Wichtig dringend Steuerbescheid prüfen", in: app)

        let importanceRow = element("field_importance", in: app)
        XCTAssertTrue(importanceRow.waitForExistence(timeout: 5), "The detail should hold field_importance")
        choose("Medium", in: importanceRow, app: app)
        XCTAssertTrue(element("fieldGlyph_importance", in: app).exists, "Medium keeps its sign behind the value")
        shot(app, "344-3-detail-importance-medium")

        choose("Low", in: importanceRow, app: app)
        XCTAssertTrue(element("fieldGlyph_importance", in: app).exists, "Low keeps its sign behind the value")
        let urgencyRow = element("field_urgency", in: app)
        XCTAssertTrue(urgencyRow.waitForExistence(timeout: 5), "The detail should hold field_urgency")
        choose("Low", in: urgencyRow, app: app)
        XCTAssertTrue(element("fieldGlyph_urgency", in: app).exists, "Urgency keeps its sign behind the value")
        shot(app, "344-4-detail-importance-low")

        backToStart(in: app)
        openLooseEnds(in: app)
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'taskRow_'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "The task should stand in Loose ends")
        let importance = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'importanceMarker_'")).firstMatch
        let urgency = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'urgencyMarker_'")).firstMatch
        XCTAssertFalse(importance.exists, "A low importance shows no sign in the row")
        XCTAssertFalse(urgency.exists, "A low urgency shows no sign in the row")
        shot(app, "344-5-row-without-signs")
    }

    /// Opens the editor of a register line, picks `level` and waits until the line says it.
    @MainActor
    private func choose(_ level: String, in line: XCUIElement, app: XCUIApplication) {
        line.tap()
        let option = app.buttons["levelOption_\(level.lowercased())"]
        XCTAssertTrue(option.waitForExistence(timeout: 5), "The editor should offer \(level)")
        option.tap()
        // A single choice closes the editor by itself (#482); its going tells a lost tap from a late label (#972).
        XCTAssertTrue(option.waitForNonExistence(timeout: Self.lineBudget), "Editor did not close after tapping \(level)")
        let wait = waitUntil({ line.label }, says: level)
        XCTAssertTrue(wait.met, "Line label was \(wait.label)")
    }

    /// How long a register line may take to say its new value (#972: one query on a loaded CI simulator took 4.2 s).
    static let lineBudget: TimeInterval = 15

    /// Reads the label until it contains `text`, pausing 0.25 s between reads, until `budget` has passed; then reads
    /// exactly once more and decides on that read (#972: one read may stall past the deadline). Returns the last label.
    private func waitUntil(
        _ read: () -> String,
        says text: String,
        budget: TimeInterval = FieldsSmokeTests.lineBudget,
        now: () -> TimeInterval = { Date().timeIntervalSinceReferenceDate },
        pause: (TimeInterval) -> Void = { Thread.sleep(forTimeInterval: $0) }
    ) -> (met: Bool, label: String) {
        let deadline = now() + budget
        while now() < deadline {
            let label = read()
            if label.contains(text) { return (true, label) }
            pause(0.25)
        }
        let label = read()
        return (label.contains(text), label)
    }

    /// The word the due line shows for "morgen" captured at `capturedOn` and read at `readAt` (#972: a run across
    /// midnight read the right "Today").
    static func dueWord(capturedOn: Date, readAt: Date, calendar: Calendar = .current) -> String {
        calendar.startOfDay(for: readAt) != calendar.startOfDay(for: capturedOn) ? "Today" : "Tomorrow"
    }

    /// #972, the CI failure without the app: the first read of the line's label takes 4.2 s and still finds the
    /// old value, the next one the chosen value. The wait has to outlast that one slow query.
    func testLineWaitOutlastsOneSlowQuery() {
        let line = SlowLine([(4.2, "Urgency, High"), (0.3, "Urgency, Low")])
        let wait = waitUntil(line.read, says: "Low", budget: 5, now: line.now, pause: line.pause)
        XCTAssertTrue(wait.met, "One slow query must not use up the budget")
    }

    /// #972, run 45341924477: the first read takes 14 s against the 15 s budget and already shows the value.
    func testFourteenSecondReadWithinTheBudgetCompletes() {
        let line = SlowLine([(14, "Urgency, Low")])
        let wait = waitUntil(line.read, says: "Low", budget: 15, now: line.now, pause: line.pause)
        XCTAssertTrue(wait.met)
        XCTAssertEqual(line.reads, 1, "The value was there, no second read needed")
    }

    /// #972, run 45341924477: the only read inside the budget stalls past the deadline and fails; the read after
    /// the deadline finds the chosen value, as the failure message's own read did ("Urgency, Low").
    func testReadAfterTheDeadlineCounts() {
        let line = SlowLine([(16, "Urgency, High"), (0.2, "Urgency, Low")])
        let wait = waitUntil(line.read, says: "Low", budget: 15, now: line.now, pause: line.pause)
        XCTAssertTrue(wait.met, "The read after the deadline shows Low")
        XCTAssertEqual(wait.label, "Urgency, Low")
        XCTAssertEqual(line.reads, 2, "Exactly one read after the deadline")
    }

    /// A line that keeps its old value still fails: no false green, exactly one read after the deadline.
    func testStuckLineFailsAfterOneFinalRead() {
        let line = SlowLine([(1, "Urgency, High")])
        let wait = waitUntil(line.read, says: "Low", budget: 15, now: line.now, pause: line.pause)
        XCTAssertFalse(wait.met, "A line stuck on High must fail")
        XCTAssertEqual(wait.label, "Urgency, High")
        XCTAssertGreaterThanOrEqual(line.now(), 15, "It waited the whole budget")
        XCTAssertEqual(line.readsAfter(15), 1, "Exactly one read starts after the deadline")
    }

    /// #972: captured at 23:59:58, read at 00:00:04, "morgen" is today by the time the row is read.
    func testDueWordFollowsMidnight() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let before = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-20T23:59:58Z"))
        let after = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-21T00:00:04Z"))
        XCTAssertEqual(Self.dueWord(capturedOn: before, readAt: after, calendar: calendar), "Today")
        XCTAssertEqual(Self.dueWord(capturedOn: before, readAt: before, calendar: calendar), "Tomorrow")
    }
}

/// Stands in for a register line on a loaded CI simulator (#972, runs 44814947423 and 45341924477): each read takes
/// its own time on an injected clock and returns its own label; the last entry repeats. Nothing really sleeps.
private final class SlowLine {
    private let script: [(seconds: TimeInterval, label: String)]
    private var clock: TimeInterval = 0
    private var starts: [TimeInterval] = []

    init(_ script: [(TimeInterval, String)]) {
        self.script = script.map { (seconds: $0.0, label: $0.1) }
    }

    var reads: Int { starts.count }

    func readsAfter(_ deadline: TimeInterval) -> Int { starts.filter { $0 >= deadline }.count }

    func now() -> TimeInterval { clock }

    func pause(_ seconds: TimeInterval) { clock += seconds }

    func read() -> String {
        let step = script[min(starts.count, script.count - 1)]
        starts.append(clock)
        clock += step.seconds
        return step.label
    }
}
