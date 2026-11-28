# Context: fix-972-fields-smoke-v2

## Request Summary
#972 again. The first fix (PR #973, 2026-11-21: budget 5 s → 15 s, wait for the editor to close first) did not hold:
`FieldsSmokeTests.testLowAndMediumShowNoSignInTheRowButTheLadderInTheDetail` failed on `main` on 2026-11-24
(run 45341924477, UI Smoke part 3, commit ee54ecc) with `XCTWaiterResult 2` and `Line label was Urgency, Low`.
The DoD point "no failure in the next five `main` runs" is broken. Goal: a wait that cannot fail while the line shows
the chosen value, proven against the recorded failure, and the issue closed on evidence.

## Evidence from CI (run 45341924477, artifact `UITestResults-3`, `xcresulttool get test-results activities`)
All times UTC, 2026-11-24:
- 07:55:14.29 tap `levelOption_low` in the urgency editor; 07:55:16.28 editor gone (`waitForNonExistence` passed).
- 07:55:17.48 `Checking Expect predicate label CONTAINS "Low" for object "field_urgency" Button` → its single
  `Find the "field_urgency" Button` returns only at **07:55:31.67** (14.2 s), followed by "Capturing element debug
  description": the query failed, the predicate counted as false, the 15 s budget was gone after this one evaluation.
- 07:55:31.81 the failure message reads `line.label`: `Find` takes until 07:56:02.88 (retry 1), result **"Urgency, Low"**.
- Screen recording (`Screen Recording … 08.54.17`, frames every 4 s from 44 s): urgency shows **Low** from about
  07:55:09+… (third frame) on and stays Low until the end. The app was right; the test's one query stalled.

Same mechanism as the first failure (run 44814947423: one query 4.2 s against a 5 s budget), only longer (14 s
against 15 s). Raising the budget again just moves the line. Across all CI runs since 2026-11-24 (main and PRs) this
test failed only this once.

## Related Files
| File | Relevance |
|------|-----------|
| `LooseEndsUITests/FieldsSmokeTests.swift:232-249` | `choose(_:in:app:)`, `lineBudget` = 15, `waitUntil(_:says:)` (`XCTNSPredicateExpectation` + `XCTWaiter`) |
| `LooseEndsUITests/FieldsSmokeTests.swift:251-290` | unit-level guards from the first fix: `testLineWaitOutlastsOneSlowQuery` with `SlowLine` (first read 4.2 s), `dueWord`/`testDueWordFollowsMidnight` |
| `LooseEndsUITests/RecognitionWalkthroughTests.swift:136`, `CaptureSmokeTests.swift:79` | other `XCTWaiter` predicate waits (not in scope) |
| `docs/context/fix-972-fields-smoke-flaky.md` | first round's context and sources |

## Existing Patterns
- `XCTNSPredicateExpectation` is polled by `XCTWaiter` about once a second; each evaluation of a property on an
  `XCUIElement` is a full query. A query that stalls past the deadline gives no second evaluation.
- The failure message itself reads `line.label` after the deadline and got the right value: a final read after the
  deadline is the missing step.

## Dependencies / Dependents
Test code only (`LooseEndsUITests`). No app code, no path of the device list. Shard planning (`scripts/ui_smoke_shards.py`)
counts tests, so no change there as long as the test count stays.

## Risks
- A wait that reads after its deadline must still fail when the line really keeps the old value (no false green).
- `SlowLine` must model the new case (one read longer than the budget) so the guard test proves the new rule.
- The test runs in six parallel CI parts; a longer worst case (budget + one stalled read) lengthens only the failing path.

## Analysis

**Type:** Bugfix (test-only; the app shows the right value).

**Root cause (proven, run 45341924477):** `waitUntil` hands one `XCTNSPredicateExpectation` to `XCTWaiter`; each
evaluation is a full accessibility query. One query stalled 14.2 s and failed, the 15 s budget ended after that single
evaluation. A read after the deadline (the failure message's own) returned "Urgency, Low". Same mechanism as the first
failure (4.2 s vs 5 s). Search found no documented fix; sources in the first context doc.

**Variants (strategic review, Plan agent):**
| Variant | Survives a 14 s read | Fails on stuck old label | Unit-testable | Cost |
|---|---|---|---|---|
| A poll loop + one final read after deadline | yes | yes | yes (injected clock/sleep) | ~25 LoC |
| B budget 45 s | only up to 45 s (lost twice already) | yes, slowly | barely | 1 LoC |
| C `wait(for:toEqual:)` on `\.label` | no guarantee, same query | yes | no | medium, equality only |
| D leave as is | – | – | – | DoD stays broken |

**Recommendation: A.** Alternative dropped: B (the first fix was B and lost). No ADR involved.

**Affected files:** `LooseEndsUITests/FieldsSmokeTests.swift` (MODIFY, ~+25/−6): `waitUntil(_:says:budget:now:pause:)`
returns Bool and the last read label; poll every ~0.25 s until `now() >= deadline`, then exactly one final read;
`choose` asserts true and reuses the final read in its message (no second 30 s `Find`). `SlowLine` gets per-read
delay/values and advances an injected clock. Guards: 14 s first read vs 15 s budget completes; read crossing the
deadline with "Low" passes; line stuck on "High" fails after exactly one final read.

**Risk:** low, test code only, no device-list path. Worst failing path ≈ budget + one stalled read.

**Follow-up (not in scope):** same `XCTWaiter` predicate pattern in `RecognitionWalkthroughTests.swift:136` and
`CaptureSmokeTests.swift:79`; belongs to #882's goal "UI tests green at the first try" — note it there.

**Open questions:** none.
