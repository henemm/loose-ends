import XCTest

/// Reads `read()` until `satisfies` holds, pausing 0.25 s between reads, until `budget` has passed; then reads exactly
/// once more and decides on that read (#972, #882: one accessibility query may stall past the deadline although the
/// value is right). Returns whether it held and the last value read, so a failure message never queries again.
func waitUntil<Value>(
    read: () -> Value,
    satisfies: (Value) -> Bool,
    budget: TimeInterval,
    now: () -> TimeInterval = { Date().timeIntervalSinceReferenceDate },
    pause: (TimeInterval) -> Void = { Thread.sleep(forTimeInterval: $0) }
) -> (met: Bool, last: Value) {
    let deadline = now() + budget
    while now() < deadline {
        let value = read()
        if satisfies(value) { return (true, value) }
        pause(0.25)
    }
    let value = read()
    return (satisfies(value), value)
}

/// The calendar name a row's combined label carries after its own caption, "Calendar, Loose Ends" → "Loose Ends";
/// nil when the label does not start with the caption (#882: `label CONTAINS "Calendar"` was always true, the row
/// itself is called "Calendar").
func calendarName(in label: String, after caption: String = "Calendar, ") -> String? {
    guard label.hasPrefix(caption) else { return nil }
    return String(label.dropFirst(caption.count))
}

/// Guards of the read loop and the name check, without the app (#882).
final class UIWaitTests: XCTestCase {
    /// #882, run 45086485011: the first read takes 14 s against the 15 s budget and already shows the name.
    func testFourteenSecondReadWithinTheBudgetSucceeds() {
        let reads = ScriptedReads([(14, "Calendar, Work")])
        let wait = waitUntil(read: reads.read, satisfies: { $0 == "Calendar, Work" }, budget: 15,
                             now: reads.now, pause: reads.pause)
        XCTAssertTrue(wait.met, "One slow read with the right value must succeed")
        XCTAssertEqual(reads.count, 1, "The value was there, no second read needed")
        XCTAssertLessThan(reads.now(), 15, "Nothing waited for the rest of the budget")
    }

    /// #882, run 45086485011: the only read inside the budget stalls past the deadline and returns the right name;
    /// it counts, and it is the last value.
    func testReadPastTheDeadlineWithTheRightValueCounts() {
        let reads = ScriptedReads([(1, "Calendar, Loose Ends"), (16, "Calendar, Work")])
        let wait = waitUntil(read: reads.read, satisfies: { $0 == "Calendar, Work" }, budget: 15,
                             now: reads.now, pause: reads.pause)
        XCTAssertTrue(wait.met, "The read that ends past the deadline shows the name")
        XCTAssertEqual(wait.last, "Calendar, Work")
    }

    /// A value that never comes still fails: no false green, exactly one read after the deadline, and that read
    /// is handed back for the message.
    func testWrongValueFailsAfterExactlyOneReadPastTheDeadline() {
        let reads = ScriptedReads([(1, "Calendar, Loose Ends")])
        let wait = waitUntil(read: reads.read, satisfies: { $0 == "Calendar, Work" }, budget: 15,
                             now: reads.now, pause: reads.pause)
        XCTAssertFalse(wait.met, "A row stuck on Loose Ends must fail")
        XCTAssertEqual(wait.last, "Calendar, Loose Ends")
        XCTAssertGreaterThanOrEqual(reads.now(), 15, "It waited the whole budget")
        XCTAssertEqual(reads.started(atOrAfter: 15), 1, "Exactly one read starts after the deadline")
    }

    /// #882, run 45086485011: "Calendar, Calendar" is the row caption plus a calendar named "Calendar"; it must not
    /// pass for "Loose Ends" or another name, as `label CONTAINS "Calendar"` did.
    func testNamePartGuardsAgainstTheRowCaption() {
        XCTAssertNotEqual(calendarName(in: "Calendar, Calendar"), "Loose Ends")
        XCTAssertEqual(calendarName(in: "Calendar, Calendar"), "Calendar")
        XCTAssertEqual(calendarName(in: "Calendar, Loose Ends"), "Loose Ends")
        XCTAssertEqual(calendarName(in: "Calendar, Work, Home"), "Work, Home", "Only the caption is cut off")
        XCTAssertNil(calendarName(in: "Calendar"), "A row without a name names no calendar")
        XCTAssertEqual(calendarName(in: "New events in, Work", after: "New events in, "), "Work")
        XCTAssertNil(calendarName(in: "Calendar, Work", after: "New events in, "))
    }
}

/// Stands in for an accessibility query on a loaded CI simulator: each read takes its own time on an injected clock
/// and returns its own value; the last entry repeats. Nothing really sleeps (#882, own double, not `SlowLine`).
final class ScriptedReads {
    private let script: [(seconds: TimeInterval, value: String)]
    private var clock: TimeInterval = 0
    private var starts: [TimeInterval] = []

    init(_ script: [(TimeInterval, String)]) {
        self.script = script.map { (seconds: $0.0, value: $0.1) }
    }

    var count: Int { starts.count }

    func started(atOrAfter moment: TimeInterval) -> Int { starts.filter { $0 >= moment }.count }

    func now() -> TimeInterval { clock }

    func pause(_ seconds: TimeInterval) { clock += seconds }

    func read() -> String {
        let step = script[min(starts.count, script.count - 1)]
        starts.append(clock)
        clock += step.seconds
        return step.value
    }
}
