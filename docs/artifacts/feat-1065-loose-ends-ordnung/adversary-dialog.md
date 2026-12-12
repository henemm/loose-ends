# Adversary Dialog — feat-1065-loose-ends-ordnung
Spec: docs/specs/feat-1065-s1-loose-ends-reihenfolge.md
Datum: 2026-12-12 09:44

## Checkliste
- [x] **AC-1:** `TaskItem` hat `looseSlot: Double?` (Standard nil), `cloudkit/schema.ckdb` hat `CD_looseSlot DOUBLE QUERYABLE SORTABLE`; `scripts/test_cloudkit_schema.py` ist grün. Test: Skript-Test, `LooseOrderTests`.
- [x] **AC-2:** Im Block „ohne Datum“ stehen Aufgaben mit Platz vor denen ohne Platz und nach Platz aufsteigend; bei gleichem Platz entscheidet `byUrgencyThenImportance`. Test: `LooseOrderTests` (Eigenschaftstest).
- [x] **AC-3:** Aufgaben ohne Platz stehen in der bisherigen Folge von `byUrgencyThenImportance`; ohne jeden Platz ist die ganze Liste identisch zu heute. Test: `LooseOrderTests`, bestehende `PressureOrderTests`.
- [x] **AC-4:** Die Ordnung ist eine strikt schwache Ordnung und unabhängig von der Eingabefolge; die Ausgabe ist eine Permutation der Eingabe. Test: `LooseOrderTests` (Strenge, Eingabefolge, Permutation).
- [x] **AC-5:** Die Blöcke heute, später und geparkt und die Menge jeder Liste sind unverändert; die Blockfolge heute, ohne Datum, später, geparkt gilt weiter. Test: `LooseOrderTests`, bestehende `PressureOrderTests`.
- [x] **AC-6:** Die Regel wirkt in „Loose ends“, „Quick“ (damit in den drei Zeilen der Startseite), Tag- und Projektlisten; die Abschrift `views.open` trägt dieselbe Folge, Server und Vertrag bleiben unverändert. Test: `LooseOrderTests` (vier Listen, `TranscriptCodec`).
- [x] **AC-7:** `looseSlot` wird nil bei Erledigen (auch weiterrollende Wiederholung), Parken, Löschen mit Teilaufgaben und jeder Änderung des Datums über `FieldCodec`; ein unveränderter Datumswert lässt ihn stehen; ohne Datum steht die Aufgabe ohne Platz. Test: `LooseOrderTests`.
- [x] **AC-8:** Keine neue Oberfläche, kein neuer sichtbarer Text, kein neues Katalogwort; `scripts/test_catalog_languages.py` bleibt grün und `Shared/Persistence/` ist nicht berührt. Test: Skript-Test in der CI, Durchsicht des Diffs.

## Dialog

### Runde 1
**Adversary:** AC-1: Feld, Schema-Zeile, Skripttest? AC-2/3/4: Vergleichsfunktion wirklich strikt? Gleichstand, nil/nil, Infinity?
**Implementierer:** Shared/Models/TaskItem.swift:42 `var looseSlot: Double?` (Standard nil, additiv). cloudkit/schema.ckdb Zeile 197 `CD_looseSlot DOUBLE QUERYABLE SORTABLE` alphabetisch zwischen knaeuelAt und moveReceipt; `python3 scripts/test_cloudkit_schema.py`: 2 Tests OK. Shared/Models/ViewRules.swift:547-554 `bySlotThenWeight`: (sa?,sb?) mit sa!=sb nach Platz, (some,nil) true, (nil,some) false, sonst byUrgencyThenImportance; bei endlichen Werten und +-Infinity strikt schwach. Aufruf nur in `.undated` (ViewRules.swift:537), Stufen heute/später/geparkt unberührt (AC-5). Tests: LooseOrderTests 10 bestanden, 0 fehlgeschlagen (green-targeted.txt Z.7), PressureOrderTests 12, TranscriptCodecTests 9, NowOrderTests 17 grün; Zufallstests 300 und 100 Seeds für Eigenschaft, Eingabefolge, Strenge.
**Adversary-Gegenprobe:** NaN: sa != sb wahr, sa<sb falsch in beide Richtungen -> NaN ist zu allem unvergleichbar, mit b<c verletzt das Transitivität der Äquivalenz. Kein Test mit NaN (grep nan/isFinite in LooseOrderTests: leer). Nur endlich ist versprochen; kein Produktschreiber setzt looseSlot (grep), NaN könnte nur über CloudKit-Fremdwert kommen. Swift sort stürzt nicht ab, Reihenfolge nur beliebig. -> F001 LOW.

### Runde 2
**Adversary:** AC-7: alle Stellen, an denen nowSlot gelöscht wird, auch looseSlot? Datumsschreiber außerhalb FieldCodec? AC-6/8?
**Implementierer:** grep nowSlot (Produktcode): TaskActions.swift 22, 53, 62, 123 und FieldCodec.swift 54 jeweils mit looseSlot-Zwilling (TaskActions.swift 23, 54, 63, 124; FieldCodec.swift 55). Außerdem nur LooseEndsApp.swift:184 (Seed mit nowSlot, UI-Test-Daten, kein Löschen). Datumsschreiber: FieldCodec.swift:50 (löscht), TaskActions.swift:48 (Wiederholung, löscht Z.54), EnrichmentCoordinator.swift:287 (setzt Datum nur per Regel, löscht weder nowSlot noch looseSlot; nowSlot-Verhalten identisch, Aufgabe verlässt den Block, ViewRules nutzt looseSlot nur in .undated; Rest-Platz nur sichtbar, falls Datum später ohne FieldCodec wieder nil würde, was es nicht gibt) -> F002 LOW. LooseEndsWatchApp.swift:21 und LooseEndsApp.swift Seeds: Testdaten. Löschen mit Teilaufgaben TaskActions.swift:20-23. AC-6: ViewRules-Sortierung ist die gemeinsame Quelle (Test vier Listen und views.open, TranscriptCodecTests 9 grün), Server/Vertrag nicht im Diff. AC-8: git diff --stat nennt nur 5 Dateien, Shared/Persistence leer, kein UI-Text; `python3 scripts/test_catalog_languages.py` 9 Tests OK. Hinweis: nicht erneut simuliert, Test-Ausgabe der Implementierung (green-targeted.txt) herangezogen; Code seither unverändert (git status).

## Findings

Finding:
  ID: F001
  Severity: LOW
  Category: edge_case
  Code reference: Shared/Models/ViewRules.swift:548
  Description: bySlotThenWeight vergleicht looseSlot mit != und <; bei NaN ist die Ordnung nicht strikt schwach.
  Spec requirement: AC-4 — strikt schwache Ordnung (laut Spec nur für endliche Werte versprochen)
  Conflict: NaN-Slot (z. B. fremder CloudKit-Wert) ergibt beliebige Folge; kein Test, kein Produktschreiber.
  Remediation: optional NaN wie nil behandeln (slot.isFinite) oder Schreiber garantiert endlich halten.

Finding:
  ID: F002
  Severity: LOW
  Category: edge_case
  Code reference: Shared/Enrichment/EnrichmentCoordinator.swift:287
  Description: Die Regel setzt ein Datum, ohne looseSlot (und nowSlot) zu löschen.
  Spec requirement: AC-7 — Platz fällt bei jeder Datumsänderung über FieldCodec (Enrichment ist nicht FieldCodec)
  Conflict: nur toter Wert, ohne Wirkung auf die Sortierung außerhalb von .undated; deckungsgleich mit nowSlot.
  Remediation: keine nötig, oder beim Datumssetzen mitlöschen.

Confirmation:
  AC: AC-1
  Code reference: Shared/Models/TaskItem.swift:42
  Evidence: Feld Double? Standard nil; Schema-Zeile cloudkit/schema.ckdb:197, Skripttest grün.
  Status: CONFIRMED

Confirmation:
  AC: AC-2, AC-3, AC-4, AC-5, AC-6
  Code reference: Shared/Models/ViewRules.swift:548
  Evidence: bySlotThenWeight nur in .undated; LooseOrderTests, PressureOrderTests, TranscriptCodecTests grün.
  Status: CONFIRMED

Confirmation:
  AC: AC-7
  Code reference: Shared/Services/FieldCodec.swift:55
  Evidence: Datum geändert -> nil; unveränderter Wert erreicht die Stelle nicht (Kommentar, Test).
  Status: CONFIRMED

Confirmation:
  AC: AC-7
  Code reference: Shared/Services/TaskActions.swift:23
  Evidence: Löschen (23), Wiederholung (54), Erledigen (63), Parken (124) setzen looseSlot = nil.
  Status: CONFIRMED

Confirmation:
  AC: AC-8
  Code reference: cloudkit/schema.ckdb:197
  Evidence: kein UI, Shared/Persistence unberührt, Katalogtest grün.
  Status: CONFIRMED

## Herkunft der Vorbedingungen
Die looseSlot-Werte der Tests stammen ausschließlich aus den Tests selbst (direkt gesetzt, Zufallsgenerator mit Seed). Es gibt keinen Produktschreiber: in Produktcode wird looseSlot nur gelesen (ViewRules.swift:548) oder auf nil gesetzt. Verdächtige Zeilen mit höchstens einer Schreibstelle: looseSlot (nur nil-Schreiber), Bedingung davor: Erledigen, Parken, Löschen, Datumsänderung; Test für diesen Weg: LooseOrderTests (Completing clears the slot, Parking and deleting, A new due date clears the slot). Positive Werte schreibt erst die Folge-Spec (S2).

## Verdict
VERDICT: VERIFIED
Alle acht ACs belegt (Code und Testausgabe); nur zwei LOW-Randfälle (NaN, Enrichment-Datum), beide ohne Spec-Verstoß.

## Geprüfte Dateien

- sha256:8e1bd0a65ee0c18cbfe7931734281f0b4fb0c07ff215a4256395ed68c818027b  Shared/Enrichment/EnrichmentCoordinator.swift
- sha256:9278c6f63ef90135a6c42ab3e30cad98dd4a7b53826b7af07bcd01c03fec4f2c  Shared/Models/TaskItem.swift
- sha256:c3f84a316ad5aaf7214de5272890d21ad1d7f13cbf4c5cb79c908e4bdc09fbef  Shared/Models/ViewRules.swift
- sha256:d6beaa0209d36005eccf4f2092e8b4cb5c251adb744a6944a90bc0d8942c646e  Shared/Services/FieldCodec.swift
- sha256:914f8bb4e24c829fe0580b54acf2508af54fc6203bf4cf8fc0db42e681ae508f  Shared/Services/TaskActions.swift
- sha256:797f33aee5378740a1e5a87c2c90c00af707ee02c4efdbe9ac5197f82ac668e0  cloudkit/schema.ckdb

## Prüfbasis

- base: c5c68eb7e39f5002062d27301feaab430fa00e13
- blob:515c033a3b05edead06ba53dd94992c821da678a  Shared/Enrichment/EnrichmentCoordinator.swift
- blob:0a526fa21895b91d296328bbbc81c31b7706888a  Shared/Models/TaskItem.swift
- blob:f3a13798870bea52b11fc572ad5263a0833b35d2  Shared/Models/ViewRules.swift
- blob:14888a51c8016fcb4958d604d53f8ef673192331  Shared/Services/FieldCodec.swift
- blob:3091a1e5c5e4d50ef3bba6a618b2c6c26fcb532e  Shared/Services/TaskActions.swift
- blob:364273f84557deeb66161a3bf956e433d279eb23  cloudkit/schema.ckdb
- fp:e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855  Shared/Enrichment/EnrichmentCoordinator.swift
- fp:127a7d2f2ffc0d7a3e01cfdb04ee6f99f5e81ea11c9e6fd73ef64a1a6899b3ba  Shared/Models/TaskItem.swift
- fp:23a8e01430f7ede52c099bc8095ef2d5b1350dc8ab41bf6e4ddbab19c749dc7e  Shared/Models/ViewRules.swift
- fp:6777f455b24a52cfa3b77c494628b13e032dd916f9270c1de36648f8ab8f469d  Shared/Services/FieldCodec.swift
- fp:dc7ec34e2b86e5741b48d80814dbba745b235f0cdfc2215d5dc66d75d43272c6  Shared/Services/TaskActions.swift
- fp:4c261c5ea2ae808799076bad831c7e410388559439e35ce998aabd74d4c62c39  cloudkit/schema.ckdb

## Geprüfte Dateien

- sha256:8e1bd0a65ee0c18cbfe7931734281f0b4fb0c07ff215a4256395ed68c818027b  Shared/Enrichment/EnrichmentCoordinator.swift
- sha256:9278c6f63ef90135a6c42ab3e30cad98dd4a7b53826b7af07bcd01c03fec4f2c  Shared/Models/TaskItem.swift
- sha256:c3f84a316ad5aaf7214de5272890d21ad1d7f13cbf4c5cb79c908e4bdc09fbef  Shared/Models/ViewRules.swift
- sha256:d6beaa0209d36005eccf4f2092e8b4cb5c251adb744a6944a90bc0d8942c646e  Shared/Services/FieldCodec.swift
- sha256:914f8bb4e24c829fe0580b54acf2508af54fc6203bf4cf8fc0db42e681ae508f  Shared/Services/TaskActions.swift
- sha256:797f33aee5378740a1e5a87c2c90c00af707ee02c4efdbe9ac5197f82ac668e0  cloudkit/schema.ckdb

## Prüfbasis

- base: c5c68eb7e39f5002062d27301feaab430fa00e13
- blob:515c033a3b05edead06ba53dd94992c821da678a  Shared/Enrichment/EnrichmentCoordinator.swift
- blob:0a526fa21895b91d296328bbbc81c31b7706888a  Shared/Models/TaskItem.swift
- blob:f3a13798870bea52b11fc572ad5263a0833b35d2  Shared/Models/ViewRules.swift
- blob:14888a51c8016fcb4958d604d53f8ef673192331  Shared/Services/FieldCodec.swift
- blob:3091a1e5c5e4d50ef3bba6a618b2c6c26fcb532e  Shared/Services/TaskActions.swift
- blob:364273f84557deeb66161a3bf956e433d279eb23  cloudkit/schema.ckdb
- fp:e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855  Shared/Enrichment/EnrichmentCoordinator.swift
- fp:127a7d2f2ffc0d7a3e01cfdb04ee6f99f5e81ea11c9e6fd73ef64a1a6899b3ba  Shared/Models/TaskItem.swift
- fp:23a8e01430f7ede52c099bc8095ef2d5b1350dc8ab41bf6e4ddbab19c749dc7e  Shared/Models/ViewRules.swift
- fp:6777f455b24a52cfa3b77c494628b13e032dd916f9270c1de36648f8ab8f469d  Shared/Services/FieldCodec.swift
- fp:dc7ec34e2b86e5741b48d80814dbba745b235f0cdfc2215d5dc66d75d43272c6  Shared/Services/TaskActions.swift
- fp:4c261c5ea2ae808799076bad831c7e410388559439e35ce998aabd74d4c62c39  cloudkit/schema.ckdb
