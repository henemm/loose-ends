# Adversary Dialog — ci-1037-imac-signieren
Spec: docs/specs/ci/ci-1037-imac-signieren.md
Datum: 2026-12-02 09:11

## Checkliste
- [x] **AC-1:** `prepare` setzt die Benutzer-Suchliste auf den Job-Schlüsselbund plus die gesicherte Liste ohne den Anmelde-Schlüsselbund, der Standard bleibt der Job-Schlüsselbund (Test 1).
- [x] **AC-2:** Die Sicherung enthält den Anmelde-Schlüsselbund, und `restore` stellt Liste und Standard exakt wieder her (Tests 2, 5).
- [x] **AC-3:** `heal` hängt einen fehlenden Anmelde-Schlüsselbund wieder an, lässt fremde Einträge stehen und ändert nichts, wenn alles stimmt; auch `restore` ohne Sicherung heilt so (Tests 3, 4, 6).
- [x] **AC-4:** Der Anmelde-Schlüsselbund wird nie entsperrt, beschrieben, mit `set-keychain-settings` geändert oder gelöscht (Test 7).
- [x] **AC-5:** Alle Skripttests grün über `scripts/run_script_tests.py`, einschließlich der bestehenden Tests zu Schrittnamen und Reihenfolge in `testflight.yml`.
- [x] **AC-6:** `docs/reference/testflight.md` beschreibt das Fenster ohne Anmelde-Schlüsselbund in der Suchliste und enthält den Satz „Lesen geht weiter“ nicht mehr in alter Form.

## Dialog

### Runde 1
**Adversary:** Beweis je Punkt verlangt, Tests selbst gelaufen: `python3 scripts/run_script_tests.py` = 60 Module, 0 rot; `python3 scripts/test_ci_job_keychain.py` = 23 Tests OK. Nachgebautes `security`, keine echten Aufrufe.
- AC-1: Code reference: scripts/ci_job_keychain.sh:75-78 (Sicherung vollstaendig, Liste ohne `$LOGIN`), :85-86 (Liste = Job + Rest, Standard = Job). Test: scripts/test_ci_job_keychain.py:238 `test_prepare_list_excludes_login` (Liste `[job, other]`), :151. Eigene Probe: leere Suchliste, nur le-job-Eintraege, Login doppelt: prepare gibt immer `[job, ...]` ohne Login, rc 0.
- AC-2: Code reference: scripts/ci_job_keychain.sh:75 (Backup nach heal, enthaelt Login), :93-97 (restore setzt Standard und Liste aus Backup). Test: scripts/test_ci_job_keychain.py:248 und :272. Eigene Probe: Login doppelt `[login,o,login]` kommt exakt zurueck; Pfade mit Leerzeichen kommen exakt zurueck (Zeilenvergleich).
- AC-3: Code reference: scripts/ci_job_keychain.sh:58-66 (has_login, Anhaengen hinten, schreibt nur bei dropped oder fehlendem Login). Tests: scripts/test_ci_job_keychain.py:256, :264, :284. Eigene Probe: leere Liste, nur Job, fehlender Standard: heal setzt `[login]`; restore ohne Sicherung heilt. Fremde Eintraege bleiben (test :215).
- AC-4: Code reference: scripts/ci_job_keychain.sh:80-84 (unlock/set-keychain-settings/delete nur auf `$JOB_KEYCHAIN`), :98-103 (delete nur le-job-*). Test: scripts/test_ci_job_keychain.py:167. Eigene Probe: das Aufrufprotokoll nach prepare+restore enthaelt keinen Login-Pfad ausser in list-keychains/default-keychain.
- AC-5: Code reference: scripts/test_ci_job_keychain.py:340 (Schrittreihenfolge), :353, :365. run_script_tests.py: 60 Module, 0 rot (Ausgabe in docs/artifacts/ci-1037-imac-signieren/test-run-output.txt).
- AC-6: Code reference: docs/reference/testflight.md:461-466 (Fenster ohne Login, heal haengt an), :471-473 (Plan B); `grep "Lesen geht weiter"` findet nichts; Test scripts/test_ci_job_keychain.py:376.
- Randfall prepare zweimal ohne restore (anderer GITHUB_JOB): heal laeuft zuerst (:70-74), haengt Login hinten an, Backup enthaelt Login, restore stellt Standard, Inhalt der Liste und loescht beide Job-Schluesselbuende (keine Reste). Ergebnis: Login geht nicht verloren. Nur die Reihenfolge wird `[o, login]` statt `[login, o]` (heal haengt hinten an, so spezifiziert).
- Randfall Abbruch zwischen create-keychain und list-keychains (Sicherung da, Liste/Standard unveraendert), und Abbruch nach list-keychains vor default-keychain: restore stellt jeweils Login-Standard und Liste her, Job-Schluesselbund geloescht.
**Implementierer:** Spec-konform, keine Aenderung noetig.

Finding:
  ID: F001
  Severity: LOW
  Category: edge_case
  Code reference: scripts/ci_job_keychain.sh:96-97, :108-112
  Description: restore meldet ein fehlgeschlagenes `list-keychains -s` nur als `::warning::`; die Endpruefung (:109) prueft nur den Standard, nicht, ob der Anmelde-Schluesselbund wieder in der Suchliste steht. Schlaegt das Zuruecksetzen der Liste fehl, bleibt die Liste ohne Login, der Lauf ist gruen; erst der heal des naechsten prepare repariert das.
  Spec requirement: AC-2 — restore stellt Liste und Standard exakt wieder her
  Conflict: Rest-Luecke nur bei einem Fehler von `security` selbst (nicht reproduzierbar mit dem Nachbau ausser durch Fehlerinjektion); die Selbstheilung faengt es ab, daher kein Blocker.
  Remediation: Optional nach restore pruefen, dass `$LOGIN` in `current_list` steht, sonst `heal` aufrufen.

Finding:
  ID: F002
  Severity: LOW
  Category: edge_case
  Code reference: scripts/test_ci_job_keychain.py:238-296
  Description: Keine Tests fuer prepare zweimal ohne restore, leere Suchliste, doppelten Login-Eintrag, Pfade mit Leerzeichen. Eigene Wegwerf-Proben (Scratchpad probe.py) zeigen korrektes Verhalten.
  Spec requirement: AC-3 — heal/restore heilen jeden Zustand
  Conflict: Verhalten stimmt, aber nicht durch Tests abgesichert.
  Remediation: Test fuer prepare;prepare;restore ergaenzen (Login in der Sicherung der zweiten Runde).

### Runde 2
**Adversary:** Nachgehakt: (a) Kann die zweite Sicherung den Login verlieren? Nein: scripts/ci_job_keychain.sh:73 `heal` vor :75 Sicherung, Probe bestaetigt Login als letzter Eintrag der Sicherung. (b) Fremder Standard, der existiert (nicht stale): heal rührt ihn nicht an (:40-45), Sicherung haelt ihn, restore setzt ihn zurueck, danach schlaegt die Endpruefung :109 an (bestehendes Verhalten, nicht neu). (c) Login-Pfad wird per String verglichen (:58, :77); weicht `$HOME` textlich von der Ausgabe von `security` ab, wuerde der Login nicht erkannt: heal haengte ihn doppelt an, prepare liesse ihn in der Liste. Das ist dieselbe Annahme wie bei is_stale_default (:40) seit #839 und wird in AC-1..3 nicht verlangt anders; auf dem iMac liefert `security` den Pfad `/Users/<hem>/Library/Keychains/login.keychain-db`. Nicht widerlegbar ohne echten Lauf (Belege der Spec), daher nur Hinweis. (d) Doku-Satz „benutzerweit; aus ssh und Runner gesperrt“ stimmt zum Code (list-keychains -d user).
**Implementierer:** Keine weitere Aenderung. Reale Wirkung (xcodebuild waehlt Job-Identitaet) zeigt nur der echte Lauf auf dem iMac, nicht dieser Test.

Confirmation:
  AC: AC-6
  Code reference: docs/reference/testflight.md:461
  Evidence: Fenster ohne Anmelde-Schluesselbund beschrieben, kein 'Lesen geht weiter'.
  Status: CONFIRMED

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`); reiner Shell-/CI-Umbau, keine Feld-Schreibstellen im Produktcode. Verdaechtige Zeilen: keine.

## Verdict

VERDICT: VERIFIED

## Geprüfte Dateien

- sha256:d12a2a3f445846d4960a807a91d5925f379f079f69c156a715405f32e2b49bb9  docs/reference/testflight.md
- sha256:d96fe0745fd1d4ccab8065bdaa07080faf4f4a4e5ae447f01e2852727b7a4cda  scripts/ci_job_keychain.sh
- sha256:36c6d2e5535def23abc7dca19d51dc94df4a58dc3c2145914359a583b7160346  scripts/test_ci_job_keychain.py

## Prüfbasis

- base: 8a01a5197738053e82060cc3ce4b8090cc638b60
- blob:71a58ce83e792ea9ab4ec91a121047e4efb75574  docs/reference/testflight.md
- blob:99254832ec795e6bc61a975ce729339a69a6de83  scripts/ci_job_keychain.sh
- blob:f4a7467488b2ad5fd9410d206ffd90bb96f8061a  scripts/test_ci_job_keychain.py

## Geprüfte Dateien

- sha256:d12a2a3f445846d4960a807a91d5925f379f079f69c156a715405f32e2b49bb9  docs/reference/testflight.md
- sha256:d96fe0745fd1d4ccab8065bdaa07080faf4f4a4e5ae447f01e2852727b7a4cda  scripts/ci_job_keychain.sh
- sha256:36c6d2e5535def23abc7dca19d51dc94df4a58dc3c2145914359a583b7160346  scripts/test_ci_job_keychain.py

## Prüfbasis

- base: 8a01a5197738053e82060cc3ce4b8090cc638b60
- blob:71a58ce83e792ea9ab4ec91a121047e4efb75574  docs/reference/testflight.md
- blob:99254832ec795e6bc61a975ce729339a69a6de83  scripts/ci_job_keychain.sh
- blob:f4a7467488b2ad5fd9410d206ffd90bb96f8061a  scripts/test_ci_job_keychain.py
