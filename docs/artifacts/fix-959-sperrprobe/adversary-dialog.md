# Adversary Dialog — fix-959-sperrprobe
Spec: docs/specs/fix-959-sperrprobe.md
Datum: 2026-11-30 12:54

## Checkliste
- [x] **AC-1:** Given 120 Prozesse `yes` als Last und die Wegwerf-Postgres / When `node --test test/main.test.ts` läuft / Then sind alle Tests grün (vor der Änderung rot mit `'late' !== 1`).
- [x] **AC-2:** Given die geänderten Dateien `main.test.ts` und `oauth-resource.test.ts` / When nach `within(…exited…, 5000, …)` gesucht wird / Then gibt es keinen Treffer, und jede Prozessende-Grenze nutzt `EXIT_DEADLINE_MS` (30 000 ms).
- [x] **AC-3:** Given der Diff gegen `main` / When die Aussage-Grenzen geprüft werden (AC-5, AC-6, AC-9 in `main.test.ts`, `until`, `migrate.test.ts`) / Then sind sie unverändert.
- [x] **AC-4:** Given die Änderung / When `./server/scripts/test-local.sh` zehnmal hintereinander läuft / Then sind alle zehn Läufe grün.
- [x] **AC-5:** Given `oauth-interaction.test.ts` / When der Test `hinweg: ttl folgt der restlaufzeit` vergleicht / Then gilt eine Toleranz von 2000 ms, sonst ist der Test unverändert.

## Dialog

### Runde 1
**Adversary:** Beweis je AC. AC-2: grep nach `within(` in main.test.ts und oauth-resource.test.ts zeigt nur Treffer mit EXIT_DEADLINE_MS (main.test.ts:480, 502, 516, 541, 565, 761, 810; oauth-resource.test.ts:388, 409), kein 5000 mehr. AC-3: Diff beruehrt nur diese Stellen; main.test.ts:144 (`Date.now() + 5000`, in-process-Polling) und migrate.test.ts:237 (`within(5000, migrate…)`) unveraendert. AC-1: test-green-output.txt zeigt 30/30 pass unter Last 170-394, test-red-output.txt die Vorher-Rotfaerbung. AC-4: ten-runs-output.txt zeigt 10x exit=0, je 512 pass, 0 fail, Last 54-297. Frage: schwaecht 30 s einen Test, der ein schnelles Ende behauptet?
**Implementierer:** Die Grenze steht nur in `within(exited, …)` und wird nur zum Erkennen eines Haengers genutzt (Kommentar main.test.ts:455); alle Tests pruefen Exit-Code und Ausgabe, keine Dauer. Ein haengender Prozess wird weiter nach 30 s per SIGKILL beendet und faellt als `'late' !== 1` durch.

### Runde 2
**Adversary:** AC-5: oauth-interaction.test.ts:259 hat 2000 ms. Quelle oauth-interaction.ts:86 rundet die Restzeit auf ganze Sekunden ab (`Math.floor`), Luecke also < 1 s plus zwei Uhrablesungen; gemessen -780..-994 ms. Unterscheidet 2000 ms noch Restlaufzeit 60 s von Obergrenze 600 s (MAX_TTL)? Ja, Differenz waere 540 s. Auch ein Test ohne Restlaufzeit-Bindung (ttl = 600) bliebe rot. Weitere feste Grenzen? Nur die in AC-3 genannten, ausserhalb des Prozessende-Pfads. Sperrprobe migrate: migrate.test.ts:189 `freshDatabase` existiert und wird in :227 genutzt, der Befund aus #963 ist erledigt. `npm run typecheck` gruen. Erster Zehnerlauf (ten-runs-1) hatte Lauf 7 rot wegen der 1000-ms-Toleranz; Ursache ist behoben, zweiter Durchgang 10/10.
**Implementierer:** Bestaetigt; kein weiterer Handlungsbedarf. Der CI-Lauf liegt jetzt in der Definition of Done; in der Spec bleibt kein AC offen.

Confirmation:
  AC: AC-1
  Code reference: server/test/main.test.ts:480
  Evidence: Prozessende-Grenze EXIT_DEADLINE_MS=30000 (Z.455); Lauf unter 120x yes 30/30 gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: server/test/oauth-resource.test.ts:388
  Evidence: kein within(..., 5000) mehr in beiden Dateien; alle neun Stellen nutzen EXIT_DEADLINE_MS.
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: server/test/main.test.ts:144
  Evidence: Aussage-Grenze 5000 ms (until/Polling) unveraendert, ebenso migrate.test.ts:237.
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: server/test/main.test.ts:502
  Evidence: ten-runs-output.txt: 10 Laeufe exit=0, 512 pass, 0 fail.
  Status: CONFIRMED

Confirmation:
  AC: AC-5
  Code reference: server/test/oauth-interaction.test.ts:259
  Evidence: Toleranz 2000 ms bei floor-Rundung (oauth-interaction.ts:86); 60 s vs 600 s weiter unterscheidbar.
  Status: CONFIRMED

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`). Es wurde nur Testcode geaendert, keine Produktionsfelder geschrieben; keine verdaechtigen Zeilen.

## Verdict

═══════════════════════════════════════
VERDICT: VERIFIED
═══════════════════════════════════════
Tests: 512 passed, 0 failed, 0 uebersprungen (Zehnerlauf), typecheck gruen
Edge cases: All checked, none broken
Regressions: None found
Checklist: 5/5 points proven

## Geprüfte Dateien

- sha256:2704534453e13f6e7dac3b533799cf8c1e124e86299db0f87688276d5dd0be7a  server/test/main.test.ts
- sha256:af9ef84cca3e43c74c704c517ca56e6c432f0c224d53ed8d80c6e0323db35476  server/test/oauth-interaction.test.ts
- sha256:447333df715c694e9663b2726cf745951a7b9bb73ceff46653b7a45416ce7215  server/test/oauth-resource.test.ts

## Prüfbasis

- base: f7a4a3ab7a0859ff49ed2d83f4b2a9af3a532dd6
- blob:b13ef0b895d4a93d56c9482e12c8055861889129  server/test/main.test.ts
- blob:651859673df8c1f050539eefa73ff94ab7bc31fb  server/test/oauth-interaction.test.ts
- blob:9c24084a8e82565e0fdb8582b2ba80af0b804677  server/test/oauth-resource.test.ts

## Geprüfte Dateien

- sha256:2704534453e13f6e7dac3b533799cf8c1e124e86299db0f87688276d5dd0be7a  server/test/main.test.ts
- sha256:af9ef84cca3e43c74c704c517ca56e6c432f0c224d53ed8d80c6e0323db35476  server/test/oauth-interaction.test.ts
- sha256:447333df715c694e9663b2726cf745951a7b9bb73ceff46653b7a45416ce7215  server/test/oauth-resource.test.ts

## Prüfbasis

- base: f7a4a3ab7a0859ff49ed2d83f4b2a9af3a532dd6
- blob:b13ef0b895d4a93d56c9482e12c8055861889129  server/test/main.test.ts
- blob:651859673df8c1f050539eefa73ff94ab7bc31fb  server/test/oauth-interaction.test.ts
- blob:9c24084a8e82565e0fdb8582b2ba80af0b804677  server/test/oauth-resource.test.ts
