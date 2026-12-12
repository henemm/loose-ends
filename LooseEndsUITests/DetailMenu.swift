import XCTest

/// The way to a task's actions where its row has no long-press menu (#1066): on iPhone and iPad a long press on a row of
/// the block "no date" in "Loose ends" lifts it to drag, so its menu is the detail's "…" (`detailMoreMenu`, the same
/// entries as the list's, `TaskInteractions.menu`). Open the detail with a tap on the row, pick the entry, and leave the
/// detail where the entry keeps it open (Complete and Delete leave it themselves).
///
/// The wide detail (iPad, #831) holds Complete, Next up, Move and Park in its bar instead of the menu; `entry(_:bar:)`
/// takes the bar's button when one is named and stands there.
@MainActor
struct DetailMenu {
    let app: XCUIApplication

    /// The detail's own mark: the raw text it shows.
    var marker: XCUIElement { element("detailRawTextMarker") }

    private var more: XCUIElement { element("detailMoreMenu") }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Opens the detail of `row` with a tap. A slow runner can miss the tap or land it while the list still moves, so
    /// it taps again while the detail's "…" has not come.
    func open(_ row: XCUIElement) {
        XCTAssertTrue(row.waitForExistence(timeout: 10), "The row stands nowhere to open its detail")
        for _ in 0..<3 where !more.exists {
            if row.exists, row.isHittable { row.tap() }
            _ = more.waitForExistence(timeout: 5)
        }
        XCTAssertTrue(more.exists, "The tap on the row opened no detail with its … menu")
    }

    /// The menu's entry with this identifier or label, the "…" opened until it shows. With `bar`, the wide detail's
    /// own button of that identifier is taken first when it stands there. The caller taps it.
    func entry(_ idOrLabel: String, bar: String? = nil) -> XCUIElement {
        if let bar {
            let button = element(bar)
            if button.waitForExistence(timeout: 1) { return button }
        }
        let item = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ OR label == %@", idOrLabel, idOrLabel))
            .firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 5), "The detail offers no … menu")
        // A tap during the detail's push animation can open no menu (#114): tap again while the entry has not come.
        for _ in 0..<3 where !item.exists {
            more.tap()
            _ = item.waitForExistence(timeout: 3)
        }
        XCTAssertTrue(item.exists, "The detail's … menu shows no \(idOrLabel)")
        return item
    }

    /// Opens the detail of `row` and taps the menu's entry (see `entry(_:bar:)`).
    func choose(_ idOrLabel: String, bar: String? = nil, on row: XCUIElement) {
        open(row)
        entry(idOrLabel, bar: bar).tap()
    }

    /// Back from the detail to the list it came from: the wide window's own Back (#830) or the navigation bar's.
    func leave() {
        let wideBack = element("detailBackButton")
        let back = wideBack.exists ? wideBack : app.navigationBars.buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5), "The detail offers no way back")
        back.tap()
        XCTAssertTrue(more.waitForNonExistence(timeout: 5), "Should have left the detail")
    }
}
