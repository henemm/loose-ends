---
entity_id: fix-959-sperrprobe
type: bugfix
created: 2026-11-30
updated: 2026-11-30
status: draft
workflow: fix-959-sperrprobe
---

# Spec: Dienst-Tests lokal stabil, Hänger-Grenze fürs Prozessende (#959)

## Approval

- [ ] Approved

## GitHub Issue

#959. Analyse: `docs/context/fix-959-sperrprobe.md` (Abschnitt „Analysis“). Nur Testcode, kein Produktcode.

## Purpose

Die Dienst-Tests (`./server/scripts/test-local.sh`) schlagen auf dem Mac unter Last zufällig fehl, ohne dass am Dienst etwas kaputt ist. Die Tests, die das Ende des Kindprozesses `node src/main.ts` abwarten, haben eine Hänger-Grenze von 5 s; der Prozess endet ohne Last in rund 0,3 s, unter Last (150–250 auf 10 Kernen) reißt die Grenze (`'late' !== 1`). Ziel: lokal beim ersten Lauf grün, auch unter Last.

**Befund zur Sperrprobe aus dem Issue-Text:** `lockIsFree` in `server/test/migrate.test.ts` wartete auf fremde Läufe, weil alle Dateien dieselbe Datenbank nutzten. Das ist durch #963 behoben (AC-3 hat seit 2026-11-19 eine eigene Datenbank, Advisory Locks gelten je Datenbank). Messung am 2026-11-30 in der vollen Suite: Probe gelingt im ersten Versuch, AC-3 dauert 0,57–0,66 s. Die früheren 1–4 s waren Last. Dafür ist kein Code nötig.

**Regeln vor Modell:** reiner Testcode, kein Modell beteiligt; der Satz „Ohne Modell geht es nicht, weil …“ entfällt.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine — eine Testkonstante, keine neue oder geänderte Entscheidung.
- **Rationale:** Die Grenze ist ein Hänger-Detektor und trägt keine Aussage; kein Grundsatz berührt.

## Source

**Files:** `server/test/main.test.ts`, `server/test/oauth-resource.test.ts`
**Identifier:** `within(run.exited, …)`, neu `EXIT_DEADLINE_MS`

## Dependencies

| Entity | Type | Purpose |
|--------|------|---------|
| `server/src/main.ts` | module | Kindprozess, dessen Ende die Tests abwarten (unverändert) |
| `server/scripts/test-local.sh` | script | Wegwerf-Postgres und Testlauf für den Nachweis |
| `.github/workflows/server.yml` | workflow | CI, ruft dieselben Tests |

## Scope

### Affected Files

| File | Change Type | Description |
|------|-------------|-------------|
| `server/test/main.test.ts` | MODIFY | Konstante `EXIT_DEADLINE_MS = 30_000` mit Kommentar; 7 Stellen `within(run.exited, 5000, …)` nutzen sie |
| `server/test/oauth-resource.test.ts` | MODIFY | Eigene Konstante gleichen Namens und Werts; 2 Stellen (eigene Kopie von `within`) nutzen sie |

### Estimated Changes

- Files: 2
- LoC: +12/-9 (nur Testcode), Risiko niedrig

## Implementation Details

- Je Datei eine benannte Konstante `EXIT_DEADLINE_MS = 30_000` neben dem jeweiligen `within`. Kommentar: Der Prozess endet ohne Last in rund 0,3 s, unter Last (150–250 auf 10 Kernen) reißen 5 s; die Grenze erkennt nur Hänger und ist keine Aussage über Geschwindigkeit.
- Die Aussagen der Tests (Exit-Code 1 bzw. 0 nach SIGTERM) bleiben unverändert.
- Unverändert bleiben die Grenzen, die selbst Aussage sind: AC-5 der Datei `main.test.ts` (Health-Erholung 5 s), AC-6 (close < 2 s), AC-9 (< 1 s), `until` (3 s) und `within(5000, migrate(…))` in `migrate.test.ts`.
- Keine Zusammenlegung der beiden `within`-Helfer in eine gemeinsame Datei (wäre Drive-by-Refactoring).

**Alternativen:**
- B: `--test-concurrency` senken. Verworfen: hilft nicht gegen Fremdlast anderer Sitzungen und verlangsamt die CI.
- C: nichts tun. Verworfen: Der Fehler ist unter künstlicher Last reproduziert (1 von 1 Lauf rot).
- D: Grenze aus der gemessenen Startdauer ableiten. Verworfen: Die Messung unter Last ist selbst unzuverlässig.

Keine ADR würde dafür fallen.

## Test Plan

### Automated Tests (TDD RED)

- [ ] Test 1: GIVEN 120 Prozesse `yes` als Last und die Wegwerf-Postgres WHEN `node --test test/main.test.ts` läuft THEN schlägt es vor der Änderung mit `'late' !== 1` fehl und ist danach grün.
- [ ] Test 2: GIVEN die Änderung WHEN `./server/scripts/test-local.sh` zehnmal hintereinander läuft THEN sind alle zehn Läufe grün.
- [ ] Test 3: GIVEN die Änderung WHEN der Diff der Aussage-Grenzen geprüft wird THEN sind AC-5, AC-6, AC-9, `until` und `migrate.test.ts` unverändert.

## Acceptance Criteria

- **AC-1:** Given 120 Prozesse `yes` als Last und die Wegwerf-Postgres / When `node --test test/main.test.ts` läuft / Then sind alle Tests grün (vor der Änderung rot mit `'late' !== 1`).
- **AC-2:** Given die geänderten Dateien `main.test.ts` und `oauth-resource.test.ts` / When nach `within(…exited…, 5000, …)` gesucht wird / Then gibt es keinen Treffer, und jede Prozessende-Grenze nutzt `EXIT_DEADLINE_MS` (30 000 ms).
- **AC-3:** Given der Diff gegen `main` / When die Aussage-Grenzen geprüft werden (AC-5, AC-6, AC-9 in `main.test.ts`, `until`, `migrate.test.ts`) / Then sind sie unverändert.
- **AC-4:** Given die Änderung / When `./server/scripts/test-local.sh` zehnmal hintereinander läuft / Then sind alle zehn Läufe grün.
- **AC-5:** Given der Pull Request / When die CI `server.yml` läuft / Then ist sie grün.

## Definition of Done

- [ ] AC-1 bis AC-5 erfüllt, Belege im Issue #959 verlinkt.
- [ ] `npm run typecheck` in `server/` grün.
- [ ] Issue #959 mit Befund (Ursache 1 durch #963 behoben, Ursache 2 hier behoben) kommentiert und geschlossen.

## Changelog

- 2026-11-30: Initial spec created
