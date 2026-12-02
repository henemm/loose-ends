# Kontext: ci-1037-imac-signieren (#1037, #839 S3)

## Request Summary
TestFlight-Läufe auf dem eigenen Runner `imac` (Standard seit #839 S1) scheitern im Schritt „Archive“ mit
`codesign … errSecInternalComponent`. xcodebuild wählt die vorhandene Identität „Apple Development: … (986F8V7Y9Z)“
aus dem **Anmelde-Schlüsselbund** von `hem`; der steht in der Suchliste, ist aber gesperrt. Der Job-Schlüsselbund aus S2
(Standard + erster der Suchliste) kommt nicht zum Zug. Ziel (DoD #1037): Ein TestFlight-Lauf **ohne** Eingabe `runner`
ist grün (iOS + macOS `VALID`, „Was testen“ gesetzt), auf dem iMac mit Belegen A–D aus S2; Standard-Schlüsselbund,
Suchliste, Sperrzustand des Anmelde-Schlüsselbunds vorher = nachher; Anmelde-Schlüsselbund nie entsperrt oder beschrieben.

## Related Files
- `scripts/ci_job_keychain.sh` (110 Zeilen): `heal` / `prepare` / `restore`. `prepare` setzt die Suchliste auf
  `[Job, <bisherige Liste>]` – der Anmelde-Schlüsselbund bleibt drin. Hier sitzt die Änderung für Weg 1.
- `scripts/test_ci_job_keychain.py`: Tests mit einem `security`-Ersatz (`SECURITY=`), S2.
- `.github/workflows/testflight.yml`: Jobs `schema-check` (Z. 45), `upload` (Z. 79, prepare Z. 147, restore Z. 460),
  `upload-mac` (Z. 478, prepare Z. 525, restore Z. 713). Eingabe `runner` Standard `imac` (Z. 23–27).
- `docs/reference/testflight.md` ab Z. 434: Abschnitt „Eigener Runner auf dem iMac (#839)“, Schlüsselbund ab Z. 455.
- `docs/specs/` – S2-Spec (Name prüfen, `ci-839-*`); `docs/context/ci-839-s2-schluesselbund.md`.
- `scripts/imac_runner.sh` (install/status des Runners).
- CLAUDE.md, Abschnitt Ship (Satz zu `imac-testflight` und `runner=github`).

## Existing Patterns
- S2: Wegwerf-Schlüsselbund unter `$RUNNER_TEMP`, Sicherung von Standard und Liste, `restore` mit `if: always()`,
  `heal` räumt Reste abgebrochener Läufe. Weg 1 fügt sich hier ein: in `prepare` die Liste **ohne** Anmelde-Schlüsselbund
  setzen (nur Job + System bleibt implizit), `restore` stellt die gesicherte Liste wieder her.
- GitHubs eigene Anleitung „Sign Xcode applications“ setzt den Job-Schlüsselbund als **einzige** Benutzer-Suchliste
  (`security list-keychains -d user -s $KEYCHAIN_PATH`) und `set-key-partition-list -S apple-tool:,apple:` –
  dort für ein importiertes p12. Auf GitHub-Runnern legt `-allowProvisioningUpdates` das Zertifikat selbst an (#191).

## Befund auf dem iMac (2026-12-02, nur lesend per ssh)
- Suchliste `hem` (user): nur `login.keychain-db`; Standard: `login.keychain-db`.
- `hem` ist an der Konsole angemeldet (seit 23.11.), dazu ttys; der Anmelde-Schlüsselbund ist trotzdem gesperrt
  (S2: „User interaction is not allowed“).
- Runner läuft als `Runner.Listener --startuptype service` (LaunchAgent von `hem`).
- Auf dem iMac laufen zahlreiche `claude`-Prozesse (herdr-Sitzungen) als `hem`. **Die Suchliste ist eine
  Benutzer-Einstellung, nicht je Prozess** → Weg 1 wirkt im Fenster Archiv–Export auf alle Sitzungen von `hem`.
- `git config --global credential.helper` leer (Systemvorgabe von Apples git ist meist `osxkeychain`).

## Dependencies / Dependents
- Abhängig: Xcode 27 auf dem iMac, ASC-Key (`$RUNNER_TEMP`), `asc_cleanup_certs.py` (räumt „Created via API“-Zertifikate,
  #191) – bei Weg 1 entsteht je Lauf wieder ein neues Entwicklungszertifikat, wie auf GitHub-Runnern.
- Betroffen: jede andere Software von `hem` auf dem iMac, die im Fenster über die Suchliste Schlüsselbund-Einträge sucht
  (Claude-Anmeldung, gh/git `osxkeychain`, Safari usw.).

## Existing Specs
- S2-Spec #839 (Job-Schlüsselbund, Alternative B „eigener macOS-Benutzer“), Spike #1035 (Xcode Cloud).

## Risks
1. **Nebenwirkung auf andere Sitzungen:** Liest eine Claude- oder gh-Sitzung im Fenster (20–40 min) aus dem
   Anmelde-Schlüsselbund, findet sie nichts. Prüfen: Wo liegen Claude-, gh- und git-Zugangsdaten auf dem iMac? Da der
   Schlüsselbund ohnehin gesperrt ist, lesen sie wahrscheinlich schon heute nicht daraus – belegen, nicht annehmen.
2. **ACL/Partition-Liste:** Ob `codesign` den frisch von Xcode erzeugten Schlüssel im Job-Schlüsselbund ohne Dialog
   nutzen darf, ist offen; Ausweg `set-key-partition-list -S apple-tool:,apple:,codesign: -k <Job-Passwort>` nach dem
   Anlegen (Passwort bekannt), ggf. zwischen Zertifikats-Erzeugung und Signieren → evtl. zweistufig.
3. **Abbruch mitten im Fenster** (Runner tot, Rechner aus): Liste bleibt ohne Anmelde-Schlüsselbund bis zum nächsten
   `heal`. `heal` muss dann auch eine Liste **ohne** login reparieren (heute repariert es nur le-job-Einträge).
4. **Parallelität:** Nur ein Runner auf dem iMac → Jobs laufen nacheinander; zwei Läufe gleichzeitig gibt es nicht.
5. **Weg 3 (Standard zurück auf github)** ist risikolos und sofort wirksam, erfüllt die DoD „ohne Eingabe runner grün“
   allein, verschiebt aber das Ziel von #839 (iMac als Standard).

## Quellen
- Apple DTS: [Resolving errSecInternalComponent](https://developer.apple.com/forums/thread/712005),
  [718411](https://developer.apple.com/forums/thread/718411), [690923](https://developer.apple.com/forums/thread/690923)
- GitHub Docs: [Sign Xcode applications](https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications)
- Apple-Forum: [lokale Identität hat Vorrang vor cloud-verwalteter](https://developer.apple.com/forums/thread/774518)
- Apple-Forum: [LaunchDaemons und Schlüsselbund](https://developer.apple.com/forums/thread/685967)

## Analysis

**Type:** Bugfix (CI-Infrastruktur, eigener Runner). Ursache am Beleg-Lauf 46835469423 reproduziert (archive.log Z. 1121:
Identität aus dem gesperrten Anmelde-Schlüsselbund → `errSecInternalComponent`).

**Affected Files**
| Datei | Change | Grund |
|---|---|---|
| `scripts/ci_job_keychain.sh` | MODIFY (~15 LoC) | `prepare`: Suchliste = `[Job] + Sicherung ohne $LOGIN`; `heal`: fehlt login in der Liste, wieder anhängen; Kopfkommentar |
| `scripts/test_ci_job_keychain.py` | MODIFY (Test, ~40 LoC) | prepare ohne login; heal repariert Liste ohne login; restore ohne Sicherung; Liste vorher = nachher |
| `docs/reference/testflight.md` | MODIFY (~10 Z.) | Schlüsselbund-Absatz: im Fenster fehlt login in der Suchliste |
| `.github/workflows/testflight.yml` | unverändert (nur Plan B / Weg 3) | prepare/restore schon verdrahtet |

**Scope/Risk:** 3–4 Dateien, ~15 LoC Code. Risiko mittel: Benutzer-Suchliste von `hem` gilt für alle Prozesse.
Befund Nebenwirkung (2026-12-02, lesend): Anmelde-Schlüsselbund aus ssh/Runner-Sicht gesperrt; git-Systemhelfer
`osxkeychain`; gh liefert keinen keyring-Hinweis. Lesezugriffe aus Nicht-Konsolen-Sitzungen scheitern also schon heute;
im Fenster entfällt höchstens ein Entsperr-Dialog an der Konsole. Kein `security find-*` auf login (Dialog-Gefahr).

**Varianten (Schätzungen)**
| Variante | Code-LoC | Grün-Chance | Nebenwirkung | DoD / Ziel #839 |
|---|---|---|---|---|
| A: prepare ohne login (Weg 1) | ~15 | ~65 % | 20–40 min login nicht in der Liste | ja / ja |
| A+: A + Partition-Wächter im Hintergrund | ~40 | ~85 % | wie A | ja / ja |
| Weg 2: eigener macOS-Benutzer | Setup | – | keine | blockiert: braucht sudo (Passwort) |
| Weg 3: Standard `runner=github` | ~5 | ~95 % | keine | DoD ja / Ziel #839 aufgegeben (ADR-Entscheid #839 S1 fiele) |

**Technical Approach:** Variante A. Xcode erzeugt Zertifikat+Schlüssel selbst (Partition `apple:` → codesign darf ohne
Dialog, so auf GitHub-Runnern seit #191); `set-key-partition-list` vorab unmöglich (Schlüssel existiert erst im Archiv).
Beweis: echter TestFlight-Lauf ohne `runner` vom Zweig; Belege A–D, vorher/nachher Liste, Standard, Sperrzustand.
Rot → Log lesen: Identität aus Job-Schlüsselbund aber ACL/Dialog → Plan B (Wächter) einmal; Xcode nimmt weiter login →
Weg 3. Höchstens 2 rote Läufe, dann Weg 3 und PO-Frage, ob „iMac als Standard“ bleibt.
Abbruch im Fenster: Cancel/Timeout → `restore` (`if: always()`); Runner-Tod → nächstes `prepare`/`heal` repariert;
Runner-Job-Completed-Hook als mögliches Folge-Issue.

**Dependencies:** `asc_cleanup_certs.py` räumt das je Lauf neu erzeugte „Created via API“-Zertifikat (#191).

**Open Questions:** keine an den PO (rein technisch). Ob A ohne Partition-Wächter reicht, klärt erst der echte Lauf.

## Belege aus dem echten Lauf (Phase 7, 2026-12-02)

Lauf 46839950608 vom Zweig `ci/1037-imac-signieren`, **ohne** Eingabe `runner`, Ergebnis `success`, Bau 149.
Variante A reichte, Plan B (Partition-Wächter) war nicht nötig.

- **Beleg A:** „Production knows the CloudKit schema“, „Archive and upload (iOS)“ und „Archive and upload (macOS)“ liefen auf
  dem Runner `imac`, alle `success`; beide „Confirm Apple processed …“-Jobs `success`, macOS `processingState=VALID`,
  „whatToTest gesetzt für en-US, de-DE“ (iOS ebenso über denselben Schritt).
- **Beleg B (Wartezeit):** `started_at − created_at` je Job 2 s (Schema 08:17:40→08:17:42Z, iOS 08:17:54→08:17:56Z,
  macOS 08:22:17→08:22:19Z). iOS-Archiv bis Upload 4 min 21 s, macOS 3 min 44 s; Gesamtlauf 08:17:37Z bis ≈ 08:38Z
  ≈ 21 min (Basis 21–77 min auf GitHub-Runnern).
- **Im Fenster gelesen (08:19:39Z, iOS-Archiv):** Standard und einzige Benutzer-Suchliste =
  `…/_work/_temp/le-job-46839950608-1-upload.keychain-db`, der Anmelde-Schlüsselbund nicht in der Liste; 08:23:24Z dasselbe
  mit `…-upload-mac.keychain-db`. Der Pfad des Anmelde-Schlüsselbunds erscheint in `list-keychains` wörtlich als
  `/Users/hem/Library/Keychains/login.keychain-db`, gleich dem Vergleichswert im Skript.
- **Beleg C:** `xcode-select -p` vorher (08:17:17Z) und nachher (08:26:32Z) `/Applications/Xcode.app/Contents/Developer`.
  Freier Platz 16 198 024 KiB → 15 061 196 KiB (−1,08 GiB), um 08:38:42Z 12 138 844 KiB, also nach Jobende weitere
  −2,9 GiB ohne laufenden Job. Vom Lauf blieb nichts: kein `build/` im Checkout, `_work/_temp` leer, kein Archiv unter
  `~/Library/Developer/Xcode/Archives`, DerivedData ohne neuen Ordner. Der Rückgang kommt aus dem übrigen Betrieb des iMac
  (parallele Claude-Sitzungen, lokale Time-Machine-Schnappschüsse 08:35/09:37 MEZ); die 1-GiB-Grenze ist darum knapp
  verfehlt, ohne dass der Lauf etwas zurückließ. Folge: der iMac nähert sich der 10-GiB-Schwelle, unter der der Lauf abbricht.
- **Beleg D:** Standard-Schlüsselbund und Suchliste vorher und nachher je `/Users/hem/Library/Keychains/login.keychain-db`;
  `show-keychain-info` auf ihn vorher und nachher gleich („User interaction is not allowed“, gesperrt); kein `le-job-*`
  übrig (0 Treffer in `~/Library/Keychains` und `_work/_temp`).
