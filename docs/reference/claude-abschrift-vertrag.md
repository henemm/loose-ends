# Abschrift und Aufträge für Claude, Vertrag Version 1 (#613, Weg B)

iCloud bleibt der Abgleich zwischen Hennings Geräten (ADR-2). Damit Claude seine Aufgaben sehen und ändern kann, liefert die App
zwei Dinge, die ein eigener Dienst nur weiterreicht: eine **Abschrift** und einen **Auftragsweg**. Dieser Text legt fest, wie beide
aussehen. Der Dienst übernimmt ihn unverändert; eine Änderung am Format ist eine neue Version, keine stille Anpassung.

Die Beispiele unten stehen wörtlich auch in den Tests (`LooseEndsTests/TranscriptCodecTests.swift`,
`LooseEndsTests/OrderExecutorTests.swift`), und `server/test/schema.test.ts` liest sie zur Laufzeit aus diesem Text
(die drei ` ```json`-Blöcke; die ` ```jsonc`-Beispiele prüft der Swift-Test, das erste Beispiel `capture` liest auch
`server/test/orders.test.ts`, das Beispiel `update` ebenfalls); weicht eines ab, schlagen die Tests fehl.

## Allgemein

- JSON, Schlüssel sortiert. Datumsangaben in ISO 8601, UTC, ganze Sekunden (`2026-03-12T17:00:00Z`).
- Kennungen sind UUIDs in Großbuchstaben, wie die App sie führt.
- Ein fehlender optionaler Wert fehlt als Schlüssel; er wird nicht als `null` geschrieben.
- `version` ist 1. Ein Auftrag mit anderer Version weist schon der Dienst beim Annehmen ab; `invalid` der App bleibt die
  zweite Wand für Aufträge, die den Dienst nicht durchlaufen haben.

## Abschrift

Die App rechnet die Abschrift auf dem Gerät (`TranscriptCodec`), mit denselben Regeln wie die Ansicht „Jetzt“ (`ViewRules.now`).
Der Dienst rechnet nichts nach: So zeigt Claude dieselbe Zahl wie das App-Symbol und die Startseite („eine Zahl überall“, #637).

- `version`, `generatedAt` (Zeitpunkt der Berechnung), `nowCount` (die Zahl über „Jetzt“, das Knäuel eingerechnet).
- `now`: die Zeilen von „Jetzt“ als Kennungen, in der Reihenfolge der App. `knaeuel` nur, solange eine Aufgabe das Knäuel ist;
  `today` (heute fällig), `lined` („Als nächstes“, nach Rang), `waiting` (von früher übrig, ohne Rang).
  `now.order` (optional, #1046) listet die Zeilen von „Jetzt“ unter dem Knäuel in der Folge der App; fehlt er, gilt die Gruppenfolge
  `today`, `lined`, `waiting`.
- `tasks`: alle Aufgaben, die nicht erledigt und nicht gelöscht sind, geparkte eingeschlossen. Je Aufgabe genau diese Felder:
  `id`, `title`, `status` (`unprocessed`, `unverified`, `active`, `parked`), `dueDate` (optional), `dueHasTime`,
  `contexts` (Namen der Tags, alphabetisch), `project` (Name, optional), `nextRank` (optional), `isKnaeuel`.

- `views` (optional, #621): die Kennungen der Ansichten „Fällig“ (`due`: heute und überfällig, ohne Wartende), „Als nächstes“
  (`next`, nach Rang) und „Lose Enden“ (`open`: alles Offene, Geparktes eingeschlossen) in der Reihenfolge der App
  (`ViewRules.tasks(for:)`). Nur Kennungen, nichts Neues über eine Aufgabe. Fehlt der Schlüssel (ältere App), sagt der Dienst es
  Claude, statt die Liste aus `tasks` nachzurechnen: Der Dienst rechnet keine Ansicht. Die Beispiele unten bleiben ohne `views`.

Der Dienst nimmt eine Abschrift nur an, wenn ihre Form genau dieser entspricht, und ersetzt eine vorhandene nur durch eine mit
neuerem `generatedAt`; eine ältere oder gleich alte bleibt ohne Wirkung.

Die Abschrift trägt **keinen Rohtext, keine Notiz, keine Anhänge und keine Revisionen**. Mehr Felder sind eine Version 2 und
brauchen vorher die Freigabe im Datenschutztext (#625).

Beispiel:

```json
{
  "generatedAt": "2026-03-12T09:00:00Z",
  "now": {
    "knaeuel": "6F1C2B0A-0000-4000-8000-000000000003",
    "lined": ["6F1C2B0A-0000-4000-8000-000000000002"],
    "today": ["6F1C2B0A-0000-4000-8000-000000000001"],
    "waiting": []
  },
  "nowCount": 3,
  "tasks": [
    {
      "contexts": [],
      "dueDate": "2026-03-12T17:00:00Z",
      "dueHasTime": true,
      "id": "6F1C2B0A-0000-4000-8000-000000000001",
      "isKnaeuel": false,
      "status": "active",
      "title": "Müll rausbringen"
    },
    {
      "contexts": ["Computer"],
      "dueHasTime": false,
      "id": "6F1C2B0A-0000-4000-8000-000000000002",
      "isKnaeuel": false,
      "nextRank": 0,
      "project": "Haus",
      "status": "active",
      "title": "Angebot schreiben"
    },
    {
      "contexts": [],
      "dueHasTime": false,
      "id": "6F1C2B0A-0000-4000-8000-000000000003",
      "isKnaeuel": true,
      "status": "active",
      "title": "Steuer machen"
    }
  ],
  "version": 1
}
```

## Auftrag

Ein Auftrag ist eine Änderung, die Claude auslöst. Die App führt ihn als Nutzeränderung aus (`OrderExecutor`): Autor Nutzer,
Grund „Claude“, mit Revision wie jede Änderung in der App, auch für Status (abhaken, parken), Rang in „Als nächstes“ und Unteraufgaben (Revisionsfelder `status`, `nextRank`, `subtasks`, nicht per Zurücksetzen umkehrbar; Nebenrevisionen wie die Knäuel-Marke tragen ebenfalls den Grund „Claude“, #622 Schnitt 1). Version 1 kennt sieben Arten (`kind`); Verschieben auf einen anderen Tag ist `setDue`, Löschen und Massenänderungen gibt es nicht:

- `capture`: `text` wird erfasst wie jede andere Eingabe (Kanal `claude`), samt der üblichen Anreicherung. Optional `fields`
  (#932, unten): die Werte setzt die App nach dem Erfassen auf die neue Aufgabe; der Rohtext bleibt `text`, unverändert.
- `complete`: `taskID`, `expectedStatus` (der Status aus der Abschrift, nur ein offener oder geparkter; `done` oder
  `removed` ist `invalid`) und `expectedDueDate`. Die Aufgabe wird abgehakt wie in der App; eine wiederkehrende rollt weiter
  und bekommt einen Abschlussvermerk.
- `setDue`: `taskID`, `date` (fehlt = Fälligkeit entfernen), `hasTime` (ohne Uhrzeit gilt der Tagesbeginn) und
  `expectedDueDate` (die Fälligkeit aus der Abschrift; fehlt = die Aufgabe hatte keine).
- `setNext` (#622): `taskID`, `expectedStatus`, `on` und optional `expectedNextRank` (der Rang aus der Abschrift; fehlt = keiner).
  Die Aufgabe kommt ans Ende von „Als nächstes“ (`on` wahr) oder heraus (falsch), wie der Wisch. Verlangt `on` den Zustand, den sie
  schon hat, oder ist die Aufgabe geparkt, ist es `invalid`; stimmen Status oder Rang nicht mehr, `stale`.
- `park` (#622): `taskID`, `expectedStatus`. Parkt eine offene Aufgabe wie der Wisch (raus aus „Als nächstes“, das Knäuel-Zeichen
  fällt). Eine schon geparkte, erledigte oder gelöschte ist `invalid`.
- `addSubtask` (#622): `taskID`, `expectedStatus`, `text`. Fügt eine Zeile unter einer Aufgabe der obersten Ebene hinzu, getippt
  wie sie ist (die App kürzt Leerraum an den Enden). Leerer Text, eine Unteraufgabe oder eine geparkte Aufgabe als Elternteil ist `invalid`.
- `update` (#932): `taskID`, `expectedStatus` (offen oder geparkt; `done` oder `removed` ist `invalid`), `fields` (nicht leer,
  ohne `notes`) und der erwartete Stand jedes geänderten Felds, das die Abschrift trägt: `expectedTitle` zu `title`,
  `expectedDueDate` zu `dueDate`, `expectedContexts` (Namen) zu `contexts`, `expectedProject` zu `project`; fehlt der Wert, hatte
  die Aufgabe keinen. Titel exakt, Tags als Menge und Projekt ohne Rücksicht auf Groß-/Kleinschreibung und Akzente. Wichtigkeit,
  Dringlichkeit, Dauer und Energie stehen nicht in der Abschrift: für sie gilt nur der Status, der letzte Schreiber gewinnt.

`fields` (#932) an `capture` und `update`, jeder Schlüssel optional, ein fehlender lässt das Feld, wie es ist:
`title` (nicht leer nach Kürzen), `notes` (nur `capture`), `dueDate` mit `dueHasTime` (nur beide zusammen; ohne Uhrzeit gilt der
Tagesbeginn; entfernt wird eine Fälligkeit nur per `setDue`), `importance` und `urgency` (`low`, `medium`, `high`), `duration`
(`minutes5`, `minutes15`, `minutes30`, `hour1`, `hours2plus`), `energy` (ganze Zahl −3 … 3), `contexts` (Namen vorhandener Tags;
eine leere Liste leert die Tags) und `project` (Name eines vorhandenen Projekts). Tags und Projekt gleicht die App mit ihren
Katalogen ab (groß-/kleinschreibungs- und akzentunabhängig) und schreibt die Schreibweise des Katalogs; einen unbekannten Namen
lehnt sie ab und legt nie einen Tag oder ein Projekt an. Jeder Wert, der sich ändert, wird eine Nutzerrevision mit Grund
„Claude“; ein Wert, der schon so steht, keine. Ein von Claude gesetzter Titel wird von der Anreicherung nicht mehr ersetzt.

Dazu (#938) `repeat` an `capture` und `update`: `frequency` (`daily`, `weekly`, `monthly`, `yearly`), `interval` (ganze Zahl
1 … 52, fehlt = 1), `weekdays` (nur bei `weekly`, nicht leer, je 1 … 7, 1 = Sonntag; die App sortiert und fasst Doppelte
zusammen) und `basis` (`fromDueDate` oder `fromCompletion`, fehlt = `fromDueDate`). Die Uhrzeit der Regel kommt nur aus einem
`dueDate` mit `dueHasTime` im selben Auftrag; ohne ein solches Datum behält eine ersetzte Regel ihre Uhrzeit, eine neue hat
keine. Anker (der Tag, auf dem die Reihe steht): eine neue Regel steht auf der Fälligkeit (aus dem Auftrag oder der vorhandenen);
fehlt beides, setzt die App die erste Fälligkeit der Regel und ankert darauf. Eine ersetzte Regel behält ihren Anker, außer der
Auftrag bringt `dueDate`. Die Wiederholung ist eine Nutzerrevision mit Grund „Claude“, dieselbe Regel noch einmal keine. Bei
`update` gilt für `repeat` nur der Status als erwarteter Stand (die Abschrift trägt keine Wiederholung). Eine Wiederholung
entfernen gibt es in Version 1 nicht. `link` nur an `capture`: eine `http`- oder `https`-Adresse mit Host, die App legt sie als
Quelle der Aufgabe ab, ohne Revision und ohne den Rohtext zu ändern. Unbekannte Werte, ein `interval` außerhalb 1 … 52, falsche
`weekdays`, ein ungültiger `link` und `link` bei `update` sind `invalid`. Der Dienst nimmt `repeat` (an `capture` und `update`)
und `link` (nur an `capture`) an und prüft nur ihre Form (#938 Schnitt 2).

Die App prüft in dieser Reihenfolge und schreibt erst danach, in einem Zug: Form (`invalid`), Aufgabe (`missing`, nur `update`),
Namen (`invalid`), erwarteter Stand (`stale`, nur `update`). Der Dienst nimmt `fields` an `capture` und `update` an und prüft
nur die Form (#932 Schnitt 2 und 3, #938 Schnitt 2).

Weil eine Aufgabe keinen Änderungszeitpunkt führt, trägt jeder Auftrag den **erwarteten Stand** der Felder, die er ändert.
Stimmt er nicht mehr mit dem Gerät überein, wird nichts geändert. `expectedDueDate` ist bei `complete` und `setDue` Pflicht
in diesem Sinn: Der Wert wird aus der Abschrift übernommen, und fehlt er, heißt das „die Aufgabe hat keine Fälligkeit“.
Die Abschrift sagt nicht, ob eine Aufgabe wiederkehrt; nur über die Fälligkeit hakt derselbe Auftrag eine wiederkehrende
Aufgabe, die schon weitergerollt ist, kein zweites Mal ab. Verglichen wird in ganzen Sekunden, der Genauigkeit der Abschrift.

`dueHasTime` gehört nicht zum erwarteten Stand und ist kein Revisionsfeld. Ein `setDue`, das denselben Zeitpunkt träfe und nur
`hasTime` ändern würde (möglich nur um Mitternacht), wird deshalb als `invalid` abgelehnt; sonst geschähe die Änderung ohne
Revision (#777).

Der Status zählt bei `setDue` zum erwarteten Stand: Ist die Aufgabe auf dem Gerät inzwischen erledigt oder gelöscht, wird der
Auftrag als `stale` abgelehnt, auch wenn ihre Fälligkeit gleich blieb (C3a).

Der Dienst nimmt einen Auftrag nur mit `version` = 1 und der Form seiner Art an (C3b): je Art genau die Felder oben, die
Pflichtfelder vorhanden, kein weiterer Schlüssel. Ein Auftrag ohne `version`, den die App nicht dekodieren könnte, erreicht sie
so nicht. Bedeutung prüft der Dienst nicht: `expectedStatus` `done` oder `removed` reicht er durch, `invalid` ist Sache der App.

Der Dienst vergibt jeden Auftrag an genau ein Gerät, **genau einmal und ohne zugesagte Reihenfolge**. Ein Ergebnis kann nur
das Gerät melden, das den Auftrag hält; ein zweites Ergebnis zum selben Auftrag ändert nichts.

Beispiel:

```json
{
  "expectedDueDate": "2026-03-12T17:00:00Z",
  "expectedStatus": "active",
  "id": "0B7D5E3C-0000-4000-8000-000000000010",
  "kind": "complete",
  "taskID": "6F1C2B0A-0000-4000-8000-000000000001",
  "version": 1
}
```

Beispiel `capture` mit `fields` (#932):

```jsonc
{
  "fields": {
    "contexts": ["Garten"],
    "dueDate": "2026-03-14T08:00:00Z",
    "dueHasTime": true,
    "duration": "hour1",
    "energy": -1,
    "importance": "high",
    "notes": "Heckenschere beim Nachbarn holen",
    "project": "Haus",
    "title": "Hecke schneiden",
    "urgency": "low"
  },
  "id": "0B7D5E3C-0000-4000-8000-000000000020",
  "kind": "capture",
  "text": "Samstag früh die Hecke schneiden, Heckenschere beim Nachbarn holen",
  "version": 1
}
```

Beispiel `update` (#932):

```jsonc
{
  "expectedContexts": ["Garten"],
  "expectedStatus": "active",
  "expectedTitle": "Hecke schneiden",
  "fields": {
    "contexts": ["Garten", "Haus"],
    "duration": "minutes30",
    "title": "Hecke und Rasen schneiden"
  },
  "id": "0B7D5E3C-0000-4000-8000-000000000021",
  "kind": "update",
  "taskID": "6F1C2B0A-0000-4000-8000-000000000001",
  "version": 1
}
```

Beispiel `capture` mit `repeat` und `link` (#938):

```jsonc
{
  "fields": {
    "dueDate": "2026-03-14T06:30:00Z",
    "dueHasTime": true,
    "link": "https://www.example.org/praxis/termine",
    "repeat": {
      "basis": "fromDueDate",
      "frequency": "weekly",
      "interval": 26
    },
    "title": "Zahnarzt Kontrolle"
  },
  "id": "0B7D5E3C-0000-4000-8000-000000000022",
  "kind": "capture",
  "text": "Alle 26 Wochen Zahnarzt Kontrolle",
  "version": 1
}
```

## Ergebnis

Jeder Auftrag bekommt ein Ergebnis: `orderID`, `outcome` (`done` oder `rejected`), bei Ablehnung `reason` und, wo eine Aufgabe
betroffen ist, `taskID`.

- `invalid`: falsche Version, ein Pflichtfeld fehlt, der Text einer Erfassung ist leer, oder ein `setDue` träfe denselben
  Zeitpunkt und änderte nur `hasTime` (ebenso `dueDate` in `update`); bei `fields` außerdem ein unbekannter Wert, ein unbekannter
  Tag- oder Projektname, ein leerer Titel, `notes` bei `update` oder ein leeres `fields`. Version und Pflichtfelder weist
  schon der Dienst beim Annehmen ab; `invalid` der App bleibt die zweite Wand für Aufträge, die den Dienst nicht durchlaufen haben.
- `missing`: Auf dem Gerät gibt es keine Aufgabe mit dieser Kennung.
- `stale`: Der erwartete Stand stimmt nicht mehr (bei `update` auch Titel, Tags oder Projekt); Claude liest die Abschrift neu
  und entscheidet erneut.

Bei jeder Ablehnung bleibt das Gerät unverändert: keine Aufgabe, keine Revision, kein Feld.

Beispiel (derselbe Auftrag ein zweites Mal ausgeführt):

```json
{
  "orderID": "0B7D5E3C-0000-4000-8000-000000000010",
  "outcome": "rejected",
  "reason": "stale",
  "taskID": "6F1C2B0A-0000-4000-8000-000000000001"
}
```

## Wege der App (#795 S1)

Die App spricht mit dem Dienst über vier Wege, alle `POST`, alle mit `Authorization: Bearer <App-Sitzung>` (das Sitzungs-Token
aus `/auth/apple`, nie das OAuth-Token von Claude). Jede Antwort trägt `Cache-Control: no-store`; jede Ablehnung hat keinen Körper
und sagt nie, welche Prüfung scheiterte. Reihenfolge der Prüfungen: Methode (405 mit `Allow: POST`), Sitzung (401), Gerät (400),
Inhaltstyp `application/json` (415), Körper höchstens 256 KiB, beim Lesen gezählt (413), JSON und Form (400).

`X-Device` ist die Kennung der Installation, eine UUID (`8-4-4-4-12` Hex, Groß- oder Kleinschreibung); der Dienst führt sie in
Kleinschreibung. `transcript` braucht kein Gerät: die Abschrift gehört dem Konto.

```http
POST /app/transcript
Authorization: Bearer <App-Sitzung>
Content-Type: application/json

<Abschrift>
```

- `POST /app/transcript`: 204 ohne Körper, auch wenn der Dienst schon eine gleich alte oder neuere Abschrift hat (`generatedAt`
  entscheidet, eine je Konto); 400 bei ungültiger Abschrift.
- `POST /app/orders/claim` mit `X-Device`, ohne Körper: 200 mit dem Auftrag als JSON, 204, wenn keiner offen ist.
- `POST /app/orders/result` mit `X-Device` und dem Ergebnis: 204 (auch für dasselbe Ergebnis ein zweites Mal), 409, wenn der Auftrag
  unbekannt, nie vergeben, einem anderen Gerät oder Konto zugeordnet oder zurückgeholt ist; 400 bei ungültigem Ergebnis.
- `POST /app/device` mit `X-Device` (Pflicht) und dem Gerätetoken (#795 S5a-1): 204 ohne Körper; 400 ohne oder mit falschem
  `X-Device` oder bei ungültigem Körper, 401, 405, 413, 415 wie oben. Der Dienst legt das Token je Konto und Gerät in
  `device_tokens` ab, für den späteren Weckruf per stiller Mitteilung.

```http
POST /app/device
Authorization: Bearer <App-Sitzung>
X-Device: <UUID der Installation>
Content-Type: application/json

{"token": "<Hex, 64 bis 200 Zeichen, gerade Länge>", "environment": "sandbox" | "production"}
```

**Gerätetoken.** Genau die Schlüssel `token` (Hex-Ziffern, Groß- oder Kleinschreibung, gerade Länge, 64 bis 200 Zeichen; der Dienst
führt es in Kleinschreibung) und `environment` (`sandbox` für Xcode-Läufe, `production` für TestFlight und Store). Eine neue
Meldung desselben Geräts ersetzt Token und Umgebung. Ein Token gehört genau einem Konto und Gerät: meldet es ein anderes Gerät oder
Konto, zieht es um, und der alte Eintrag fällt weg. Höchstens 10 Geräte je Konto: meldet sich ein elftes, fällt das am längsten
nicht gemeldete (bei Gleichstand die kleinere Kennung), nie das eben gemeldete. Abmelden entfernt den Eintrag nicht (die Sitzung
kennt kein Gerät, die App holt nur mit Konto), Konto löschen schon. Von außen ist der Weg seit S5b (2026-11-15) offen (nginx,
Zone `loose_ends_app` wie die drei anderen Wege, Körper bis 16 KiB); die App ruft ihn erst ab S5c.

**Rückholen.** Ein vergebener Auftrag ohne Ergebnis, dessen Vergabe älter als 10 Minuten ist, geht beim nächsten `claim` an das
fragende Gerät (die Zeit rechnet die Datenbank). Folgen: (a) Ein Ergebnis des alten Geräts danach ist abgelehnt (409). (b) Ein
Auftrag mit Ergebnis wird nie zurückgeholt. (c) Zugestellt wird mindestens einmal, nicht genau einmal: Hat das alte Gerät den
Auftrag schon ausgeführt, macht der erwartete Stand aus der zweiten Ausführung `stale`; nur ein `capture` ist nicht geschützt und
kann doppelt erfasst werden. (d) Fragt dasselbe Gerät erneut, bekommt es seinen Auftrag zurück und darf das Ergebnis melden.

**Mengengrenze (#795 S1b).** Vor dem Dienst begrenzt nginx die vier Wege gemeinsam (seit S5b auch `/app/device`) je Adresse auf 10 Anfragen je Sekunde mit
einem Stoß von bis zu 40 Anfragen (eigene Zone, getrennt von der Anmeldung); darüber antwortet nginx 429 ohne den Dienst zu
fragen. Pflicht der App: Bekommt ein Gerät 429, bricht es den laufenden Abholdurchgang sofort ab und setzt ihn erst beim nächsten
Anlass fort (Start, Vordergrund, Weckruf), nie in einer Schleife und ohne Wiederholung im selben Durchgang. So entsteht höchstens
eine Ablehnung je Gerät und Anlass; zehn Ablehnungen in zehn Minuten sperren die Adresse sonst für eine Stunde für alle Dienste
des Servers. Körper über 256 KiB (bei `/app/device` über 16 KiB) weist nginx schon am `Content-Length` mit 413 ab, ebenfalls ohne den Dienst. Alle anderen Pfade
unter `/app/` sind 404.

**Weckruf (#795 S5a-2b).** Nach jedem neu abgelegten Auftrag (alle sechs Auftragswerkzeuge) schickt der Dienst an alle Geräte des
Kontos aus `device_tokens` eine stille Mitteilung (`content-available`, ohne Text, Ton oder Zahl am Symbol) mit dem Schlüssel
`looseends`, an dem die App den Weckruf erkennt. Eine schon bekannte Auftrags-ID und ein abgelehnter Aufruf wecken nicht. Der
Weckruf läuft neben der Antwort an Claude her und kann sie weder verzögern noch scheitern lassen. Ohne Apple-Schlüssel im Dienst
(`APNS_*` nicht gesetzt) gibt es keinen Weckruf. Die App holt wie bisher auch selbst (Start, Vordergrund); der Weckruf macht das
nur früher.
