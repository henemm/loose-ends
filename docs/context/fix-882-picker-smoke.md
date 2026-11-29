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
