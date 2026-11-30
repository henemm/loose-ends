#if os(iOS)
import XCTest

/// #1014: a repeating task that just came back is not "Old". `--ui-testing-old-series` puts two monthly series
/// into the in-memory store: "Tabletten bestellen" (completed 35 days ago, its round due yesterday) and
/// "Fenster putzen" (round due 40 days ago, never completed, only moved to tomorrow).
final class OldSeriesTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func row(_ title: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'taskRow_' AND label CONTAINS %@", title))
            .firstMatch
    }

    @MainActor
    func testOldShowsTheLongMovedRoundButNotTheReturnedOne() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-old-series"] + LaunchLanguage.arguments
        app.launch()

        let old = app.descendants(matching: .any).matching(identifier: "viewRow_old").firstMatch
        for _ in 0..<3 where !old.waitForExistence(timeout: 2) { app.swipeUp() }
        XCTAssertTrue(old.waitForExistence(timeout: 5), "The start screen shows no Old")
        old.tap()

        XCTAssertTrue(row("Fenster putzen", in: app).waitForExistence(timeout: 5),
                      "The round open for 40 days and only moved should stand in Old")
        XCTAssertFalse(row("Tabletten bestellen", in: app).exists,
                       "The round that came back yesterday should not stand in Old")

        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "old-series"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
#endif
