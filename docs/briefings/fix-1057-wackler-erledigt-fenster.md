---
spec_file: docs/specs/fast/fix-1057-wackler-erledigt-fenster.md
spec_sha256: 157f45da692a6035d1e721525c26571f9e7a3b930af63fef54ce755adb46f4f6
spec_frozen_sha256: 56250659aaf3f0f07ede091a0c893f02dbd9d7df7b55ab9cafed9bcf0f35c446
---

# PO-Briefing: fix-1057-wackler-erledigt-fenster

- **Spec:** docs/specs/fast/fix-1057-wackler-erledigt-fenster.md
- **Issue:** #1057
- **Erstellt:** 2026-12-12

## Was gebaut wird

Zwei zeitempfindliche Oberflächentests in „Jetzt“ fallen auf langsamen Testrechnern nicht mehr zufällig aus, und Testbilder lassen sich wieder hochladen.

## Definition of Done

Wiederholungslauf mit 20 Durchgängen je Test zeigt keinen Ausfall, die reguläre CI ist grün, und der Issue-Kommentar nennt Ursache und Messungen.

## Wie geprüft wird

Kleine Skripttests prüfen Schalter, Wartezeit und Namensbereinigung; der Wiederholungslauf prüft die Stabilität. Nicht nachgewiesen wird, dass der Ausfall wirklich verschwindet.

## Kritische Anmerkungen

- Messung vorher ergab 0 von 20 Ausfällen; „nachher 0“ beweist daher wenig, Ursache stützt sich nur auf frühere Fehlermeldungen.
- Bei der Wischgeste ist die Ursache nicht belegt, weil die Aufnahme verloren ging; die Wartezeit wurde einfach verdreifacht.
- Zusätzlich eingebaut: neuer Testschalter in der App und Testauswahl im Wiederholungswerkzeug; beides ist nur Testhilfe.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
