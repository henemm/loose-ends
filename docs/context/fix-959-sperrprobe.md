# Context: fix-959-sperrprobe (#959)

## Request Summary

Die Dienst-Tests (`./server/scripts/test-local.sh`, also `node --test 'test/*.test.ts'` gegen eine Wegwerf-Postgres)
schlagen auf dem Mac zufällig fehl, ohne dass am Dienst etwas kaputt ist. Ziel: lokal beim ersten Lauf grün, auch unter
Last; zehn Läufe hintereinander grün. Nur Testcode, kein Produktcode.

## Befund aus dem Nachstellen (Intake, 2026-11-30, Kommentar am Issue)

1. **Sperrprobe (`server/test/migrate.test.ts:208` `lockIsFree`, Test AC-3 S3 ab Zeile 226).**
   Volle Suite: Testdauer 1,0–3,8 s (9 Läufe), allein (`node --test test/migrate.test.ts`, gleiche Wegwerf-DB): 0,14–0,20 s.
   Die Probe ruft `pg_try_advisory_lock(MIGRATE_LOCK_ID)` auf der **gemeinsamen** Datenbank; jede andere Testdatei ruft
   `migrate` für ihre eigene Datenbank auf und hält dabei dieselbe Sperre (Advisory Locks gelten pro Cluster-Datenbank —
   genauer: pro Datenbank, siehe Risiken). Die Probe wartet also auf fremde Läufe, Grenze 50 × 100 ms = 5 s.
   In den 9 Läufen nicht rot; am 2026-11-19 3 von 4 bzw. 1 von 2 rot (#938 S2).
2. **Prozess-Tests (`server/test/main.test.ts`, `child()` Z. 445, `within(run.exited, 5000, …)` an Z. 477, 499, 513,
   538, 562, 758, 807).** Ein Kindprozess `node src/main.ts` (Type Stripping, lädt alle Module) soll binnen 5 s enden.
   Bei Last 47/154/122 (10 Kerne, andere Sitzungen) in 2 von 9 Läufen `'late' !== 1`
   (`einhaengen: prozess bricht bei falscher config ab`, `start: ungueltige tuer stoppt vor pool und port …`).
   Gleiches Ziel wie (1), daher im selben Issue (Regel „Folgearbeit nach Ziel bündeln“).

## Related Files

- `server/test/migrate.test.ts` — `freshDatabase` (Z. ~185–203: eigene Datenbank je Test per `CREATE DATABASE`), `lockIsFree`, AC-3.
- `server/src/migrate.ts:42–44, 95–100` — `MIGRATE_LOCK_ID`, `pg_advisory_lock`/`unlock` auf einem Client (Session-Sperre).
- `server/test/main.test.ts:443–458` — `child`, `within`; Aufrufer mit 5000 ms.
- `server/scripts/test-local.sh` — startet Postgres 18, `npm test` = `node --test 'test/*.test.ts'` (Parallelität = Dateien).
- `.github/workflows/server.yml` — CI, in den letzten 30 Läufen grün (weniger Kerne, weniger Parallelität).

## Existing Patterns

- Eigene Datenbank je Test (`freshDatabase`) ist in `migrate.test.ts` schon üblich.
- Wartegrenzen in Tests: `within`, `until(check, ms = 3000)` in `main.test.ts`.
- Specs: `docs/specs/feat-796-schnitt-2-image-und-sperre.md` (S3-Sperre, AC-3 „nach einem Fehlschlag ist die Sperre frei“).

## Dependencies / Dependents

- Kein Produktcode betroffen; `server.yml` und `test-local.sh` rufen dieselben Tests.
- Die Aussage von AC-3 (S3) muss erhalten bleiben: nach einem fehlgeschlagenen Lauf hält *dieser* Lauf die Sperre nicht mehr.

## Risks

- Advisory Locks sind pro **Datenbank** des Clusters (`pg_locks.database`), nicht pro Cluster. Fremde Testdateien,
  die in *eigenen* Datenbanken migrieren, blockieren die Probe nur, wenn sie dieselbe Datenbank nutzen — zu klären, welche
  Datenbank die anderen Dateien nutzen (vermutlich die gemeinsame `postgres` mit eigenem Schema) und welche die Probe
  (`freshDatabase` → eigene DB?). Messung zeigt trotzdem Warten; Ursache in Phase 2 belegen.
- Größere Zeitgrenzen verschleiern echte Hänger; besser die Probe auf den eigenen Lauf zuschneiden als nur die Grenze erhöhen.
- Unter extremer Last bleibt jede feste Grenze angreifbar; DoD verlangt 10 grüne Läufe auf dem Mac.

## Analysis

**Type:** Bug (nur Testcode)

**Ursache 1 (Sperrprobe, Ticket-Text) — behoben durch #963:** `freshDatabase` gibt AC-3 seit 2026-11-19 eine eigene
Datenbank; Advisory Locks gelten je Datenbank. Wegwerf-Messung heute in der vollen Suite (2 Läufe, Instrumentierung danach
zurückgenommen): Probe gelingt beim 1. Versuch, `CREATE DATABASE` 65–80 ms, AC-3 0,57–0,66 s. Die früheren 1–4 s waren
Last, nicht Warten auf die Sperre.

**Ursache 2 (verbleibend, nachgestellt):** Kindprozess `node src/main.ts` endet ohne Last nach 0,26–0,28 s (3 Messungen);
die Hänger-Grenze in `within(run.exited, 5000, …)` reißt bei Last 150–250 auf 10 Kernen: 2 von 9 vollen Läufen, 1 von 1
Lauf von `main.test.ts` unter künstlicher Last (120× `yes`), Fehler `'late' !== 1`.

**Affected Files:**
- `server/test/main.test.ts` — MODIFY: 7 Stellen `within(run.exited, 5000, …)` (Z. 477, 499, 513, 538, 562, 758, 807) → benannte Konstante `EXIT_DEADLINE_MS = 30_000` mit Begründung.
- `server/test/oauth-resource.test.ts` — MODIFY: eigene Kopie von `within`, 2 Stellen (Z. 385, 406) → dieselbe Konstante.

**Scope/Risk:** 2 Dateien, ~12 LoC Testcode, Risiko niedrig. Keine dieser Stellen behauptet ein schnelles Ende (nur
Hänger-Detektor; Aussagen Exit-Code 1 bzw. 0 nach SIGTERM bleiben). Unverändert bleiben bewusst die Zeitgrenzen, die
selbst Aussage sind: AC-5 Z. 144 (5 s Erholung), AC-6 Z. 164 (< 2 s), AC-9 Z. 223 (< 1 s), `until` 3 s.

**Technical Approach:** Variante A. Kein Zusammenlegen der Helfer in eine gemeinsame Datei (wäre Drive-by-Refactoring).
Verworfen: B `--test-concurrency` (hilft nicht gegen Fremdlast, verlangsamt CI), C nichts tun (Fehler unter Last reproduziert).
Alternative mit anderem Ansatz: Grenze aus der gemessenen Startdauer ableiten — verworfen, Messung unter Last selbst unzuverlässig.

**Nachweis:** `main.test.ts` unter künstlicher Last (120× `yes`) vorher rot, nachher grün; dann 10 volle Läufe
`./server/scripts/test-local.sh` grün (DoD des Issues).

**Open Questions:** keine (reiner Testcode, keine Produktentscheidung).

## Nachtrag 2026-11-30 (AC-4-Lauf)

Lauf 7 von 10 rot: `hinweg: ttl folgt der restlaufzeit` (`server/test/oauth-interaction.test.ts`). Wegwerf-Messung der
Differenz AppleLogin- gegen Interaction-Ablauf: −780 bis −994 ms bei Grenze 1000 ms (`Math.floor` in
`src/oauth-interaction.ts:86` plus zweites Lesen der Uhr in `PgAdapter.upsert`). Toleranz → 2000 ms, Spec AC-6.
