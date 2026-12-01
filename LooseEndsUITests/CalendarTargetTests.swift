import XCTest

/// "Show in calendar" on the real path (#203): the calendar bridge runs (`--ui-testing-calendar`),
/// so switching it on asks for access, creates the "Loose Ends" calendar and shows it as the target;
/// picking another calendar for the task replaces it (#203 Teil C).
/// The store stays in memory (`--ui-testing`); only the simulator's calendar is touched.
final class CalendarTargetTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testSwitchOnShowsTargetCalendar() throws {
        // XCTest's own handling taps the cancel button of a system prompt in the way of a gesture,
        // which turned access off on CI (#203). This one allows it instead.
        addUIInterruptionMonitor(withDescription: "Calendar access") { alert in
            for label in ["Allow Full Access", "Vollen Zugriff erlauben"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-calendar", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let capture = app.buttons["captureButton"]
        XCTAssertTrue(capture.waitForExistence(timeout: 10))
        capture.tap()
        let field = app.descendants(matching: .any).matching(identifier: "captureTextField").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Zahnarzt morgen um 14 Uhr")
        app.buttons["captureDoneButton"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))

        // #1000: no "New" any more; the task stands in "Loose ends", low in the index.
        let looseEnds = app.descendants(matching: .any).matching(identifier: "viewRow_open").firstMatch
        for _ in 0..<3 where !looseEnds.waitForExistence(timeout: 2) { app.swipeUp() }
        XCTAssertTrue(looseEnds.waitForExistence(timeout: 5))
        looseEnds.tap()
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'taskRow_'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()

        // "+ Calendar" in the word line switches on (#538); the switch itself shows once it is on.
        let word = app.descendants(matching: .any).matching(identifier: "field_calendar").firstMatch
        scrollUntilVisible(word, named: "field_calendar", in: app, firstWait: 3)
        XCTAssertTrue(word.waitForExistence(timeout: 5), "Detail should offer Calendar")
        word.tap()

        // A time without a duration asks for the duration first (#203, Teil B).
        let duration = app.descendants(matching: .any).matching(identifier: "calendarAskDuration").firstMatch
        if duration.waitForExistence(timeout: 5) {
            chooseHour(from: duration, in: app)
            app.buttons["calendarAskConfirm"].tap()
        }

        let target = app.descendants(matching: .any).matching(identifier: "calendarTargetRow").firstMatch
        allowCalendarAccessIfAsked()

        scrollUntilVisible(target, named: "calendarTargetRow", in: app, firstWait: 10)
        XCTAssertTrue(target.waitForExistence(timeout: 5), "The detail should name the calendar the event goes to")
        let initial = waitForName("Loose Ends", in: target)
        XCTAssertTrue(initial.met, "Target calendar label was \(initial.last)")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "detail-target-calendar"
        shot.lifetime = .keepAlways
        add(shot)

        // The task picks its own calendar (#203 Teil C): the row opens the list, another calendar
        // replaces "Loose Ends" in the row.
        target.tap()
        let picks = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'calendarPick_' AND NOT identifier ENDSWITH 'Loose Ends'"))
        let other = picks.firstMatch
        XCTAssertTrue(other.waitForExistence(timeout: 5), "The picker should list a calendar besides Loose Ends")
        let otherName = String(other.identifier.dropFirst("calendarPick_".count))
        let picker = XCTAttachment(screenshot: app.screenshot())
        picker.name = "calendar-picker"
        picker.lifetime = .keepAlways
        add(picker)
        other.tap()

        XCTAssertTrue(target.waitForExistence(timeout: 5))
        let moved = waitForName(otherName, in: target)
        XCTAssertTrue(moved.met, "Target calendar should be \(otherName), label was \(moved.last)")
        let chosen = XCTAttachment(screenshot: app.screenshot())
        chosen.name = "detail-chosen-calendar"
        chosen.lifetime = .keepAlways
        add(chosen)
    }

    /// The settings name where new appointments go (#203 Teil C2). Without calendar access the row
    /// shows the default and explains why it cannot be changed; opening the settings never asks.
    @MainActor
    func testSettingsShowDefaultCalendarRow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let gear = app.buttons["settingsButton"]
        XCTAssertTrue(gear.waitForExistence(timeout: 10))
        gear.tap()
        let row = app.descendants(matching: .any).matching(identifier: "defaultCalendarRow").firstMatch
        scrollUntilVisible(row, named: "defaultCalendarRow", in: app, firstWait: 5)
        let shown = waitForName("Loose Ends", in: row, after: Self.defaultCaption)
        XCTAssertTrue(shown.met, "Row label was \(shown.last)")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "settings-default-calendar"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// The real path of #203 Teil C2: access is granted on a first task, the settings pick another
    /// calendar as this device's default, a second task switched on lands there, the first one stays
    /// in "Loose Ends" (AC-1, AC-2, AC-3, AC-4). No clean-up: every launch under `--ui-testing` starts with the
    /// default empty (#882).
    @MainActor
    func testDefaultCalendarIsStampedOnSwitchOn() throws {
        addUIInterruptionMonitor(withDescription: "Calendar access") { alert in
            for label in ["Allow Full Access", "Vollen Zugriff erlauben"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-calendar", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        // 1. A first task switched on: access granted, the calendar list is filled.
        let first = switchOnNewTask("Zahnarzt morgen um 14 Uhr", titled: "Zahnarzt", in: app)
        let firstTarget = waitForName("Loose Ends", in: first)
        XCTAssertTrue(firstTarget.met, "First task's calendar was \(firstTarget.last)")
        backToStart(in: app)

        // 2. The settings pick another calendar as this device's default.
        let otherName = pickDefault(in: app) { picks in
            picks.matching(NSPredicate(format: "NOT identifier ENDSWITH 'Loose Ends'")).firstMatch
        }
        let settingsShot = XCTAttachment(screenshot: app.screenshot())
        settingsShot.name = "settings-default-chosen"
        settingsShot.lifetime = .keepAlways
        add(settingsShot)
        app.buttons["settingsDoneButton"].tap()

        // 3. A second task switched on goes to the default, not to "Loose Ends".
        let second = switchOnNewTask("Steuer morgen um 16 Uhr", titled: "Steuer", in: app)
        let stamped = waitForName(otherName, in: second)
        XCTAssertTrue(stamped.met, "Second task's calendar should be \(otherName), was \(stamped.last)")
        let secondShot = XCTAttachment(screenshot: app.screenshot())
        secondShot.name = "detail-default-stamped"
        secondShot.lifetime = .keepAlways
        add(secondShot)

        // 4. The first task stays where it was (AC-4).
        app.navigationBars.buttons.firstMatch.tap()
        let firstRow = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'taskRow_' AND label CONTAINS 'Zahnarzt'")).firstMatch
        XCTAssertTrue(firstRow.waitForExistence(timeout: 5), "The first task should still be listed")
        firstRow.tap()
        let firstAgain = app.descendants(matching: .any).matching(identifier: "calendarTargetRow").firstMatch
        scrollUntilVisible(firstAgain, named: "calendarTargetRow", in: app, firstWait: 5)
        XCTAssertTrue(firstAgain.waitForExistence(timeout: 5))
        let stays = waitForName("Loose Ends", in: firstAgain)
        XCTAssertTrue(stays.met, "First task moved to \(stays.last)")
        let firstShot = XCTAttachment(screenshot: app.screenshot())
        firstShot.name = "detail-first-stays"
        firstShot.lifetime = .keepAlways
        add(firstShot)
    }

    /// #882, the cascade of run 45086485011: a test that picks another default and then fails never resets it, and
    /// the default lived on in the simulator into the next launch. Every launch under `--ui-testing` starts with the
    /// default empty, so the settings name "Loose Ends" again after a relaunch (AC-4).
    @MainActor
    func testDefaultIsEmptyAfterRelaunch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-calendar", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        _ = switchOnNewTask("Zahnarzt morgen um 14 Uhr", titled: "Zahnarzt", in: app)
        backToStart(in: app)
        let otherName = pickDefault(in: app) { picks in
            picks.matching(NSPredicate(format: "NOT identifier ENDSWITH 'Loose Ends'")).firstMatch
        }
        app.buttons["settingsDoneButton"].tap()

        app.terminate()
        app.launch()
        let gear = app.buttons["settingsButton"]
        XCTAssertTrue(gear.waitForExistence(timeout: 10))
        gear.tap()
        let row = app.descendants(matching: .any).matching(identifier: "defaultCalendarRow").firstMatch
        scrollUntilVisible(row, named: "defaultCalendarRow", in: app, firstWait: 5)
        let shown = waitForName("Loose Ends", in: row, after: Self.defaultCaption)
        XCTAssertTrue(shown.met,
                      "After a relaunch the default should be empty again, not \(otherName); row label was \(shown.last)")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "settings-default-after-relaunch"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// #1022, CI run 44076601507: one failed sync hid the "Calendar" row until some later save happened to
    /// sync again. With `--ui-testing-calendar-fail-once` the first commit that writes an event fails, and
    /// nothing is saved afterwards: the row has to come back by itself (AC-2), name "Loose Ends" and stand
    /// once, with one "Loose Ends" calendar in the picker (AC-6). That it comes back at all shows the hook
    /// fails only once per process (AC-7). The short failure state before the retry is not asked for: on a
    /// busy simulator that would be a race.
    @MainActor
    func testRowRecoversAfterFailedSync() throws {
        addUIInterruptionMonitor(withDescription: "Calendar access") { alert in
            for label in ["Allow Full Access", "Vollen Zugriff erlauben"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-calendar", "--ui-testing-calendar-fail-once",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let capture = app.buttons["captureButton"]
        XCTAssertTrue(capture.waitForExistence(timeout: 10))
        capture.tap()
        let field = app.descendants(matching: .any).matching(identifier: "captureTextField").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Zahnarzt morgen um 14 Uhr")
        app.buttons["captureDoneButton"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))

        let looseEnds = app.descendants(matching: .any).matching(identifier: "viewRow_open").firstMatch
        for _ in 0..<3 where !looseEnds.waitForExistence(timeout: 2) { app.swipeUp() }
        XCTAssertTrue(looseEnds.waitForExistence(timeout: 5))
        looseEnds.tap()
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'taskRow_' AND label CONTAINS 'Zahnarzt'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()

        let word = app.descendants(matching: .any).matching(identifier: "field_calendar").firstMatch
        scrollUntilVisible(word, named: "field_calendar", in: app, firstWait: 3)
        XCTAssertTrue(word.waitForExistence(timeout: 5), "Detail should offer Calendar")
        word.tap()
        let duration = app.descendants(matching: .any).matching(identifier: "calendarAskDuration").firstMatch
        if duration.waitForExistence(timeout: 5) {
            chooseHour(from: duration, in: app)
            app.buttons["calendarAskConfirm"].tap()
        }
        allowCalendarAccessIfAsked()

        // The switch-on save starts the sync that fails (0.5 s debounce); the retries come after 2 s and
        // 10 s. Nothing in this test saves again, so only a retry can bring the row back.
        Thread.sleep(forTimeInterval: 15)
        let targets = app.descendants(matching: .any).matching(identifier: "calendarTargetRow")
        let target = targets.firstMatch
        let failed = XCTAttachment(screenshot: app.screenshot())
        failed.name = "detail-after-failed-sync"
        failed.lifetime = .keepAlways
        add(failed)
        scrollUntilVisible(target, named: "calendarTargetRow", in: app, firstWait: 10)
        XCTAssertTrue(target.waitForExistence(timeout: 5), "The calendar row should come back after a failed sync")
        let named = waitForName("Loose Ends", in: target)
        XCTAssertTrue(named.met, "Recovered row named \(named.last)")
        XCTAssertEqual(targets.count, 1, "Exactly one calendar row")
        let recovered = XCTAttachment(screenshot: app.screenshot())
        recovered.name = "detail-recovered-calendar"
        recovered.lifetime = .keepAlways
        add(recovered)

        // No second "Loose Ends" calendar from the retry (AC-6).
        target.tap()
        let own = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'calendarPick_' AND identifier ENDSWITH 'Loose Ends'"))
        XCTAssertTrue(own.firstMatch.waitForExistence(timeout: 5), "The picker should list Loose Ends")
        XCTAssertEqual(own.count, 1, "Exactly one Loose Ends calendar")
    }

    /// Captures `text`, opens it from "Loose ends", switches on "Show in calendar" and returns the target row.
    @MainActor
    private func switchOnNewTask(_ text: String, titled title: String, in app: XCUIApplication) -> XCUIElement {
        let capture = app.buttons["captureButton"]
        XCTAssertTrue(capture.waitForExistence(timeout: 10))
        capture.tap()
        let field = app.descendants(matching: .any).matching(identifier: "captureTextField").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(text)
        app.buttons["captureDoneButton"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))

        // #1000: no "New" any more; the task stands in "Loose ends", low in the index.
        let looseEnds = app.descendants(matching: .any).matching(identifier: "viewRow_open").firstMatch
        for _ in 0..<3 where !looseEnds.waitForExistence(timeout: 2) { app.swipeUp() }
        XCTAssertTrue(looseEnds.waitForExistence(timeout: 5))
        looseEnds.tap()
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'taskRow_' AND label CONTAINS %@", title)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "Loose ends should list the task \(title)")
        row.tap()

        let word = app.descendants(matching: .any).matching(identifier: "field_calendar").firstMatch
        scrollUntilVisible(word, named: "field_calendar", in: app, firstWait: 3)
        XCTAssertTrue(word.waitForExistence(timeout: 5), "Detail should offer Calendar")
        word.tap()

        let duration = app.descendants(matching: .any).matching(identifier: "calendarAskDuration").firstMatch
        if duration.waitForExistence(timeout: 5) {
            chooseHour(from: duration, in: app)
            app.buttons["calendarAskConfirm"].tap()
        }
        let target = app.descendants(matching: .any).matching(identifier: "calendarTargetRow").firstMatch
        allowCalendarAccessIfAsked()
        scrollUntilVisible(target, named: "calendarTargetRow", in: app, firstWait: 10)
        XCTAssertTrue(target.waitForExistence(timeout: 5), "The detail should name the calendar the event goes to")
        return target
    }

    /// Back through the navigation until the gear of the start screen shows.
    @MainActor
    private func backToStart(in app: XCUIApplication) {
        let gear = app.buttons["settingsButton"]
        for _ in 0..<4 where !gear.isHittable {
            let back = app.navigationBars.buttons.firstMatch
            guard back.waitForExistence(timeout: 5) else { break }
            back.tap()
            _ = gear.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(gear.waitForExistence(timeout: 5) && gear.isHittable, "Should be back at the start screen")
    }

    /// Opens the settings, taps the default row, picks the calendar `choose` returns and checks that
    /// the row names it. Leaves the settings open; returns the picked name.
    @MainActor
    private func pickDefault(in app: XCUIApplication, choose: (XCUIElementQuery) -> XCUIElement) -> String {
        app.buttons["settingsButton"].tap()
        let row = app.descendants(matching: .any).matching(identifier: "defaultCalendarRow").firstMatch
        // Since the "Claude" group (#615) the row sits below the sheet's first screen.
        scrollUntilVisible(row, named: "defaultCalendarRow", in: app, firstWait: 5)
        // The row stays disabled until the first sync has read the calendars (#882).
        let enabled = waitUntil(read: { row.isEnabled }, satisfies: { $0 }, budget: 10)
        XCTAssertTrue(enabled.met, "The default row should be enabled once the calendars are read")
        row.tap()
        let picks = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'calendarPick_'"))
        let pick = choose(picks)
        let listed = waitUntil(read: { pick.exists }, satisfies: { $0 }, budget: 5)
        XCTAssertTrue(listed.met, "The picker should list the calendar to choose")
        let name = String(pick.identifier.dropFirst("calendarPick_".count))
        pick.tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        let shown = waitForName(name, in: row, after: Self.defaultCaption)
        XCTAssertTrue(shown.met, "The default row should name \(name), label was \(shown.last)")
        return name
    }

    /// The settings row's own caption before the calendar name.
    private static let defaultCaption = "New events in, "

    /// Reads `element`'s label until the name after `caption` is `name` (#882: a read may stall, and
    /// `label CONTAINS "Calendar"` was always true). Hands back the last label for the message.
    @MainActor
    private func waitForName(_ name: String, in element: XCUIElement, after caption: String = "Calendar, ",
                             budget: TimeInterval = 10) -> (met: Bool, last: String) {
        waitUntil(read: { element.label }, satisfies: { calendarName(in: $0, after: caption) == name }, budget: budget)
    }

    @MainActor
    /// The duration is a pop-up menu (#574): open it, then pick "1 h".
    private func chooseHour(from duration: XCUIElement, in app: XCUIApplication) {
        duration.tap()
        let hour = app.buttons["1 h"].firstMatch
        XCTAssertTrue(hour.waitForExistence(timeout: 5), "The duration menu should offer 1 h")
        hour.tap()
    }

    /// The system asks once per install, in the simulator's own language. CI and `sim.sh boot` grant access
    /// in advance with `simctl privacy grant` (`scripts/sim_prepare.sh`, #578), so no prompt should come. The
    /// 3 s search for the prompt stays as a fallback only: under iOS 27 the interruption handler does not see
    /// SpringBoard alerts reliably (https://developer.apple.com/forums/thread/737880).
    private func allowCalendarAccessIfAsked() {
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        guard alert.waitForExistence(timeout: 3) else { return }
        for label in ["Allow Full Access", "Vollen Zugriff erlauben"] where alert.buttons[label].exists {
            alert.buttons[label].tap()
            return
        }
    }

    /// A row below the screen edge is only created once the list scrolls; one swipe sometimes did not
    /// move the list (#305). Up to five slow swipes on the list, each followed by a short look.
    @MainActor
    private func scrollUntilVisible(_ element: XCUIElement, named name: String, in app: XCUIApplication,
                                    firstWait: TimeInterval, file: StaticString = #filePath, line: UInt = #line) {
        if element.waitForExistence(timeout: firstWait) { return }
        let list = app.collectionViews.firstMatch
        for _ in 0..<5 {
            list.swipeUp(velocity: .slow)
            if element.waitForExistence(timeout: 1) { return }
        }
        XCTFail("\(name) nach 5 Wischversuchen nicht erzeugt", file: file, line: line)
    }
}
