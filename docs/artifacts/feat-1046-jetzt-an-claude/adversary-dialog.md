# Adversary Dialog — feat-1046-jetzt-an-claude
Spec: docs/specs/feat-1042-s3-jetzt-an-claude.md
Datum: 2026-12-06 07:28

## Checkliste
- [x] **AC-1:** `Transcript.Now.order` enthält die ids von `ViewRules.now(...).all` in dieser Folge; der Knäuel steht nicht darin; `today/lined/waiting` unverändert. Test: Codec-Test.
- [x] **AC-2:** Das feste Beispiel in `claude-abschrift-vertrag.md` bleibt byte-gleich (`order` nil lässt den Schlüssel weg), Vertragsversion bleibt 1. Test: bestehender AC-10-Test.
- [x] **AC-3:** `checkTranscript` nimmt `now.order` als Liste gültiger ids an und lehnt jede andere Form ab wie andere fehlerhafte Felder. Test: `transcripts.test.ts`.
- [x] **AC-4:** `get_now` und `get_view` (`now`) liefern mit `order`: Knäuel zuerst, dann `order` ohne Doppelte, dann fehlende Gruppen-ids in Gruppenfolge; ohne `order` exakt wie heute; id in keiner Gruppe: Zeile ohne `group`. Test: `mcp.test.ts`.
- [x] **AC-5:** Eigenschaft App: für zufällige Mengen gilt `transcript.now.order == ViewRules.now(...).all.map(\.id)`; Eigenschaft Dienst: die Zeilen-ids von `get_now` nach dem Knäuel gleich `order`. Test: Eigenschaftstests (fester Startwert).
- [x] **AC-6:** Eigenschaft Permutationen: für zufällige `order`-/Gruppen-Permutationen liefert `get_now` jede Gruppen-id genau einmal und die ids aus `order` in `order`-Folge. Test: Dienst-Eigenschaftstest.
- [x] **AC-7:** `get_task` („steht in now“) ist unverändert. Test: bestehende Tests grün.
- [x] **AC-8:** Der Vertrag nennt `now.order` in einem Satz; das Beispiel steht unverändert. Test: Durchsicht im PR.
- [~] **AC-9:** Rollout: der Dienst mit `order` läuft auf `rennwienix`, **bevor** ein TestFlight-Bau mit dem App-Teil entsteht (Deploy mit `scripts/deploy-loose-ends.sh` in `henemm-infra` bei festem `LE_COMMIT`). Beleg: `/health` 200 nach dem Deploy und eine `get_now`-Antwort (Form der Zeilen, nur Form, keine Aufgabentexte) nach einer Abschrift mit `order`.

## Dialog

### Runde 1
**Adversary:** Nachweis je AC. Eigene Läufe: Dienst `./server/scripts/test-local.sh` -> 521 pass, 0 fail, 0 skipped (adv-test-server.txt). App `sim-unit NowTranscriptOrderTests` und `TranscriptCodecTests` -> Suiten passed, Exit 0 (adv-test-app-order.txt, adv-test-app-codec.txt). Hinweis: xctest meldet "Executed 0 tests", die Swift-Testing-Suiten laufen darunter und stehen als passed im Log.
- AC-1: TranscriptCodec.swift:62 `order: rows.all.map(\.id)`; Knäuel steckt in `rows.knaeuel`, nicht in `all`; today/lined/waiting Zeilen 59-61 unverändert. Test orderFollowsTheMix.
- AC-2: Beispiel im Vertrag unverändert (Diff Vertrag = nur 2 Prosazeilen, Z. 28); Optional nil -> Synthese lässt Schlüssel weg; der Fixture-Test im Codec-Test (document.contains(fixture)) ist grün.
- AC-3: transcripts.ts:109 `order: list(id)` als optionales Feld; Test prüft Pfad now.order / now.order[0] für String, Nicht-UUID, Zahl.
- AC-4: mcp.ts:20-33 nowIds. Prüfe Randfälle: order mit Knäuel-id (seen enthält Knäuel, verworfen), leere order [] (alle Gruppen-ids folgen in Gruppenfolge), Doppelte (seen), id in keiner Gruppe (groupOf.get -> undefined, Schlüssel group fehlt via tag {}), ohne order (Zweig Zeile 26-28 identisch zur alten Folge). Zeilenschlüsselfolge ohne order: {id,title,...,isKnaeuel,group} wie vorher, da tag am Ende.
- AC-7: get_task (mcp.ts:294) liest nur doc.now.knaeuel/today/lined/waiting, nicht order; Diff berührt die Stelle nicht.
- AC-9: Diff enthält weder project.yml noch .github noch Skripte; nichts löst einen TestFlight-Bau aus. Rollout bleibt nach Merge offen (Auslieferung), kein Defekt.
**Implementierer:** (nicht anwesend; Isolation)

### Runde 2
**Adversary:** Zweiter Angriff.
- Alte App ohne order: JSON ohne Schlüssel -> checkTranscript optional ok, nowIds Zweig ohne order (Test "without now.order" grün). Neue App gegen alten Dienst: alter Dienst kennt order nicht (strenge Form, shape lehnt unbekannte Schlüssel ab?) -> genau das ist AC-9 (Rollout vor Bau), korrekt als Reihenfolgebedingung vermerkt, im Code nicht abgesichert, nur prozessual.
- Eigenschaft Dienst (now-order.test.ts, seeded 1046, 60 Runden inkl. leerer/Teilmengen-order, Knäuel an/aus): grün. Eigenschaft App (200 Runden, Seed 1046) grün; prüft auch Mengengleichheit mit den Gruppen.
- Id doppelt über Gruppen: mit order dedupliziert (seen), ohne order bleibt das alte Verhalten (Doppelte bleiben); keine Regression, Spezifikation verlangt Dedup nur mit order.
- Gleiche id in order und Knäuel-id: verworfen, Knäuel nur einmal vorn. Getestet.
- Rückwärts: Codec-Tests mit Schlüsselmengen um "order" erweitert; Änderung ist spec-konform (neuer Schlüssel), kein Maskieren.
- app-ui.ts liest rows aus get_view, nicht nowRows direkt; unverändert.
Keine Befunde. Skepsis: erste Runde fehlerfrei, deshalb in Runde 2 Randfälle am Code (nicht nur an Tests) gegengelesen: mcp.ts:30-32 filter mit seen.add(id) (Set.add liefert Set, truthy) korrekt.
**Implementierer:** (nicht anwesend)

## Confirmations

Confirmation:
  AC: AC-1
  Code reference: Shared/Services/TranscriptCodec.swift:62
  Evidence: order = rows.all.map(\.id); Knäuel getrennt; Gruppen unverändert; NowTranscriptOrderTests grün.
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: docs/reference/claude-abschrift-vertrag.md:28
  Evidence: nur Prosa ergänzt, JSON-Beispiel unverändert, Fixture-Test grün, Version 1.
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: server/src/transcripts.ts:109
  Evidence: optionales Feld order: list(id); Fehlerpfade now.order / now.order[0] getestet.
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: server/src/mcp.ts:20
  Evidence: nowIds: Knäuel, order dedupliziert plus fehlende Gruppen-ids, group nur bekannt; ohne order alte Folge.
  Status: CONFIRMED

Confirmation:
  AC: AC-5
  Code reference: server/src/mcp.ts:36
  Evidence: App-Eigenschaft (200 Runden) und Dienst-Eigenschaft (60 Runden) grün, fester Startwert.
  Status: CONFIRMED

Confirmation:
  AC: AC-6
  Code reference: server/src/mcp.ts:31
  Evidence: Permutationen inkl. Teilmengen und leerer order grün.
  Status: CONFIRMED

Confirmation:
  AC: AC-7
  Code reference: server/src/mcp.ts:294
  Evidence: get_task liest order nicht, Code unverändert.
  Status: CONFIRMED

Confirmation:
  AC: AC-8
  Code reference: docs/reference/claude-abschrift-vertrag.md:28
  Evidence: ein Satz zu now.order, Beispiel unverändert.
  Status: CONFIRMED

AC-9: nach Merge offen (Auslieferung), nicht beweisbar in dieser Phase; im Diff nichts, was einen TestFlight-Bau auslöst. Kein Defekt.

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`).

| Feld | Produktions-Schreibstellen | Bedingung davor | Test für diesen Weg |
|---|---|---|---|
| Transcript.Now.order | Shared/Services/TranscriptCodec.swift:62 (eine) | immer, wenn eine Abschrift gebaut wird (rows.all, ohne Bedingung) | NowTranscriptOrderTests.orderFollowsTheMix und orderEqualsTheRuleForAnySet |

## Verdict

VERDICT: VERIFIED

VERIFIED (AC-9 nach Merge offen, kein Defekt). Tests: 521 pass Dienst, 0 failed; App-Suiten passed.

## Geprüfte Dateien

- sha256:f6fa2b9fdd6bcc3651c73c166613a8fc50ce1fadd3476e109165db5b027e9757  Shared/Services/TranscriptCodec.swift
- sha256:732298f4ffb613abb3e68da931d71a3c36c417588a20c8ab6e8942291ab5294e  docs/reference/claude-abschrift-vertrag.md
- sha256:47fa36dd369ac037d83dcb776fcfc39e26508ce98d29ca250916af21d1568a1f  server/src/mcp.ts
- sha256:9936ee0dd9a2a5c9de56a52ca0eccbe8b33fd0a627792a7bf54936fd925212bf  server/src/transcripts.ts

## Prüfbasis

- base: 6e6430f1aeb398b63ccf5c2792665c6cb23ad18b
- blob:b81d57465597538157e48293f367d96945fabc5f  Shared/Services/TranscriptCodec.swift
- blob:046af693e98942711c0f24411397e03c9be63d02  docs/reference/claude-abschrift-vertrag.md
- blob:14790a4926f976cd7d8460ca10eea0b10931a1d9  server/src/mcp.ts
- blob:e39230608c36c1094581c3c5925f289832a9e8ed  server/src/transcripts.ts
- fp:9d3bbbf8432aaf0bc481384433eb7f5e469beeebed1b6f1a977945799c375318  Shared/Services/TranscriptCodec.swift
- fp:00a5f29d088d3c1b80ede220c6055d8ec47958d97426f79caba183a28026ac54  docs/reference/claude-abschrift-vertrag.md
- fp:2b8430b6f63ade97b070bf4e2894e8b99e8561c6b5696958e07a1dfec5cf33de  server/src/mcp.ts
- fp:bc418af68745cfa3b39987db84b9bafa86a590762dd16fdf0f19ad4033b715ae  server/src/transcripts.ts

## Geprüfte Dateien

- sha256:f6fa2b9fdd6bcc3651c73c166613a8fc50ce1fadd3476e109165db5b027e9757  Shared/Services/TranscriptCodec.swift
- sha256:732298f4ffb613abb3e68da931d71a3c36c417588a20c8ab6e8942291ab5294e  docs/reference/claude-abschrift-vertrag.md
- sha256:47fa36dd369ac037d83dcb776fcfc39e26508ce98d29ca250916af21d1568a1f  server/src/mcp.ts
- sha256:9936ee0dd9a2a5c9de56a52ca0eccbe8b33fd0a627792a7bf54936fd925212bf  server/src/transcripts.ts

## Prüfbasis

- base: 6e6430f1aeb398b63ccf5c2792665c6cb23ad18b
- blob:b81d57465597538157e48293f367d96945fabc5f  Shared/Services/TranscriptCodec.swift
- blob:046af693e98942711c0f24411397e03c9be63d02  docs/reference/claude-abschrift-vertrag.md
- blob:14790a4926f976cd7d8460ca10eea0b10931a1d9  server/src/mcp.ts
- blob:e39230608c36c1094581c3c5925f289832a9e8ed  server/src/transcripts.ts
- fp:9d3bbbf8432aaf0bc481384433eb7f5e469beeebed1b6f1a977945799c375318  Shared/Services/TranscriptCodec.swift
- fp:00a5f29d088d3c1b80ede220c6055d8ec47958d97426f79caba183a28026ac54  docs/reference/claude-abschrift-vertrag.md
- fp:2b8430b6f63ade97b070bf4e2894e8b99e8561c6b5696958e07a1dfec5cf33de  server/src/mcp.ts
- fp:bc418af68745cfa3b39987db84b9bafa86a590762dd16fdf0f19ad4033b715ae  server/src/transcripts.ts
