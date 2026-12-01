# Adversary Dialog — fix-810-kopfbild-upload
Spec: docs/specs/fix-810-kopfbild-upload.md
Datum: 2026-12-01 09:40

## Checkliste
- [x] **Input:** `hochladen` mit Bildern in beliebigem Zustand in der Bibliothek.
- [x] **Output:** Wiederholungslauf nach Abbruch endet mit allen Bildern in `PREPARE_FOR_SUBMISSION` oder einer Fatal-Meldung mit Namen
- [x] **Side effects:** höchstens ein DELETE je Reservierung in `AWAITING_UPLOAD`; nie Platzierung, nie Einreichung.
- [x] **AC-1:** Given ein vorhandenes Bild in `PREPARE_FOR_SUBMISSION` oder `APPROVED` / When `upload` läuft / Then wird es übersprungen, ohne DELETE, POST oder PATCH für dieses Bild
- [x] **AC-2:** Given ein vorhandenes Bild in `UPLOAD_COMPLETE` / When `upload` läuft / Then wird `wait_ready` abgewartet, bis `PREPARE_FOR_SUBMISSION` erreicht ist, ohne DELETE und ohne neues POST für dieses Bild
- [x] **AC-3:** Given ein vorhandenes Bild in `AWAITING_UPLOAD` ohne Platzierung / When `upload` läuft / Then folgen in dieser Reihenfolge `GET …/placements`, `DELETE`, POST, Bytes, PATCH `uploaded: true`, Warten bis `PREPARE_FOR_SUBMISSION`, und die Ausgabe enthält `bild <name> war AWAITING_UPLOAD, Reservierung gelöscht, neu angelegt`
- [x] **AC-4:** Given ein Bild in `AWAITING_UPLOAD` mit mindestens einer Platzierung / When `upload` läuft / Then bricht es mit Fatal ab, bevor irgendein POST, DELETE oder PATCH dieses Laufs geschah, auch für die übrigen Bilder
- [x] **AC-5:** Given ein vorhandenes Bild in `FAILED`, `ARCHIVED` oder einem unbekannten Zustand / When `upload` läuft / Then bricht es mit Fatal ab, die Meldung nennt Bildname und Zustand, und vorher geschah kein Schreibaufruf
- [x] **AC-6:** Given mehr als ein Bild gleichen `referenceName` in der Bibliothek / When `upload` läuft / Then bricht es mit Fatal ab, die Meldung nennt Namen und Zustände, und vorher geschah kein Schreibaufruf
- [x] **AC-7:** Given das DELETE einer `AWAITING_UPLOAD`-Reservierung antwortet 404 / When `upload` läuft / Then gilt sie als schon weg, das Bild wird neu angelegt und der Lauf geht weiter
- [x] **AC-8:** Given das DELETE antwortet 409 / When `upload` läuft / Then bricht es mit Fatal ab, die Meldung beginnt mit dem Bildnamen, und das DELETE wird nicht wiederholt (genau ein Aufruf)
- [x] **AC-9:** Given `acceptsAssetCategories` für `PRODUCT_PAGE_HEADER_ASSET` ist leer oder fehlt, die Maße passen / When `upload` läuft / Then lautet die Meldung „Platzierungstyp PRODUCT_PAGE_HEADER_ASSET nennt keine akzeptierte Kategorie“ (nicht „Keine Spec …“), ohne Schreibaufruf
- [x] **AC-10:** Given ein Bild in `AWAITING_UPLOAD` im Store-Bilder-Skript / When `asc_store_images.upload` zweimal nacheinander läuft / Then heilt es dieselbe Funktion (Lauf 2 endet mit allen Bildern in `PREPARE_FOR_SUBMISSION`), jeder Fehler daraus ist mit `{name}: ` präfixiert, und `test_waiting_image_from_broken_run_fails_second_run` ist auf Heilen umgeschrieben
- [x] **AC-11:** Given beide Attrappen (`FakeClient`) / When ein DELETE für ein Bild in einem anderen Zustand als `AWAITING_UPLOAD` eintrifft / Then bricht die Attrappe den Test ab, damit kein Test ein Löschen anderer Zustände unbemerkt durchlässt
- [x] **AC-12:** Given die Docstrings beider Skripte und `CLAUDE.md` / When sie gelesen werden / Then nennen sie die eine Ausnahme vom Nie-Löschen (nur `AWAITING_UPLOAD`, ohne Platzierung)

## Dialog

### Runde 1
**Adversary:** Belegprüfung. Testlauf `python3 -m unittest scripts/test_asc_header_upload.py scripts/test_asc_store_images.py`: 75 Tests, OK, 0 übersprungen. Gespeicherter Gesamtlauf (test-run-output.txt): 59 Module, 0 rot. Eigener Gesamtlauf `run_script_tests.py` überschritt das 100-s-Limit des Prüfers (`test_sim_lock` allein 87 s); alle bis dahin gemeldeten Module waren `ok`.

Beleg je Punkt:
- Input und Output: `existing_images` behandelt jeden Zustand (bereit, UPLOAD_COMPLETE, AWAITING_UPLOAD, sonst Fatal), `reconcile_existing` heilt. Wiederholungslauf mit zwei Reservierungen (Probe 7) endete mit allen vier Bildern in PREPARE_FOR_SUBMISSION.
- AC-1: Ready-Zustände werden übersprungen, `reconcile_existing` gibt vor jedem Schreiben „vorhanden“ zurück. Test `test_ready_and_approved_images_are_skipped`.
- AC-2: Test `test_upload_complete_image_is_waited_for` prüft GET auf X1, keine DELETEs und kein POST.
- AC-3: Löschen erst nach `existing_images` (placements-GET), danach POST, PUT, PATCH, `wait_ready`. Die Meldung steht im Code, getestet in `test_awaiting_upload_image_is_deleted_and_recreated`.
- AC-4: Die Platzierungsprüfung läuft für alle Bilder in `existing_images`, vor der Schreibschleife. Probe 1 (frühes Bild AWAITING ohne Platzierung, spätes mit Platzierung): Fatal, `writes()` leer.
- AC-5: Probe 2 (spätes Bild FAILED): Fatal „dunkel-21x9: Bild ist FAILED, nichts geschrieben“, 0 Schreibaufrufe. Probe 5 (Zustand fehlt): Fatal mit Name, 0 Schreibaufrufe.
- AC-6: Probe 3 (spätes Duplikat): Fatal mit Namen und Zuständen, 0 Schreibaufrufe.
- AC-7: Probe 8 (DELETE 404): Lauf OK, 4 POSTs.
- AC-8: Probe 6 (DELETE 409): Fatal, Meldung beginnt mit „hell-16x9: “, genau 1 DELETE, nur DELETE als Schreibaufruf. Das Name-Präfix setzt `reconcile_existing` (try/except Fatal).
- AC-9: Probe 9 (placementTypes leer): Fatal mit der geforderten Meldung, 0 Schreibaufrufe. Der Check läuft vor `match_specs`.
- AC-10: `test_waiting_image_from_broken_run_heals_on_second_run` ersetzt den alten Fehlschlag-Test. `asc_store_images.upload` ruft dieselben `existing_images` und `reconcile_existing` auf, Fehler aus `wait_ready` sind mit `{name}: ` präfixiert.
- AC-11: Beide `FakeClient.delete` prüfen `state == "AWAITING_UPLOAD"` und das Pfadformat.
- AC-12: Docstrings beider Skripte und CLAUDE.md nennen die Ausnahme.

Code reference: scripts/asc_header_upload.py:91 (existing_images), :111 (reconcile_existing), :131 und :135 (upload mit Kategorie-Check), :164 (check_state), :264 (Client.delete)
Code reference: scripts/asc_store_images.py:3 (Docstring-Ausnahme), :141 (existing_images im Store-Upload), :157 (Meldung „ersetzt“)
Code reference: CLAUDE.md:145 (Ausnahme vom Nie-Löschen, nur AWAITING_UPLOAD ohne Platzierung)
Code reference: scripts/test_asc_header_upload.py:110 (FakeClient.delete bricht bei Nicht-AWAITING_UPLOAD ab)
Code reference: scripts/test_asc_store_images.py:255 (FakeClient.delete) und :525 (Heil-Test, AC-10)
Code reference: docs/specs/fix-810-kopfbild-upload.md:167 (AC-1) bis :189 (AC-12)
Code reference: docs/context/fix-810-kopfbild-upload.md:1
Code reference: docs/briefings/fix-810-kopfbild-upload.md:1
Code reference: docs/artifacts/fix-810-kopfbild-upload/test-red-output.txt:1 (RED-Lauf vor der Implementierung)

**Implementierer:** Alle Belege liegen in Code und Tests. Die einzige Ausnahme vom Nie-Löschen ist `Client.delete` auf `AWAITING_UPLOAD` ohne Platzierung, abgesichert durch die Vorprüfung und die strengen Attrappen.

### Runde 2
**Adversary:** Gezielte Randfälle, eigene Proben im Scratchpad (`probe.py`) mit der Attrappe aus dem Test.
- Prüfreihenfolge für spätere Bilder: Die Proben 1, 2, 3 und 5 legen das schlechte Bild ans Ende und ein heilbares an den Anfang. Alle enden mit Fatal und 0 Schreibaufrufen. Es wird also alles vor dem ersten Schreiben geprüft.
- Platzierungs-GET schlägt fehl (Probe 4): Fatal, 0 Schreibaufrufe. Die Meldung trägt keinen Bildnamen, weil der Fehler direkt aus `client.get` kommt (`scripts/asc_header_upload.py:104`). Die Spec verlangt den Namen nur für DELETE 409, deshalb nur LOW.
- Abbruch zwischen DELETE und POST (Probe 7): Beim nächsten Lauf ist die Reservierung weg, der Status ist „neu“ und der Lauf legt neu an. Zwei Reservierungen heilen mit je genau einem DELETE.
- DELETE 409 wird nicht wiederholt (genau 1 Aufruf). Die Attrappe fängt Löschen anderer Zustände ab.
- Restrisiko: `wait_ready` für ein vorhandenes `UPLOAD_COMPLETE`-Bild kann erst in der Schleife nach früheren Schreibaufrufen auf FAILED laufen. Unvermeidbar (Zustandswechsel braucht Polling), nur GET, Fatal-Meldung trägt den Namen. Kein Verstoß gegen die Spec.
- Namen ohne `referenceName` (None) werden aus `names` nicht erfasst; unschädlich, sie passen nie zu einem Plan-Bild.
- `check_state` akzeptiert jetzt auch APPROVED, in der Spec begründet und im Test abgedeckt.
- Regressionen: Die übrigen Aufrufer von `Client.delete` (`delete_foreign`, `scripts/asc_store_images.py:353`) sind unverändert. Alle Tests beider Dateien und der gespeicherte Gesamtlauf sind grün.

Findings:
Finding:
  ID: F001
  Severity: LOW
  Category: edge_case
  Code reference: scripts/asc_header_upload.py:104
  Description: Schlägt der Platzierungs-GET in `existing_images` fehl, geht der Fatal des Clients ungepräfixt durch (ohne Bildname).
  Spec requirement: Output — Fatal-Meldung mit Namen (verbindlich nur für DELETE 409, AC-8)
  Conflict: Die Meldung nennt das betroffene Bild nicht. Geschrieben wurde nichts, betroffen ist nur die Diagnose.
  Remediation: Optional den GET in try/except Fatal einwickeln und mit `{name}: ` präfixieren. Blockiert nicht.

Confirmation:
AC: AC-1 bis AC-12, Input, Output, Side effects
Code reference: scripts/asc_header_upload.py:111
Evidence: Alle Punkte durch Tests und Proben belegt (siehe Runde 1 und 2).
Status: CONFIRMED

**Implementierer:** F001 ist kosmetisch und liegt außerhalb der ACs. Es wird nicht behoben.

## Herkunft der Vorbedingungen
kein Sprachprofil konfiguriert (`precondition_origins.default_lang`)

## Verdict
Tests: 75 passed (beide Testdateien), 0 failed, 0 übersprungen. Gesamtlauf `run_script_tests.py` laut test-run-output.txt: 59 Module, 0 rot.
Edge cases: Prüfreihenfolge, doppelte Namen, Zustand fehlt, GET-Fehler, DELETE 404 und 409, Abbruch zwischen DELETE und POST, mehrere Reservierungen — keine Spec-Verletzung. Einziger Befund F001 (LOW).
Regressions: keine
Checklist: 15/15 Punkte bewiesen (Input, Output, Side effects, AC-1 bis AC-12)

VERDICT: VERIFIED

## Geprüfte Dateien

- sha256:0116002e5c9d8c3f8140340d16d2aa80832cab2c828f3a4447c51fe3731d936a  CLAUDE.md
- sha256:4a0a4f8f3d29de2fdd59496a46ba53d9951b0e8f2d3fc770c5bfefdb82a9ceaa  docs/artifacts/fix-810-kopfbild-upload/test-red-output.txt
- sha256:962cd5335d8bc54083ed3da9aa3b0b2e1f721b7eb001198ca167fc133d2ae94f  docs/briefings/fix-810-kopfbild-upload.md
- sha256:d3e1561d0a215dc2e96869c7923d433d98cfd482c70c3a5da48d896e94878c7f  docs/context/fix-810-kopfbild-upload.md
- sha256:f7f5635ddfb491f28f9d789e018a3e019ec3f767693c5bfb4572b8c40f699a83  docs/specs/fix-810-kopfbild-upload.md
- sha256:d94822233dddbe2e875325f3f5fc110dc58eb9ebc07a9365aa97c5443631b8cc  scripts/asc_header_upload.py
- sha256:72b4cf02d00690b5ddcc7d7c85c3ffbda9ed0f3a75d0e7f09a06ba9dd03760c3  scripts/asc_store_images.py
- sha256:b1ece75733da899bc0fa35e67b693e32a7f856c6202a95a2bf1323c682e38c1b  scripts/test_asc_header_upload.py
- sha256:3940fe2b3efe37586d0a80bfbd8210a45e26282648f24fa3d98b843bcc86c44a  scripts/test_asc_store_images.py

## Prüfbasis

- base: 8e86c1677fd8677b63c7af4eca9b3471968a7c1c
- blob:aa725a73e46f662a9d6c4b38520aa84c193dfd34  CLAUDE.md
- blob:49673d8d0a17d0a3c1241901628d18fc51ea2712  docs/artifacts/fix-810-kopfbild-upload/test-red-output.txt
- blob:6f5b4538e838e50fa8151a531c953623aca941c7  docs/briefings/fix-810-kopfbild-upload.md
- blob:a0c3ff522437b8606948cb505d21a45f21d4ded8  docs/context/fix-810-kopfbild-upload.md
- blob:effd1f5b0a5a6445fa8696640241115fe1f1d4a1  docs/specs/fix-810-kopfbild-upload.md
- blob:8a52b62b8f05e893ea4cfcf3c4efe755f7600f23  scripts/asc_header_upload.py
- blob:1770bfdf1553cebb23c01f8eda7a7fe95ee3757d  scripts/asc_store_images.py
- blob:e02fe0843a3a9461b1aead535a45e45f0e71de53  scripts/test_asc_header_upload.py
- blob:49c0438278059be09f2668fde03dd033ea881ada  scripts/test_asc_store_images.py
