import XCTest

/// Das Knäuel and the beads (#643, #645): one task marked from the menu (for an undated task the detail's "…"
/// since #1066) stands under the date; a second one asks first; completing it takes the row away. A counting
/// task shows the bead and, once completed, the week's string; the sixth mark is not offered. Runs against the
/// in-memory store (`--ui-testing`), where every field is on.
final class DriveSmokeTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(language: String = "en", locale: String = "en_US") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launch()
        return app
    }

    @MainActor
    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @MainActor
    private func elements(prefix: String, in app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
    }

    @MainActor
    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// The beads close the start page under the contents (#677): scroll down until `id` stands there.
    @MainActor
    private func scrolledTo(_ id: String, in app: XCUIApplication) -> XCUIElement {
        let target = element(id, in: app)
        for _ in 0..<6 {
            if target.waitForExistence(timeout: 2), target.isHittable { break }
            app.swipeUp()
        }
        return target
    }

    /// Captures one task; it stands in "Loose ends" at once (#1000).
    @MainActor
    private func capture(_ text: String, in app: XCUIApplication) {
        let captureButton = app.buttons["captureButton"]
        XCTAssertTrue(captureButton.waitForExistence(timeout: 10), "No capture button")
        captureButton.tap()
        let field = element("captureTextField", in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Capture sheet did not open")
        field.tap()
        field.typeText(text)
        app.buttons["captureDoneButton"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), "Capture sheet did not close")
    }

    /// Holds the row in the open list whose title contains `title` until the menu shows `menuID`. A slow
    /// runner can miss the first press (#114), so it tries longer presses.
    @MainActor
    @discardableResult
    private func holdRow(titled title: String, until menuID: String, in app: XCUIApplication) -> XCUIElement {
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "taskRow_", title))
            .firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "The list shows no row for \(title)")
        let entry = element(menuID, in: app)
        for duration in [1.2, 2.0, 3.0] where !entry.exists {
            row.press(forDuration: duration)
            _ = entry.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(entry.exists, "The long-press menu of \(title) shows no \(menuID)")
        return entry
    }

    /// The row in the open list whose title contains `title`.
    @MainActor
    private func row(titled title: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "taskRow_", title))
            .firstMatch
    }

    /// Picks `menuID` for the undated task `title` in "Loose ends". #1066: such a row has no long-press menu on
    /// iPhone and iPad (a long press lifts it to drag), so the way is the detail's "…" menu, the same entries.
    /// `stay` leaves the detail open for a question or a second entry; else it goes back to the list, unless the
    /// entry left the detail itself (Complete).
    @MainActor
    private func pick(_ menuID: String, for title: String, in app: XCUIApplication, stay: Bool = false) {
        let detail = DetailMenu(app: app)
        detail.choose(menuID, on: row(titled: title, in: app))
        if !stay, menuID != "menuDone" { detail.leave() }
    }

    /// Opens "Loose ends" from the start page (#1000: "New" is gone); it stands low in the index.
    @MainActor
    private func openLooseEnds(in app: XCUIApplication) {
        let looseEnds = element("viewRow_open", in: app)
        for _ in 0..<3 where !looseEnds.waitForExistence(timeout: 2) { app.swipeUp() }
        XCTAssertTrue(looseEnds.waitForExistence(timeout: 5), "Start screen shows no Loose ends")
        looseEnds.tap()
    }

    @MainActor
    private func back(in app: XCUIApplication) {
        let back = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5), "No back button")
        back.tap()
    }

    /// Set from the menu, the task stands first under "Now" and counts there, without a date (#703); a
    /// second one asks and takes the mark; swipe right completes it and the row goes.
    @MainActor
    func testKnaeuelUnderNowCountsMovesWithAQuestionAndGoesWhenDone() throws {
        let app = launch()
        capture("Steuerberater anrufen", in: app)
        capture("Hecke schneiden", in: app)

        openLooseEnds(in: app)
        pick("menuKnaeuel", for: "Steuerberater", in: app)
        back(in: app)

        let rows = elements(prefix: "knaeuelRow_", in: app)
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5), "The Tangle does not stand under Now")
        XCTAssertTrue(element("knaeuelHead", in: app).exists, "The Tangle's row should stand as its head (#644)")
        XCTAssertTrue(rows.firstMatch.label.contains("Steuerberater"), "Wrong task as the Tangle: \(rows.firstMatch.label)")
        // No date, not lined up: it still counts, and the number over "Now" is the rows (#703).
        let number = element("nowCount", in: app)
        XCTAssertTrue(number.waitForExistence(timeout: 5), "Now shows no number")
        XCTAssertEqual(number.label, "1", "The Tangle should count in Now")
        XCTAssertGreaterThan(rows.firstMatch.frame.minY, number.frame.minY, "The Tangle should stand under the number over Now")
        shot(app, "703-knaeuel-unter-jetzt")
        XCTAssertEqual(rows.count, 1)
        XCTAssertFalse(app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "nowRow_", "Steuerberater"))
            .firstMatch.exists, "Now must not show the Tangle again")

        // The second task asks first and then takes the mark.
        openLooseEnds(in: app)
        pick("menuKnaeuel", for: "Hecke", in: app, stay: true)
        let move = element("confirmKnaeuelMove", in: app)
        XCTAssertTrue(move.waitForExistence(timeout: 5), "No question before the Tangle moves")
        move.tap()
        DetailMenu(app: app).leave()
        back(in: app)
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5), "No Tangle under Now after the move")
        XCTAssertTrue(rows.firstMatch.label.contains("Hecke"), "The Tangle did not move: \(rows.firstMatch.label)")
        XCTAssertEqual(rows.count, 1)

        // Swipe right completes it; after the Done window the row is gone.
        rows.firstMatch.swipeRight()
        let complete = app.buttons["Complete"]
        XCTAssertTrue(complete.waitForExistence(timeout: 5), "Swipe right offers no Complete")
        complete.tap()
        XCTAssertTrue(rows.firstMatch.waitForNonExistence(timeout: 10), "The completed Tangle still stands under Now")
        // The moment (#644) keeps the head for 1.1 s, then the knot's date line stands alone.
        XCTAssertTrue(element("knaeuelHead", in: app).waitForNonExistence(timeout: 10), "The head should go after the moment")
        XCTAssertTrue(element("startHeader", in: app).exists)
        XCTAssertEqual(number.label, "0", "The completed Tangle should leave the number over Now")
    }

    /// "Für die Perlen" (#647, #655): written in Settings › Fields, the sentence stands on the start page
    /// under the string, once the string has a bead; a tap on it opens the field there.
    @MainActor
    func testRewardWrittenInSettingsShowsOnTheStartPage() throws {
        let app = launch()
        // One bead first: without it the sentence stays in Settings (Henning, build 110).
        capture("Apfel kaufen", in: app)
        openLooseEnds(in: app)
        pick("menuCounts", for: "Apfel", in: app, stay: true)
        DetailMenu(app: app).entry("menuDone").tap()
        back(in: app)
        XCTAssertTrue(scrolledTo("weekString", in: app).exists, "No string with the bead")

        XCTAssertTrue(app.buttons["settingsButton"].waitForExistence(timeout: 10))
        app.buttons["settingsButton"].tap()
        let fieldsRow = element("fieldsRow", in: app)
        for _ in 0..<4 where !(fieldsRow.exists && fieldsRow.isHittable) { app.swipeUp() }
        XCTAssertTrue(fieldsRow.waitForExistence(timeout: 5), "Settings should offer Fields")
        fieldsRow.tap()
        let field = element("rewardField", in: app)
        for _ in 0..<6 where !(field.exists && field.isHittable) { app.swipeUp() }
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Fields should hold the Dafür field under Counts")
        field.tap()
        field.typeText("Samstag Kino\n")

        app.navigationBars.buttons.firstMatch.tap()
        let done = app.buttons["settingsDoneButton"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        let line = scrolledTo("rewardLine", in: app)
        XCTAssertTrue(line.waitForExistence(timeout: 5), "The start page should show the sentence under the string")
        XCTAssertTrue(line.label.contains("Samstag Kino"), "Wrong sentence: \(line.label)")
        line.tap()
        XCTAssertTrue(element("rewardField", in: app).waitForExistence(timeout: 5), "A tap should put the cursor into the sentence")
    }

    /// "Counts" from the menu shows the bead in the row, for as many tasks as you like (#818: no limit);
    /// completing a counting task puts its bead on the week's string under "Now".
    @MainActor
    func testCountsShowsTheBeadAndTheWeekString() throws {
        let app = launch()
        let titles = ["Apfel", "Birne", "Kirsche", "Dattel", "Erdbeere", "Feige"]
        for title in titles {
            capture("\(title) kaufen", in: app)
        }
        openLooseEnds(in: app)
        for title in titles.prefix(5) {
            pick("menuCounts", for: title, in: app)
            XCTAssertTrue(elements(prefix: "countsMarker_", in: app).firstMatch.waitForExistence(timeout: 5), "No bead in the row of \(title)")
        }
        XCTAssertEqual(elements(prefix: "countsMarker_", in: app).count, 5)

        // The sixth takes a bead like the first.
        pick("menuCounts", for: "Feige", in: app)
        XCTAssertEqual(elements(prefix: "countsMarker_", in: app).count, 6)

        // Complete a counting task from the menu: the bead appears on the week's string.
        pick("menuDone", for: "Apfel", in: app)
        back(in: app)
        let string = scrolledTo("weekString", in: app)
        XCTAssertTrue(string.exists, "No week string at the end of the start page")
        XCTAssertTrue(string.label.hasPrefix("1 of 5"), "Wrong beads: \(string.label)")
    }

    /// The change list names the bead mark in the user's language (#342): on a German device it reads
    /// "Perle sammeln", not the English key. The task carries a rule-set date, so the list is offered.
    @MainActor
    func testChangeListNamesTheBeadMarkInGerman() throws {
        let app = launch(language: "de", locale: "de_DE")
        capture("Steuerberater anrufen morgen", in: app)
        openLooseEnds(in: app)
        holdRow(titled: "Steuerberater", until: "menuCounts", in: app).tap()
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "taskRow_", "Steuerberater"))
            .firstMatch
        row.tap()
        // "Steuerberater" sets the importance by rule (#864): one more row, the button lies below the fold.
        let show = scrolledTo("revisionsButton", in: app)
        XCTAssertTrue(show.exists, "The detail offers no change list")
        show.tap()
        XCTAssertTrue(app.staticTexts["Perle sammeln"].waitForExistence(timeout: 5), "The change list does not say \"Perle sammeln\"")
        XCTAssertFalse(app.staticTexts["Counts"].exists, "The English key shows on a German device")
        shot(app, "342-aenderungsliste-perle-sammeln")
    }
}
