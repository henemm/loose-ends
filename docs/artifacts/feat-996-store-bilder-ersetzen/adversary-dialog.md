# Adversary Dialog — feat-996-store-bilder-ersetzen
Spec: docs/specs/feat-996-store-bilder-ersetzen.md
Datum: 2026-11-30 09:42

## Checkliste
- [x] **AC-1:** Given Bilder in der Bibliothek, When `platzieren` läuft, Then gelten `PREPARE_FOR_SUBMISSION` und `APPROVED` als bereit, jeder andere Zustand ist Fatal mit Zustandsnamen vor jedem Schreiben, und `wait_ready` nach frischem Hochladen wartet unverändert nur auf `PREPARE_FOR_SUBMISSION`. Belegt durch `test_ready_states_are_prepare_and_approved`.
- [x] **AC-2:** Given zwei Dateien mit gleichem Namen und verschiedenen Bytes, When `hochladen` und `platzieren` den Plan bilden, Then lautet der Bildname `<sprache>-<gerät>-<datei ohne .png>-<sha256 der Bytes, erste 8 Hex>`, `hochladen` legt bei neuem Namen ein neues Bild an, und Bilder mit altem Namen (ohne Prüfsumme oder Dublette ` (n)`) werden weder wiederverwendet noch angefasst und gelten als fremd. Belegt durch `test_reference_name_carries_sha256_prefix`.
- [x] **AC-3:** Given `lesen` mit fehlender Plan-Datei, When es läuft, Then endet es mit Ausgang 0, ruft nur GET und meldet die Datei als fehlend; `hochladen` und `platzieren` brechen bei fehlender Datei vor jedem Schreiben ab. Belegt durch `test_lesen_tolerates_missing_files`.
- [x] **AC-4:** Given `Client.delete`, When Apple 204, 404 oder einen anderen Fehler liefert, Then ergibt das `True`, `False` (schon weg) und `Fatal` ohne Token und Antworttext. Belegt durch `test_client_delete_handles_404_and_errors`.
- [x] **AC-5:** Given das Argument `ersetzen`, When `main` mit `lesen` oder `hochladen` oder mit falscher Argumentfolge aufgerufen wird, Then Ausgang 2 ohne Aufruf gegen Apple; mit `platzieren` (auch `de`) läuft es mit gesetztem Schalter. Belegt durch `test_ersetzen_argument_only_for_platzieren`.
- [x] **AC-6:** Given fremder Bestand in der Ziel-Lokalisierung, When `platzieren` ohne `ersetzen` läuft, Then bricht es vor jedem Nicht-GET-Aufruf ab, nennt alle fremden Platzierungen und löscht nie; ein doppelt platziertes Plan-Bild bleibt auch mit `ersetzen` Fatal. Belegt durch `test_without_switch_foreign_aborts_naming_all_and_never_deletes`.
- [x] **AC-7:** Given Bestand plus fehlende Plan-Bilder übersteigt in einer Gruppe `maxCount`, When `platzieren … ersetzen` läuft, Then Fatal mit Gruppe und Zahlen vor dem ersten Schreiben. Belegt durch `test_capacity_aborts_before_any_write`.
- [x] **AC-8:** Given alte Platzierungen in der Ziel-Lokalisierung der bearbeitbaren Version, When `platzieren … ersetzen` läuft, Then legt es die fehlenden Plan-Platzierungen an, wartet auf `ACTIVE` oder `PARENT_*`, löscht erst danach genau die fremden Platzierungen aus der Liste dieser Lokalisierung, ordnet nur bei Abweichung und prüft gegen; kein `DELETE` trifft ein Bibliotheksbild, eine andere Sprache, Plattform oder Version. Belegt durch `test_replace_order_and_scope_of_deletes`.
- [x] **AC-9:** Given `platzieren de`, When es läuft, Then wird de-DE der bearbeitbaren Version beschrieben und die andere Sprache nur gelesen; ihre Platzierungs-IDs je Zielgruppe in Reihenfolge sind vor und nach dem Lauf gleich, sonst Fatal (für `en` umgekehrt mit de-DE). Belegt durch `test_place_de_and_other_language_unchanged`.
- [x] **AC-10:** Given eine `READY_FOR_SALE`-Version der Plattform, When `platzieren` läuft, Then liest es vor dem ersten Schreiben und nach dem Lauf nur mit GET deren Platzierungen der Zielgruppen in der Ziel-Lokalisierung und bricht bei jeder Abweichung ab; ohne solche Version gibt es einen Hinweis. Belegt durch `test_live_guard_reads_before_and_after_and_aborts_on_difference`.
- [x] **AC-11:** Given ein abgeschlossener Lauf, When `platzieren … ersetzen` erneut läuft, Then entsteht weder POST noch `DELETE` noch Ordnungsauftrag und die Gegenprobe ist grün. Belegt durch `test_second_run_with_switch_changes_nothing`.
- [x] **AC-12:** Given die Workflow-Datei, When sie geprüft wird, Then bietet sie die boolesche Eingabe `ersetzen` (Standard aus), hängt `ersetzen` nur bei gesetzter Eingabe an, lässt `de` wählbar, führt die Python-Tests zuerst aus, gibt den Schlüssel nie aus, trägt `concurrency` ohne `cancel-in-progress` und beschreibt im Kopf `ersetzen` statt „nie löschen“. Belegt durch `test_workflow_offers_ersetzen`.
- [x] **AC-13:** Given die Änderung berührt nur `scripts/`, `.github/workflows/`, `CLAUDE.md` und `docs/`, When der Schnitt abgenommen wird, Then endet die Abnahme nach Stufe 2 mit dem Satz „Kein Pfad der Geräteliste berührt.“; `python3 -m unittest scripts/test_asc_store_images.py` und die übrigen Skript-Tests (`test_asc_header_upload.py`, `test_asc_version_texts.py`, `test_asc_store_probe.py`) sind grün, und die Zeile zu `asc-store-images.yml` in `CLAUDE.md` nennt `ersetzen`, `de` erlaubt, Löschen nur von Platzierungen der bearbeitbaren Version, nie einreichen, nie Bibliotheksbilder löschen. Belegt durch Dateiliste des Diffs, die Testläufe und die Textstelle in `CLAUDE.md`.

## Dialog

### Runde 1
**Adversary:** Beweisforderung je AC. Testlauf: `python3 -m unittest scripts/test_asc_store_images.py scripts/test_asc_header_upload.py scripts/test_asc_version_texts.py scripts/test_asc_store_probe.py` ergibt `Ran 114 tests ... OK`; `python3 scripts/run_script_tests.py` ergibt `58 Module, 0 rot` (Exit 0). Kein Test übersprungen.
**Implementierer (Belege aus dem Code):**
- AC-1 Code reference: scripts/asc_store_images.py:43 (`READY_STATES`), :164 (Positivliste, Fatal mit Zustandsnamen); `wait_ready` in asc_header_upload.py unverändert (nur READY). CONFIRMED.
- AC-2 Code reference: scripts/asc_store_images.py:46 (`with_digest`, sha256[:8]); preflight setzt den Namen nach Dateiprüfung. Alte Namen passen nie auf Plan-Namen, gelten als fremd. CONFIRMED.
- AC-3 Code reference: scripts/asc_store_images.py:196 (`lesen` meldet `datei fehlt`, nur GET); preflight bricht bei fehlender Datei vor Schreiben ab. CONFIRMED.
- AC-4 Code reference: scripts/asc_header_upload.py:198 (`Client.delete`: 404 über `__cause__` gleich False, sonst Fatal; `send` nennt nur Verb, Pfad ohne Query, Code). CONFIRMED.
- AC-5 Code reference: scripts/asc_store_images.py:391 (`ersetzen` nur bei `platzieren` und als letztes Argument). Von mir geprüft: `lesen en ersetzen`, `platzieren en ersetzen ersetzen`, `platzieren en ios ersetzen extra` ergeben alle Ausgang 2 (Plattform `ersetzen` bzw. len(rest)>1). CONFIRMED.
- AC-6 Code reference: scripts/asc_store_images.py:228 (`check_existing`: ohne Schalter Fatal mit allen Fremden vor jedem Schreiben; Dublette eines Plan-Bildes immer Fatal). CONFIRMED.
- AC-7 Code reference: scripts/asc_store_images.py:243 (`check_capacity`, Bestand inkl. Fremder plus fehlende; Aufruf in `platzieren` vor `create_missing`). CONFIRMED.
- AC-8 Code reference: scripts/asc_store_images.py:349 (`delete_foreign`, Pfad `PLACEMENTS/<id>` nur mit IDs aus `check_existing`, also aus `read_group` der Ziel-Lokalisierung) und :356 (Reihenfolge: anlegen, `wait_placements`, löschen, ordnen, `verify`). Test prüft Aufrufreihenfolge und dass DELETE-Menge exakt die alten IDs der Ziel-Lokalisierung ist. CONFIRMED.
- AC-9 Code reference: scripts/asc_store_images.py:333 (`verify` vergleicht IDs der anderen Sprache und der veröffentlichten Version); `main` weist `de` nicht mehr ab. CONFIRMED.
- AC-10 Code reference: scripts/asc_store_images.py:258 (`published`: höchste READY_FOR_SALE-Nummer, Hinweis ohne Version; nur GET, vor dem ersten Schreiben in `platzieren`, nach dem Lauf in `verify`). CONFIRMED.
- AC-11 Code reference: scripts/asc_store_images.py:356 (zweiter Lauf: `create_missing` überspringt Platziertes, `foreign` leer, `order_groups` nur bei Abweichung). Teilabbruch-Szenario im Test belegt. CONFIRMED.
- AC-12 Code reference: .github/workflows/asc-store-images.yml:79 (`set --`, `ersetzen` nur bei `"$ERSETZEN" = "true"`, `"$@"` unquotiert gefährlich nur wenn nicht gesetzt; Schlüssel nur in Datei, `trap` löscht). Eingabe boolean, Standard false, `concurrency` ohne cancel-in-progress. CONFIRMED.
- AC-13 Code reference: CLAUDE.md:142 (Zeile nennt `ersetzen`, `de` oder `en`, nur fremde Platzierungen der bearbeitbaren Version, nie einreichen, nie Bibliotheksbild). Diff berührt nur scripts/, .github/workflows/, CLAUDE.md, docs/. Kein Pfad der Geräteliste berührt. CONFIRMED.
- Tests: Code reference: scripts/test_asc_store_images.py:1195 (`test_replace_order_and_scope_of_deletes`), :1144, :1305.

### Runde 2
**Adversary (Nachbohren):**
1. Kann ein DELETE etwas anderes treffen? Der einzige Aufrufer ist `delete_foreign`, gespeist aus `check_existing` über `current`, gelesen mit `read_group(loc_id der Ziel-Lokalisierung)` mit Filter Screenshot-Typ und Zielgruppen. Bibliotheksbilder (`/appAssetLibraryImages`) werden nie gelöscht, andere Sprache und veröffentlichte Version nur über `placement_ids` gelesen. Nicht zu brechen. Rest-Risiko, im Spec benannt: Koppelt Apple Platzierungen version-übergreifend, fängt der Wächter das erst nach dem Löschen (nicht vorab verhinderbar, Spec Risiko 2).
2. Ohne `ersetzen` Löschen? `foreign and not ersetzen` ist Fatal vor `create_missing`; `delete_foreign` mit leerer Liste ohne Schalter nicht erreichbar mit Inhalt. Nicht zu brechen.
3. Reihenfolge: Kapazität (:243), beide Wächter (`guards` inkl. `published`) laufen vor `create_missing`; `verify` danach. Lookup-Fehler bei `published` ist vor dem Schreiben Fatal (sicher).
4. Abbruch mitten im Lauf: vor Löschen (Warte-Fatal) ist nichts gelöscht, Rerun legt nichts doppelt an, Kapazität zählt Bestand inklusive schon angelegter. Abbruch während des Löschens: Rerun löscht Rest, 404 gleich `schon weg`. Bei fremder Platzierung ohne bekannten Besitzer (Name None) wird sie als fremd gelistet und gelöscht, liegt aber in der Ziel-Lokalisierung (in Scope).
5. Quoting: `set -- ersetzen` und `"$@"` korrekt, Eingaben nur über env, `ersetzen=true` bei `lesen` führt zu Ausgang 2 (fail safe). Schlüssel wird nirgends ausgegeben.
6. Fehlermeldung `Client.delete`: aus `send`, ohne Token, Antworttext, Query. Test belegt.
**Implementierer:** keine Gegenbeispiele gefunden; Gesamtlauf grün.

Randbemerkung (kein Finding höher als LOW): Finding F001 LOW, Code reference: .github/workflows/asc-store-images.yml:64, der Schritt `Script tests` und der pull_request-Trigger führen nur `test_asc_store_images.py` aus, nicht `test_asc_header_upload.py` (Ort von `Client.delete`; `delete` ist aber in test_asc_store_images abgedeckt). Spec fordert nur "Python-Tests zuerst". Kein Blocker.

Finding:
  ID: F001
  Severity: LOW
  Category: anti_pattern
  Code reference: .github/workflows/asc-store-images.yml:64
  Description: Der Testschritt führt nur test_asc_store_images.py aus; Änderungen an asc_header_upload.py lösen den Test dieser Datei im Workflow nicht aus (Pfadfilter listet sie ggf. nicht).
  Spec requirement: AC-12 — Python-Tests zuerst
  Conflict: schwach; AC-12 erfüllt, Abdeckung von Client.delete liegt dennoch in test_asc_store_images.py.
  Remediation: optional test_asc_header_upload.py im Schritt ergänzen.

## Herkunft der Vorbedingungen

Kein Sprachprofil konfiguriert (`precondition_origins.default_lang`). Manuell geprüft: Das Löschen (`Client.delete`) ist nur aus `delete_foreign` (scripts/asc_store_images.py:349) erreichbar; Bedingung davor: `ersetzen` gesetzt, Vorabprüfung, Kapazität und Wächter grün, neue Platzierungen ACTIVE/PARENT_*. Test für diesen Weg: `test_replace_order_and_scope_of_deletes` und `test_second_run_with_switch_changes_nothing`.

## Testausgabe (gekürzt)

```
python3 -m unittest scripts/test_asc_store_images.py scripts/test_asc_header_upload.py scripts/test_asc_version_texts.py scripts/test_asc_store_probe.py
Ran 114 tests in 45.127s
OK
python3 scripts/run_script_tests.py
58 Module, 0 rot
```

## Verdict

VERDICT: VERIFIED

Tests: 114 bestanden (plus 58 Skript-Module grün), 0 fehlgeschlagen, 0 übersprungen.
Checklist: 13/13 points proven. Regressions: keine gefunden. Ein LOW-Finding (F001), kein Blocker.
Code reference: scripts/asc_header_upload.py:198
Code reference: scripts/asc_store_images.py:356
Code reference: .github/workflows/asc-store-images.yml:79
Code reference: CLAUDE.md:142
Code reference: scripts/test_asc_store_images.py:1195

## Geprüfte Dateien

- sha256:9b9e76a1ad0d037e61cbf95c9261ee691b25211516316fe720f74386ecfa1740  .github/workflows/asc-store-images.yml
- sha256:4a870cca169d601d677f7c6ce55579711722498e0c6525a9b337c353367aaee0  CLAUDE.md
- sha256:53ab674bf0c6aee2770349d629903792d15404ac02984b053f673f113cc30ef0  scripts/asc_header_upload.py
- sha256:cd92a075ad421e2fca8dd31cd58f63a1100da972d12bc3e3eef85a22710d0cbd  scripts/asc_store_images.py
- sha256:75510a051be82a71a5a4e1f0ddf75c6f93cde1602a03b7964904b001d385048c  scripts/test_asc_store_images.py

## Prüfbasis

- base: 6a7caa08b6250867c5f790821ddc4402579d069b
- blob:3557c4585c93161ee9d3f1fdf9a2a001565fe26e  .github/workflows/asc-store-images.yml
- blob:1516a80b07a660739995c52d8172eb923d0cf087  CLAUDE.md
- blob:8d8aa34e8a26575c1bb08c976622fc7ff763d672  scripts/asc_header_upload.py
- blob:6cdbeb39a385ae3916a7661c6731ca8ad59ff335  scripts/asc_store_images.py
- blob:8201b368b6f854d74776561540fccc0fc8ab0f09  scripts/test_asc_store_images.py

## Geprüfte Dateien

- sha256:9b9e76a1ad0d037e61cbf95c9261ee691b25211516316fe720f74386ecfa1740  .github/workflows/asc-store-images.yml
- sha256:4a870cca169d601d677f7c6ce55579711722498e0c6525a9b337c353367aaee0  CLAUDE.md
- sha256:53ab674bf0c6aee2770349d629903792d15404ac02984b053f673f113cc30ef0  scripts/asc_header_upload.py
- sha256:cd92a075ad421e2fca8dd31cd58f63a1100da972d12bc3e3eef85a22710d0cbd  scripts/asc_store_images.py
- sha256:75510a051be82a71a5a4e1f0ddf75c6f93cde1602a03b7964904b001d385048c  scripts/test_asc_store_images.py

## Prüfbasis

- base: 6a7caa08b6250867c5f790821ddc4402579d069b
- blob:3557c4585c93161ee9d3f1fdf9a2a001565fe26e  .github/workflows/asc-store-images.yml
- blob:1516a80b07a660739995c52d8172eb923d0cf087  CLAUDE.md
- blob:8d8aa34e8a26575c1bb08c976622fc7ff763d672  scripts/asc_header_upload.py
- blob:6cdbeb39a385ae3916a7661c6731ca8ad59ff335  scripts/asc_store_images.py
- blob:8201b368b6f854d74776561540fccc0fc8ab0f09  scripts/test_asc_store_images.py

## Geprüfte Dateien

- sha256:9b9e76a1ad0d037e61cbf95c9261ee691b25211516316fe720f74386ecfa1740  .github/workflows/asc-store-images.yml
- sha256:4a870cca169d601d677f7c6ce55579711722498e0c6525a9b337c353367aaee0  CLAUDE.md
- sha256:53ab674bf0c6aee2770349d629903792d15404ac02984b053f673f113cc30ef0  scripts/asc_header_upload.py
- sha256:cd92a075ad421e2fca8dd31cd58f63a1100da972d12bc3e3eef85a22710d0cbd  scripts/asc_store_images.py
- sha256:75510a051be82a71a5a4e1f0ddf75c6f93cde1602a03b7964904b001d385048c  scripts/test_asc_store_images.py

## Prüfbasis

- base: 6a7caa08b6250867c5f790821ddc4402579d069b
- blob:3557c4585c93161ee9d3f1fdf9a2a001565fe26e  .github/workflows/asc-store-images.yml
- blob:1516a80b07a660739995c52d8172eb923d0cf087  CLAUDE.md
- blob:8d8aa34e8a26575c1bb08c976622fc7ff763d672  scripts/asc_header_upload.py
- blob:6cdbeb39a385ae3916a7661c6731ca8ad59ff335  scripts/asc_store_images.py
- blob:8201b368b6f854d74776561540fccc0fc8ab0f09  scripts/test_asc_store_images.py
