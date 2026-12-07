---
spec_file: docs/specs/bugfix/fix-1050-ziehtest-stabil.md
spec_sha256: 4efa06ae76347e8b964170610df073e452b3a6e9c00186c17ef3ac870f7102b1
spec_frozen_sha256: fa2006db59bedc04a03cd70b3b9007d8bf54ea2327fd7405091fa108529c7723
---

# PO-Briefing: fix-1050-ziehtest-stabil

- **Spec:** docs/specs/bugfix/fix-1050-ziehtest-stabil.md
- **Issue:** #1050
- **Erstellt:** 2026-12-07

## Was gebaut wird

Die App bleibt unverändert; nur die automatischen Tests der Liste „Jetzt“ versuchen ein misslungenes Ziehen bis zu zweimal langsamer erneut.

## Definition of Done

In drei frischen Messläufen fällt kein Ziehtest aus, auch nicht beim ersten Ziehen, und die reguläre Prüfstrecke ist grün; die App bleibt unberührt.

## Wie geprüft wird

Wiederholungsmessungen zählen Ausfälle und Zusatzversuche getrennt; die Endreihenfolge wird weiter exakt geprüft, die Ursache ist lokal nicht nachstellbar.

## Kritische Anmerkungen

- Zusatzversuche können seltene Fehler verdecken; sie werden gezählt, Ausfallfreiheit wird nicht behauptet.
- Die Ursache des zweiten Ausfallbilds ist lokal nicht nachstellbar; die Wirkung zeigt sich erst in Messläufen nach Freigabe.
- Der Ausfall des Tests mit durchgestrichener Zeile bleibt ausgeklammert und bekommt ein eigenes Ticket.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
