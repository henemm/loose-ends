# Context: fix-882-picker-smoke (#882)

## Request Summary

#882 (2026-11-08, PR #880, run 42516375954): two UI Smoke tests failed on a slow CI runner and passed on a re-run:
`CalendarTargetTests.testDefaultCalendarIsStampedOnSwitchOn` ("The picker should list the calendar to choose") and
`CaptureSmokeTests.testFileAndPhotoButtonsOpenTheirPickers` ("File should open the document picker").
PO's order: make both stable "nach dem Muster der Abfrageschleife aus #972" (read in a loop until the deadline, then
exactly one more read, decide on that read). DoD: cause of both failures proven by log, tests wait for state instead
of fixed times, UI Smoke green on the first attempt in five consecutive CI runs.

## Evidence from CI history (2026-11-12 … 2026-11-29, 200 runs of `ci.yml`)

Scan: every failed run and every earlier attempt of a re-run run; failure annotations of the UI Smoke jobs filtered for
calendar/picker (raw list: `docs/context/fix-882-picker-smoke-ci-hits.txt`, reproduced here).

| Run | Date (UTC) | Branch | Failure |
|---|---|---|---|
| 43340777559 | 11-13 | main | File picker (timeout 20 s) |
| 43733737644 | 11-15 | main | File picker (20 s) |
| 43887446831 | 11-16 | main | File picker (20 s) |
| 44076601507 | 11-17 | main | `testDefaultCalendar…` line 211 "calendarTargetRow nach 5 Wischversuchen nicht erzeugt"; then `testSettingsShowDefaultCalendarRow` "Row label was New events in, Scheduled Reminders" |
| 44114626511 | 11-17 | main | File picker (20 s) |
| 44124912380 | 11-17 16:21 | feat-624-s2b-knoepfe | File picker (20 s, checked at the run's head sha) |
| 45086485011 | 11-23 | dependabot upload-artifact-7 | `testDefaultCalendar…` line 148 step 3 "Exceeded timeout of 10 seconds … label CONTAINS "Calendar" for calendarTargetRow"; then `testSettingsShowDefaultCalendarRow` "…, Calendar" and `testSwitchOnShowsTargetCalendar` "Target calendar label was Calendar, Calendar" |

**File picker:** all five failures ran with the old 20 s wait. PR #948 (merged 2026-11-17 22:26 UTC, Refs #939) raised
it to 60 s; since then (133 `ci.yml` runs) no failure of this test. Still to check in analysis: the test waits with
`waitForExistence` (a single XCTest wait, not a read loop), so the #972 class (one query stalling past the deadline)
can still hit it.

**Calendar: one real failure per run, the rest is a cascade.** The device default calendar lives in
`UserDefaults.standard` (`CalendarSync.deviceDefault`, keys `calendarDefaultAccount`/`calendarDefaultName`,
`Shared/Services/CalendarSync.swift:190-204`), which survives app launches inside one simulator. `testDefaultCalendar…`
sets another calendar as default in step 2 and resets it only in its last lines (step "Clean up"). With
`continueAfterFailure = false`, a failure in step 3 or 4 skips the reset, and the next tests of the class (alphabetical:
`testSettings…`, `testSwitchOn…`) see the leaked default ("Scheduled Reminders", "Calendar") instead of "Loose Ends".
Run 44076601507 line 211 is `switchOnNewTask`'s `scrollUntilVisible` (step 1 or 3 — the leaked "Scheduled Reminders"
says step 3, after step 2 set it). Run 45086485011 line 148: step 3, the second task's target row did not name
"Calendar" within 10 s. Both real failures are in step 3, i.e. waits after the default was picked.

Artifacts for both calendar runs and the last picker run are not expired (`UITestResults-3` of 44076601507,
`UITestResults-4` of 45086485011, `UITestResults-1` of 44124912380, ~100–200 MB each): the xcresult activities and
screenshots give the per-step timing (as done in #972 with `xcresulttool get test-results activities`).

## Related Files

- `LooseEndsUITests/CalendarTargetTests.swift` — the three calendar tests, helpers `switchOnNewTask`, `pickDefault`,
  `scrollUntilVisible` (5 swipes, 1 s each), `allowCalendarAccessIfAsked`; waits via `expectation(for:)` 10 s.
- `LooseEndsUITests/CaptureSmokeTests.swift:1150-1174` — `testFileAndPhotoButtonsOpenTheirPickers`, 60 s for File, 20 s
  for Photo.
- `LooseEndsUITests/FieldsSmokeTests.swift:243-263` — the #972 pattern `waitUntil(read, says:, budget:, now:, pause:)`
  and its clock-injected guard tests with `SlowLine` (private to that file).
- `Shared/Services/CalendarSync.swift:190-204` — device default in `UserDefaults.standard`.
- `LooseEnds/Calendar/CalendarBridge.swift:22,85-93` — `deviceDefault`, `defaultTarget`.
- `scripts/sim_prepare.sh` — calendar access granted in advance (#578), so no system prompt is expected in CI.

## Existing Patterns

- #972 (PR #1021): read loop with an injected clock, exactly one read after the deadline, the failure message reports
  the last read label instead of querying again; guard tests without the app.
- #578: system dialogs avoided by `simctl privacy grant`; the 3 s alert search stays as fallback.
- #939/#948: longer budget for the document picker's first start on CI.

## Dependencies / Dependents

Test code only (`LooseEndsUITests`), no app code expected. If the cascade is closed by resetting the default before each
calendar test, an app-side launch argument would be an alternative (would touch `CalendarSync`/launch handling = app code).
UI Smoke sharding (`scripts/ui_smoke_shards.py`) places both classes automatically; no CI change needed.

## Risks

- Moving the #972 helper into a shared file touches `FieldsSmokeTests` (just stabilized) — keep its behaviour byte-equal.
- The 5-run DoD needs CI runs on the PR (re-runs of the UI Smoke job); a cascade fix must not hide a real failure:
  the first test keeps failing red, only the followers stop failing because of it.
- Resetting UserDefaults from a UI test needs the app (relaunch + settings) or a launch argument; a reset in
  `tearDown` that itself fails must not mask the original failure.

## Analysis

**Type:** Bug (flaky UI tests), test code only.

### Evidence from the xcresults (activities, attachments, screen recording)

- **Run 45086485011, `UITestResults-4`, step 3 (proven #972 class).** The screen recording at ~199 s already shows the
  second task's row "Calendar ● Calendar" (the default). The last `waitForExistence` check on `calendarTargetRow` starts at
  210.2 s and returns only at ~237 s; the stamped-label expectation's single predicate evaluation starts at 237.1 s, its
  `Find` alone takes until 246.4 s, and the 10 s wait is declared failed at 249.2 s. The label was right; one stalled
  accessibility query ate the budget. (Note from bug-intake: the predicate `label CONTAINS "Calendar"` is weak here,
  since the row's own caption is "Calendar"; the check must look at the calendar name part.)
- **Run 44076601507, `UITestResults-3`, step 3 (a different, app-side cause).** After `calendarAskConfirm` the row never
  appears for 40 s and five swipes; the app's UI hierarchy at the failure holds `showInCalendarToggle` and
  `calendarAppointmentRow`, no `calendarTargetRow`, and the hint "The calendar couldn't be updated." So the EventKit sync
  threw (`CalendarBridge.sync` catch → `forgetCalendars()` sets `appCalendarID = nil`, `CalendarBridge.swift:148-159`), and
  the row is only built with `appCalendarID != nil` (`TaskDetailView.swift:515`); no new sync until the next save.
  No wait can outlast that. 1 of ~200 runs.
- **Cascade (both runs):** the default stays in `UserDefaults.standard` because the reset sits at the end of the test
  and `continueAfterFailure = false` skips it; `testSettingsShowDefaultCalendarRow` and `testSwitchOnShowsTargetCalendar`
  then fail on the leaked name. Proven by their messages ("…, Scheduled Reminders", "…, Calendar").
- **File picker:** five failures, all with the old 20 s budget (checked at the run's head sha); none in 133 runs since
  #948 (60 s). The 2026-11-08 calendar failure (`pickDefault` "picker should list") is no longer downloadable
  (run 42516375954 is older than the artifacts kept); bug-intake names a plausible race: the settings row is
  `.disabled(!ready)` until the first sync, the test waits only for existence.

### Affected Files

| File | Change |
|---|---|
| `LooseEndsUITests/CalendarTargetTests.swift` | MODIFY: reset the default at the start of every test of the class (not at the end), read loop for the stamped name and the settings row, check the name part of the label |
| `LooseEndsUITests/UIWait.swift` (new) or inline | CREATE/MODIFY: the #972 read loop as a shared helper `waitUntil(read:satisfies:budget:now:pause:)` with guard tests; `FieldsSmokeTests` may keep its own copy (no touch of a just-stabilized file) |
| `LooseEndsUITests/CaptureSmokeTests.swift` | MODIFY (small): File and Photo picker waits as read loop with one read after the deadline (60 s / 20 s budgets unchanged) |

App code: none. Scope ≈ 80–120 LoC test code.

### Technical Approach (recommendation)

1. **Cascade first:** each calendar test starts by putting the default back to "Loose Ends" when it is not (via the
   settings row, only if `ready`), so a failure never leaks into the next test. Alternative: launch argument that clears
   the two keys under `--ui-testing` (app code, `CalendarSync`/launch, analogous to `FieldSettingsStore.swift:53-56`) —
   cleaner and faster, but app code; ADR not affected.
2. **Read loop (#972 pattern)** for every label check that decides the test (stamped name in step 3, settings row in
   `pickDefault`, first task stays in step 4), deciding on the name after "Calendar, ", reporting the last read label.
3. **Settings row ready:** before tapping `defaultCalendarRow`, wait (read loop) until it is enabled.
4. **File/Photo picker:** same read loop on `cancel.exists`, budgets unchanged.
5. **Sync failure (run 44076601507):** not solvable in the test; app-side robustness question (retry the sync once, or
   keep the row and show the hint). Filed as #1022, not in this scope.

### Alternative

Move the three calendar tests out of the UI smoke into a separate, retried job (CI change, gives up the "first attempt"
DoD). Rejected: hides real failures; contradicts #972/#172 ("green on the first try").

### Open Questions

None for the PO; the sync-failure follow-up becomes its own issue.

### Strategic assessment (Plan agent) and decision

Variants: (a) reset via the settings UI at the start of each calendar test — 0 app LoC, ~40 test LoC, +15–25 s per test,
can itself flake and cannot run in `testSettingsShowDefaultCalendarRow` (launched without `--ui-testing-calendar`, row
disabled); (b) clear `calendarDefaultAccount`/`calendarDefaultName` once at app launch under `--ui-testing` — ~6 app LoC
(`LooseEnds/App`, no path of the device list), 0 s, deterministic. A launch argument `-calendarDefaultAccount ""` does
NOT work (argument domain masks the test's own writes, `string(forKey:)` returns ""). Shared `LooseEndsUITests/UIWait.swift`
over a copy per class; `FieldsSmokeTests` stays byte-equal (dedupe later).
**Decision: (b) + `UIWait.swift`**; the "Clean up" block of `testDefaultCalendar…` goes; `pickDefault`'s single waits and
the enabled state of `defaultCalendarRow` go through the read loop; the name is compared after "Calendar, ".
Scope: 4 files (`UIWait.swift` new, `CalendarTargetTests.swift`, `CaptureSmokeTests.swift`, one app file), ~6 app LoC.
Residual risk: the sync failure of #1022 (1/~200 runs) can still turn a run red.
