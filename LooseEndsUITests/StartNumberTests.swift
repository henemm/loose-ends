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

    /// Hold a row long, then drag it onto another row and drop it there (`onMove`, no edit mode).
    @MainActor
    private func drag(_ title: String, onto target: String, in app: XCUIApplication) {
        let source = row(title, in: app)
        let destination = row(target, in: app)
        source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 1.5, thenDragTo: destination.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)),
                   withVelocity: .slow, thenHoldForDuration: 0.5)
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
    }

    /// AC-3: a row with a time (anchor) does not move when dragged.
    @MainActor
    func testAnchorDoesNotMove() throws {
        let app = launchNowOrder()

        drag("Zahnarzt", onto: "Steuerbescheid", in: app)

        assertOrder(["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"], in: app, "Anchor dragged")
        attachScreenshot(of: app, named: "now-anchor-stays")
    }

    /// AC-10: holding a row without moving still opens its menu.
    @MainActor
    func testLongPressWithoutMovingOpensTheMenu() throws {
        let app = launchNowOrder()

        row("Anna anrufen", in: app).press(forDuration: 1.5)

        XCTAssertTrue(app.buttons["menuDone"].waitForExistence(timeout: 5), "The menu did not open on a long press")
        attachScreenshot(of: app, named: "now-menu-still-opens")
    }
}
#endif
