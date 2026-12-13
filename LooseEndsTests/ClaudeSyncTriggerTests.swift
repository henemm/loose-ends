import Foundation
import SwiftData
import XCTest
@testable import LooseEnds
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// The occasions for the pass for Claude (#795 S3b-1): start and becoming active send then pull, saves and finished
/// imports only send, debounced, and a send never overlaps another. The actions are handed in and counted; the
/// notifications are the system's own names, posted by hand. Only AC-11 builds a real `ClaudeSync`, without a session.
/// Each trigger listens on its own `NotificationCenter` and debounces by hand (#1051): notifications of the rest of the
/// process (the test host, parallel suites) never reach it, and no check rests on "not yet after X ms".
@MainActor final class ClaudeSyncTriggerTests: XCTestCase {
    /// Every call of the handed-in actions in order: `send` when a send begins, `sent` when it ends, `pull` when a
    /// pull begins. A send is held open for `sendDelay`, a pull for `pullDelay`.
    @MainActor final class Calls {
        var entries: [String] = []
        /// Like `entries`, plus `pulled` when a pull ends and the tests' own `wake`/`woke` marks (#795 S5c-1).
        var trace: [String] = []
        var sendDelay: Duration = .zero
        var pullDelay: Duration = .zero
        private(set) var running = 0
        private(set) var overlapped = false
        private(set) var pulling = 0
        private(set) var pullsOverlapped = false

        var sends: Int { entries.filter { $0 == "send" }.count }
        var pulls: Int { entries.filter { $0 == "pull" }.count }

        func send() async {
            running += 1
            if running > 1 { overlapped = true }
            entries.append("send")
            trace.append("send")
            if sendDelay > .zero {
                do {
                    try await Task.sleep(for: sendDelay)
                } catch {
                    entries.append("cancelled")
                }
            }
            entries.append("sent")
            trace.append("sent")
            running -= 1
        }

        func pull() async {
            pulling += 1
            if pulling > 1 { pullsOverlapped = true }
            entries.append("pull")
            trace.append("pull")
            if pullDelay > .zero {
                do {
                    try await Task.sleep(for: pullDelay)
                } catch {
                    trace.append("cancelled")
                }
            }
            trace.append("pulled")
            pulling -= 1
        }
    }

    /// The debounce by hand (#1051): every waiting debounce stays until `fire()`; cancelling one throws
    /// `CancellationError` like `Task.sleep`.
    @MainActor final class ManualDebounce {
        private var waiting: [Int: CheckedContinuation<Void, any Error>] = [:]
        private var next = 0
        /// Every debounce begun, and every one cancelled while it waited.
        private(set) var started = 0
        private(set) var cancelled = 0
        var pending: Int { waiting.count }

        func sleep(_ duration: Duration) async throws {
            let id = next
            next += 1
            started += 1
            try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { (waiter: CheckedContinuation<Void, any Error>) in
                    if Task.isCancelled {
                        cancelled += 1
                        waiter.resume(throwing: CancellationError())
                    } else {
                        waiting[id] = waiter
                    }
                }
            } onCancel: {
                Task { @MainActor in self.cancel(id) }
            }
        }

        /// Lets every waiting debounce run out.
        func fire() {
            let due = waiting
            waiting = [:]
            for waiter in due.values { waiter.resume() }
        }

        private func cancel(_ id: Int) {
            guard let waiter = waiting.removeValue(forKey: id) else { return }
            cancelled += 1
            waiter.resume(throwing: CancellationError())
        }
    }

    /// A trigger with its own center and its own debounce by hand.
    @MainActor struct Rig {
        let trigger: ClaudeSyncTrigger
        let center: NotificationCenter
        let debounce: ManualDebounce

        func becomeActive() {
            center.post(name: ClaudeSyncTriggerTests.becameActive, object: nil)
        }

        /// What a save of the app's store posts, only on this trigger's center.
        func saved() {
            center.post(name: ModelContext.didSave, object: nil)
        }
    }

    private static let debounce: Duration = .milliseconds(50)
    private static let startPass = ["send", "sent", "pull"]

    fileprivate static var becameActive: Notification.Name {
        #if canImport(UIKit)
        UIApplication.didBecomeActiveNotification
        #else
        NSApplication.didBecomeActiveNotification
        #endif
    }

    private func rig(_ calls: Calls) -> Rig {
        let center = NotificationCenter()
        let debounce = ManualDebounce()
        let trigger = ClaudeSyncTrigger(send: { await calls.send() }, pull: { await calls.pull() },
                                        debounce: Self.debounce, center: center,
                                        sleep: { try await debounce.sleep($0) })
        return Rig(trigger: trigger, center: center, debounce: debounce)
    }

    /// Only for the tests of the real wiring: the whole process posts here.
    private func becomeActiveForTheProcess() {
        NotificationCenter.default.post(name: Self.becameActive, object: nil)
    }

    /// A real save of an in-memory store posts `ModelContext.didSave` on the default center, the way the app does.
    private func save(_ store: TestStore, _ text: String = "Milch kaufen") throws {
        store.context.insert(TaskItem(rawText: text))
        try store.context.save()
    }

    private func importEvent(ended: Date?, error: String? = nil, kind: SyncStatus.Kind = .imported) -> SyncStatus.Event {
        SyncStatus.Event(kind: kind, endDate: ended, errorMessage: error)
    }

    /// Waits for a condition with a deadline, never a fixed long sleep.
    private func waitUntil(_ what: String, timeout: Duration = .seconds(10),
                           _ condition: @MainActor () -> Bool) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while !condition() {
            guard clock.now < deadline else {
                XCTFail("timed out waiting for: \(what)")
                return
            }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    /// Gives a call that should not come the chance to come; only ever followed by a check that nothing more came.
    private func settle() async throws {
        try await Task.sleep(for: .milliseconds(300))
    }

    /// Waits until exactly one debounce waits, after `started` were begun in all, then lets it run out.
    private func fireDebounce(_ rig: Rig, started: Int) async throws {
        try await waitUntil("one debounce waiting of \(started)") {
            rig.debounce.started == started && rig.debounce.pending == 1
        }
        rig.debounce.fire()
    }

    private func started(_ calls: Calls) async throws -> Rig {
        let rig = rig(calls)
        rig.trigger.start()
        try await waitUntil("start pass") { calls.entries == Self.startPass }
        return rig
    }

    // MARK: AC-1 bis AC-3

    func testStartSendsThenPullsOnce() async throws {
        let calls = Calls()
        let rig = try await started(calls)
        try await settle()
        XCTAssertEqual(calls.entries, Self.startPass)
        _ = rig
    }

    /// The order of the entries proves it: the pull begins only after the held-open send ended.
    func testPullWaitsForSendToFinish() async throws {
        let calls = Calls()
        calls.sendDelay = .milliseconds(200)
        let rig = rig(calls)
        rig.trigger.start()
        try await waitUntil("start pass") { calls.entries.count == 3 }
        XCTAssertEqual(calls.entries, Self.startPass, "pull began while send was still running")
    }

    func testSecondStartChangesNothing() async throws {
        let calls = Calls()
        let rig = try await started(calls)
        rig.trigger.start()
        try await settle()
        XCTAssertEqual(calls.entries, Self.startPass)
        rig.becomeActive()
        try await waitUntil("one more pass") { calls.entries.count == 6 }
        try await settle()
        XCTAssertEqual(calls.entries, Self.startPass + Self.startPass)
    }

    // MARK: AC-4

    func testBecomingActiveSendsThenPulls() async throws {
        let calls = Calls()
        let rig = try await started(calls)
        rig.becomeActive()
        try await waitUntil("pass after becoming active") { calls.entries.count == 6 }
        try await settle()
        XCTAssertEqual(calls.entries, Self.startPass + Self.startPass)
    }

    // MARK: AC-5, AC-6

    func testSavesAreDebouncedToOneSendAndNeverPull() async throws {
        let calls = Calls()
        let rig = try await started(calls)
        for _ in 1...5 { rig.saved() }
        try await waitUntil("five debounces, four cancelled") {
            rig.debounce.started == 5 && rig.debounce.cancelled == 4 && rig.debounce.pending == 1
        }
        XCTAssertEqual(calls.sends, 1, "a save sent before its debounce ran out")
        rig.debounce.fire()
        try await waitUntil("debounced send") { calls.sends == 2 }
        try await settle()
        XCTAssertEqual(calls.entries, Self.startPass + ["send", "sent"])
        XCTAssertEqual(calls.pulls, 1)
    }

    /// #1051 AC-2: a save sends only once its debounce runs out; a second save before that cancels the waiting
    /// debounce and starts a new one. No real time is assumed.
    func testSaveSendsOnlyAfterTheDebounce() async throws {
        let calls = Calls()
        let rig = try await started(calls)
        rig.saved()
        try await waitUntil("debounce waiting") { rig.debounce.pending == 1 }
        XCTAssertEqual(calls.sends, 1, "the save sent before the debounce ran out")
        rig.saved()
        try await waitUntil("first debounce cancelled, a new one waiting") {
            rig.debounce.started == 2 && rig.debounce.cancelled == 1 && rig.debounce.pending == 1
        }
        XCTAssertEqual(calls.sends, 1, "a second save inside the debounce did not move the send")
        rig.debounce.fire()
        try await waitUntil("debounced send") { calls.sends == 2 }
        try await settle()
        XCTAssertEqual(calls.sends, 2)
        XCTAssertEqual(calls.pulls, 1)
        XCTAssertEqual(rig.debounce.started, 2)
    }

    // MARK: AC-7

    func testOnlyAFinishedImportSends() async throws {
        let silentEvents: [(String, SyncStatus.Event)] = [
            ("unfinished import", importEvent(ended: nil)),
            ("failed import", importEvent(ended: Date(), error: "offline")),
            ("export", importEvent(ended: Date(), kind: .exported)),
        ]
        for (name, event) in silentEvents {
            let calls = Calls()
            let rig = try await started(calls)
            rig.trigger.handle(event)
            try await settle()
            XCTAssertEqual(rig.debounce.started, 0, "\(name) started a debounce")
            XCTAssertEqual(calls.entries, Self.startPass, "\(name) reached an action")
        }

        let calls = Calls()
        let rig = try await started(calls)
        rig.trigger.handle(importEvent(ended: Date()))
        try await fireDebounce(rig, started: 1)
        try await waitUntil("send after a finished import") { calls.sends == 2 }
        try await settle()
        XCTAssertEqual(calls.entries, Self.startPass + ["send", "sent"])
    }

    // MARK: AC-8

    func testWithoutStartNothingReacts() async throws {
        let calls = Calls()
        let rig = rig(calls)
        rig.becomeActive()
        rig.saved()
        rig.trigger.handle(importEvent(ended: Date()))
        try await settle()
        XCTAssertEqual(rig.debounce.started, 0)
        XCTAssertEqual(calls.entries, [])
    }

    // MARK: AC-9

    func testPullNeverFollowsSaveOrImport() async throws {
        let calls = Calls()
        let rig = try await started(calls)
        rig.saved()
        rig.trigger.handle(importEvent(ended: Date()))
        rig.saved()
        try await fireDebounce(rig, started: 3)
        try await waitUntil("debounced send") { calls.sends >= 2 }
        rig.trigger.handle(importEvent(ended: Date()))
        try await fireDebounce(rig, started: 4)
        try await waitUntil("send after the import") { calls.sends >= 3 }
        try await settle()
        XCTAssertEqual(calls.pulls, 1, "a pull followed a save or an import")
    }

    // MARK: AC-10

    func testWithoutClosuresItIsSilentUnderTests() async throws {
        XCTAssertTrue(ModelContainerFactory.isRunningTests)
        let center = NotificationCenter()
        let trigger = ClaudeSyncTrigger(debounce: Self.debounce, center: center)
        trigger.start()
        center.post(name: Self.becameActive, object: nil)
        center.post(name: ModelContext.didSave, object: nil)
        trigger.handle(importEvent(ended: Date()))
        try await settle()
    }

    // MARK: #1051 AC-1

    /// A trigger with its own center hears nothing posted on the default center (becoming active, the `didSave` of a
    /// real save) and everything posted on its own.
    func testOwnCenterHearsOnlyItsOwnNotifications() async throws {
        let calls = Calls()
        let store = try TestStore()
        let rig = try await started(calls)
        becomeActiveForTheProcess()
        try save(store)
        try await settle()
        XCTAssertEqual(calls.entries, Self.startPass, "a notification of the default center reached the trigger")
        XCTAssertEqual(rig.debounce.started, 0, "a save on the default center started a debounce")

        rig.becomeActive()
        try await waitUntil("pass after becoming active") { calls.entries.count == 6 }
        rig.saved()
        try await fireDebounce(rig, started: 1)
        try await waitUntil("send after the save") { calls.sends == 3 }
        try await settle()
        XCTAssertEqual(calls.entries, Self.startPass + Self.startPass + ["send", "sent"])
        _ = store
    }

    /// The app's wiring: a real `ModelContext.save()` reaches a trigger on the default center. Only checked in the
    /// positive; other suites post on the same center, so "nothing more" is left to the isolated tests.
    func testRealSaveReachesATriggerOnTheDefaultCenter() async throws {
        let calls = Calls()
        let store = try TestStore()
        let trigger = ClaudeSyncTrigger(send: { await calls.send() }, pull: { await calls.pull() },
                                        debounce: Self.debounce)
        trigger.start()
        try await waitUntil("start pass") { calls.pulls >= 1 }
        let before = calls.sends
        try save(store)
        try await waitUntil("send after a real save") { calls.sends > before }
        _ = trigger
    }

    // MARK: AC-14

    func testSaveDuringASendSendsOnceMoreAfterIt() async throws {
        let calls = Calls()
        let rig = try await started(calls)
        calls.sendDelay = .milliseconds(300)
        rig.saved()
        try await fireDebounce(rig, started: 1)
        try await waitUntil("slow send running") { calls.running == 1 }
        for _ in 1...3 { rig.saved() }
        try await fireDebounce(rig, started: 4)
        try await waitUntil("send queued after the running one") { calls.sends == 3 && calls.running == 0 }
        try await settle()
        XCTAssertFalse(calls.overlapped, "two sends ran at the same time")
        XCTAssertEqual(calls.entries, Self.startPass + ["send", "sent", "send", "sent"])

        let before = calls.entries.count
        rig.saved()
        try await fireDebounce(rig, started: 5)
        try await waitUntil("slow send running again") { calls.running == 1 }
        rig.becomeActive()
        try await waitUntil("pull after the queued send") { calls.pulls == 2 }
        try await settle()
        XCTAssertFalse(calls.overlapped, "two sends ran at the same time")
        XCTAssertEqual(Array(calls.entries.dropFirst(before)), ["send", "sent", "send", "sent", "pull"])
    }

    // MARK: AC-11

    func testWiringRuleNeedsAnAccount() async throws {
        let store = try TestStore()
        XCTAssertNil(ClaudeSyncTrigger.forApp(account: nil, container: store.container))

        for silent in [false, true] {
            let wire = ClaudeSyncTests.FakeTransport()
            let account = AccountState(client: ServiceClient(baseURL: ClaudeSyncTests.base, transport: wire),
                                       store: InMemorySessionStore())
            XCTAssertEqual(account.status, .signedOut)
            let trigger = try XCTUnwrap(
                ClaudeSyncTrigger.forApp(account: account, container: store.container, silent: silent)
            )
            trigger.start()
            becomeActiveForTheProcess()
            try save(store, "Ohne Sitzung \(silent)")
            try await Task.sleep(for: .milliseconds(2_400))
            let requests = await wire.requests
            XCTAssertTrue(requests.isEmpty, "silent: \(silent) sent \(requests.count) requests without a session")
        }
    }

    // MARK: wake (#795 S5c-1, AC-11 bis AC-15)

    /// Calls `wake()` in its own task, marking in the trace right before the call and right after it returned.
    @discardableResult
    private func wake(_ trigger: ClaudeSyncTrigger, _ calls: Calls, _ name: String) -> Task<Void, Never> {
        Task {
            calls.trace.append("wake \(name)")
            await trigger.wake()
            calls.trace.append("woke \(name)")
        }
    }

    /// Every named wake returned exactly once, and only after a pull ended that began after its call.
    private func assertWokenAfterALaterPull(_ calls: Calls, _ names: [String],
                                            file: StaticString = #filePath, line: UInt = #line) {
        let trace = calls.trace
        for name in names {
            XCTAssertEqual(trace.filter { $0 == "woke \(name)" }.count, 1, "\(name) not woken exactly once",
                           file: file, line: line)
            guard let called = trace.firstIndex(of: "wake \(name)"),
                  let woken = trace.firstIndex(of: "woke \(name)"), called < woken else {
                XCTFail("\(name) missing in \(trace)", file: file, line: line)
                continue
            }
            let pullBegan = trace[(called + 1)..<woken].firstIndex(of: "pull")
            let covered = pullBegan.map { trace[($0 + 1)..<woken].contains("pulled") } ?? false
            XCTAssertTrue(covered, "\(name) returned without a pull that began after it: \(trace)",
                          file: file, line: line)
        }
        XCTAssertFalse(calls.overlapped, "two sends ran at the same time", file: file, line: line)
        XCTAssertFalse(calls.pullsOverlapped, "two pulls ran at the same time", file: file, line: line)
    }

    private func waitWoken(_ calls: Calls, _ names: [String]) async throws {
        try await waitUntil("woken: \(names)") { names.allSatisfy { calls.trace.contains("woke \($0)") } }
    }

    // MARK: AC-11

    func testWakeReturnsAfterSendAndPull() async throws {
        let calls = Calls()
        calls.pullDelay = .milliseconds(150)
        let rig = rig(calls)
        wake(rig.trigger, calls, "a")
        try await waitWoken(calls, ["a"])
        XCTAssertEqual(calls.trace, ["wake a", "send", "sent", "pull", "pulled", "woke a"])
        assertWokenAfterALaterPull(calls, ["a"])
    }

    // MARK: AC-12

    func testWakeDuringASendWaitsForTheFollowingPull() async throws {
        let calls = Calls()
        let rig = try await started(calls)
        calls.sendDelay = .milliseconds(200)
        calls.pullDelay = .milliseconds(50)
        rig.saved()
        try await fireDebounce(rig, started: 1)
        try await waitUntil("slow send running") { calls.running == 1 }
        rig.saved()
        try await fireDebounce(rig, started: 2)
        wake(rig.trigger, calls, "a")
        try await waitWoken(calls, ["a"])
        assertWokenAfterALaterPull(calls, ["a"])
        let woken = try XCTUnwrap(calls.trace.firstIndex(of: "woke a"))
        let lastSent = try XCTUnwrap(calls.trace[..<woken].lastIndex(of: "sent"))
        let pull = try XCTUnwrap(calls.trace[..<woken].lastIndex(of: "pull"))
        XCTAssertGreaterThan(pull, lastSent, "the pull began before the send and its queued resend had ended")

        let cold = Calls()
        cold.sendDelay = .milliseconds(150)
        cold.pullDelay = .milliseconds(100)
        let coldRig = self.rig(cold)
        coldRig.trigger.start()
        wake(coldRig.trigger, cold, "cold")
        try await waitWoken(cold, ["cold"])
        assertWokenAfterALaterPull(cold, ["cold"])
    }

    // MARK: AC-13

    func testWakeDuringAPullWaitsForAnotherPull() async throws {
        let calls = Calls()
        calls.pullDelay = .milliseconds(300)
        let rig = rig(calls)
        rig.trigger.start()
        try await waitUntil("start pull running") { calls.pulling == 1 }
        wake(rig.trigger, calls, "a")
        try await waitWoken(calls, ["a"])
        XCTAssertEqual(calls.pulls, 2)
        assertWokenAfterALaterPull(calls, ["a"])
    }

    // MARK: AC-14

    func testSeveralWakesAreAllWokenOnce() async throws {
        let calls = Calls()
        calls.sendDelay = .milliseconds(100)
        calls.pullDelay = .milliseconds(100)
        let rig = rig(calls)
        let trigger = rig.trigger
        for name in ["a", "b", "c"] { wake(trigger, calls, name) }
        try await waitWoken(calls, ["a", "b", "c"])
        try await settle()
        assertWokenAfterALaterPull(calls, ["a", "b", "c"])

        let pullsBefore = calls.pulls
        calls.pullDelay = .milliseconds(300)
        wake(trigger, calls, "d")
        try await waitUntil("pull for d running") { calls.pulling == 1 && calls.pulls == pullsBefore + 1 }
        wake(trigger, calls, "e")
        try await waitWoken(calls, ["d", "e"])
        try await settle()
        assertWokenAfterALaterPull(calls, ["a", "b", "c", "d", "e"])
        XCTAssertEqual(calls.pulls, pullsBefore + 2, "the wake during a pull got no pull of its own")
    }

    // MARK: AC-15

    func testWakeKeepsTheTriggerRules() async throws {
        let calls = Calls()
        let rig = try await started(calls)
        calls.pullDelay = .milliseconds(100)
        wake(rig.trigger, calls, "a")
        rig.saved()
        try await waitWoken(calls, ["a"])
        try await fireDebounce(rig, started: 1)
        try await waitUntil("debounced send after the save") { calls.sends >= 3 }
        try await settle()
        XCTAssertEqual(calls.pulls, 2, "a pull followed the save")
        assertWokenAfterALaterPull(calls, ["a"])

        let unstarted = Calls()
        let quiet = self.rig(unstarted)
        wake(quiet.trigger, unstarted, "b")
        try await waitWoken(unstarted, ["b"])
        quiet.becomeActive()
        quiet.saved()
        try await settle()
        XCTAssertEqual(unstarted.entries, Self.startPass, "wake() left observers behind")
        XCTAssertEqual(quiet.debounce.started, 0, "wake() left observers behind")

        let empty = ClaudeSyncTrigger(debounce: Self.debounce, center: NotificationCenter())
        let marks = Calls()
        wake(empty, marks, "empty")
        try await waitWoken(marks, ["empty"])
    }
}
