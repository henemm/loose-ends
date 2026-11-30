---
spec_file: docs/specs/feat-996-store-bilder-ersetzen.md
spec_sha256: 7b3f8f8d8b26acdbc162934fecb923471ccf63cc0c1381422222684db794ff5e
spec_frozen_sha256: 385c142e6d66c00091af23ef624671c6c69fd8fb8bcedcacc33f468d35df6f49
---

# PO-Briefing: feat-996-store-bilder-ersetzen

- **Spec:** docs/specs/feat-996-store-bilder-ersetzen.md
- **Issue:** #996
- **Erstellt:** 2026-11-30

## Was gebaut wird

Das Store-Werkzeug ersetzt die Bilder der nächsten App-Store-Version in Deutsch und Englisch durch die neuen Bilder.

## Definition of Done

Auf der nächsten bearbeitbaren iPhone-, iPad- und Mac-Version stehen die neuen Bilder in beiden Sprachen, die veröffentlichte Version bleibt unverändert.

## Wie geprüft wird

Automatische Tests mit Attrappe weisen Ersetzen, Schutz der veröffentlichten Seite und Wiederholbarkeit nach; das echte Apple-Konto wird dabei nicht angesprochen.

## Kritische Anmerkungen

- Echtes Ausrollen ist nicht testbar und hängt an Version 1.0.3; bis dahin bleibt das Ticket offen.
- Erstmals löscht das Werkzeug Platzierungen und beschreibt Deutsch; nur mit Schalter, mit Schutzprüfung vorher und nachher.
- Alte Bilder bleiben ungenutzt in Apples Bibliothek zurück.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
