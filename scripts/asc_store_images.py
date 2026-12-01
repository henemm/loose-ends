"""Legt die Store-Bilder einer Sprache in Apples Asset-Bibliothek der App (#842, 4c-1) und platziert sie auf der
Seite der Sprache in der bearbeitbaren iOS-Version (4c-2), mit `mac` die Mac-Bilder auf die der Mac-Version (5b).
Reicht nie ein, löscht nie ein Bibliotheksbild, außer einer Reservierung in AWAITING_UPLOAD ohne Platzierung (Rest
eines abgebrochenen Laufs, #810: gelöscht und neu angelegt); `platzieren … ersetzen` löscht nur fremde Platzierungen der
bearbeiteten Lokalisierung der bearbeitbaren Version (#996).

Aufruf: asc_store_images.py lesen|hochladen de|en [ios|mac], asc_store_images.py platzieren de|en [ios|mac] [ersetzen]
Umgebung wie asc_wait_build.py. Quelle ist docs/store/screenshots/<sprache>/manifest.json; jedes Bild heißt
`<sprache>-<gerät>-<datei ohne .png>-<sha256 der Bytes, erste 8 Hex>` (#996). Ein Lauf bedient genau eine Plattform
(ohne Angabe iOS) und liest und beschreibt nur deren Gruppen. Vor jedem Schreiben geprüft: genau eine bearbeitbare
Version der Plattform, deren Lokalisierung der Sprache, Datei und Pixelmaß laut Manifest, Gruppe und maxCount in den
Referenzdaten.
`lesen` ruft nur GET; `hochladen` legt fehlende Bilder an (POST, Bytes, `uploaded: true`) und wartet auf
PREPARE_FOR_SUBMISSION; vorhandene Plan-Bilder behandelt es wie das Kopfbild-Skript (`reconcile_existing`, #810). Der
iOS-Lauf nennt den Mac mit ::warning::. `platzieren` prüft erst nur mit GET (Bilder PREPARE_FOR_SUBMISSION oder
APPROVED, Bestand nur aus Plan-Bildern oder mit `ersetzen` fremd, jedes Plan-Bild höchstens einmal, maxCount), legt
fehlende Platzierungen an, wartet, löscht mit `ersetzen` die fremden, ordnet nur bei Abweichung und prüft gegen. Die
andere Sprache und die veröffentlichte Version werden nur gelesen und müssen gleich bleiben. Schlüssel und Token werden
nie ausgegeben.
"""
import hashlib
import json
import os
import struct
import sys
import time
from pathlib import Path

from asc_header_upload import (IMAGES, POLLS, REFDATA, Client, existing_images, put_bytes, reconcile_existing,
                               wait_ready)
from asc_locales import ASC_LOCALES
from asc_version_texts import app_versions, attributes, editable_version, localizations
from asc_wait_build import Fatal, find_app_id, read_config

SCREENSHOTS = Path(__file__).resolve().parent.parent / "docs/store/screenshots"
ACTIONS = ("lesen", "hochladen", "platzieren")
SPRACHEN = ("de", "en")
SHOT = "APP_SCREENSHOT"
FEATURE = "APP_STORE_VERSIONS"
PLACEMENTS = "/v1/appAssetLibraryPlacements"
ORDERING = "/v1/appAssetLibraryPlacementOrderingRequests"
GROUPS = {"iphone": "IPHONE_DYNAMIC_ISLAND_MEDIUM_PROFILE", "ipad": "IPAD_13_PROFILE",
          "watch": "WATCH_SERIES_10_PROFILE", "mac": "MAC_PROFILE"}
PLATTFORMEN = {"ios": {"iphone", "ipad", "watch"}, "mac": {"mac"}}
ASC_PLATFORM = {"ios": "IOS", "mac": "MAC_OS"}
READY_STATES = ("PREPARE_FOR_SUBMISSION", "APPROVED")


def with_digest(entry):
    """Name mit Prüfsumme der Dateibytes (#996): neue Bytes ergeben einen neuen Namen."""
    return f"{entry['reference']}-{hashlib.sha256(Path(entry['path']).read_bytes()).hexdigest()[:8]}"


def plan(sprache, root=SCREENSHOTS, plattform="ios", hashed=False):
    """Je Bild des Manifests Pfad, Gruppe, Soll-Maß und Name (mit `hashed` samt Prüfsumme); nur Geräte der Plattform."""
    base = Path(root) / sprache
    manifest = json.loads((base / "manifest.json").read_text())
    entries = []
    for device in manifest["geraete"]:
        if device["geraet"] not in PLATTFORMEN[plattform]:
            continue
        width, height = (int(n) for n in device["pixel"].split("x"))
        for name in device["dateien"]:
            entries.append({"reference": f"{sprache}-{device['geraet']}-{name.removesuffix('.png')}",
                            "group": GROUPS[device["geraet"]], "path": base / device["ordner"] / name,
                            "width": width, "height": height})
    for entry in entries if hashed else ():
        entry["reference"] = with_digest(entry)
    return entries


def png_size(path):
    """Breite und Höhe aus dem IHDR-Kopf eines PNG."""
    head = Path(path).read_bytes()[:24]
    if len(head) < 24 or head[:8] != b"\x89PNG\r\n\x1a\n":
        raise Fatal(f"Datei {path} ist kein PNG")
    return struct.unpack(">II", head[16:24])


def screenshot_rules(refdata):
    """maxCount je Gruppe der App-Store-Version und die akzeptierte Kategorie für APP_SCREENSHOT."""
    limits = {group: limit.get("maxCount", 0)
              for feature in refdata.get("features") or [] if feature.get("featureId") == FEATURE
              for policy in feature.get("placementPolicies") or [] if policy.get("placementType") == SHOT
              for limit in policy.get("groupLimits") or [] for group in limit.get("groupIds") or []}
    categories = [c for t in refdata.get("placementTypes") or [] if t.get("placementTypeId") == SHOT
                  for c in t.get("acceptsAssetCategories") or []]
    return limits, categories[0] if categories else None


def warn_mac(versions, plattform):
    """Nur im iOS-Lauf: nennt den Mac, der mit dem dritten Argument `mac` einen eigenen Lauf hat."""
    if plattform != "ios":
        return
    if editable_version(versions, "MAC_OS") is None:
        print("::warning::keine bearbeitbare Mac-Version, Mac-Bilder nicht hochgeladen", flush=True)
    else:
        print("::warning::Mac-Version bearbeitbar, Mac-Bilder sind nicht Teil dieses Laufs (… mac)", flush=True)


def platform_version(versions, plattform):
    """Die eine bearbeitbare Version der Plattform oder Fatal."""
    version = editable_version(versions, ASC_PLATFORM[plattform])
    if version is None:
        raise Fatal(f"keine bearbeitbare Version {ASC_PLATFORM[plattform]}, nichts geschrieben")
    return version


def preflight(client, sprache, versions, lookup, root, plattform="ios"):
    """Alle Prüfungen vor dem ersten Schreiben, nur GET; gibt Plan (Namen mit Prüfsumme), Kategorie, Lokalisierungen
    und maxCount je Gruppe zurück oder Fatal."""
    version = platform_version(versions, plattform)
    locale, locs = ASC_LOCALES[sprache], lookup(version["id"])
    if locale not in locs:
        raise Fatal(f"Version {version['id']} hat keine Lokalisierung {locale}, nichts geschrieben")
    entries = plan(sprache, root, plattform)
    for entry in entries:
        if not Path(entry["path"]).is_file():
            raise Fatal(f"Datei {entry['path']} fehlt, nichts geschrieben")
        width, height = png_size(entry["path"])
        if (width, height) != (entry["width"], entry["height"]):
            raise Fatal(f"Datei {entry['path']} ist {width}x{height}, Manifest {entry['width']}x{entry['height']}")
        entry["reference"] = with_digest(entry)
    limits, category = screenshot_rules(client.get(REFDATA))
    for group in dict.fromkeys(entry["group"] for entry in entries):
        count = sum(1 for entry in entries if entry["group"] == group)
        if group not in limits:
            raise Fatal(f"Gruppe {group} fehlt in den Referenzdaten, nichts geschrieben")
        if count > limits[group]:
            raise Fatal(f"Gruppe {group}: {count} Bilder, maxCount {limits[group]}, nichts geschrieben")
    if category is None:
        raise Fatal(f"keine Kategorie für {SHOT} in den Referenzdaten, nichts geschrieben")
    return entries, category, locs, limits


def upload(client, app_id, sprache, versions, lookup, sleep=time.sleep, root=SCREENSHOTS, plattform="ios"):
    """Nur Asset-Bibliothek: Anlegen, Bytes, `uploaded: true`, warten. Gibt das Ergebnis von check_state zurück."""
    entries, category, _, _ = preflight(client, sprache, versions, lookup, root, plattform)
    warn_mac(versions, plattform)
    library_id = client.get(f"/v1/apps/{app_id}/assetLibrary")["id"]
    existing = existing_images(client, library_id, {entry["reference"] for entry in entries})
    relationship = {"assetLibrary": {"data": {"type": "appAssetLibraries", "id": library_id}}}
    for entry in entries:
        name = entry["reference"]
        action = reconcile_existing(client, name, existing.get(name), sleep)
        if action == "vorhanden":
            continue
        data = Path(entry["path"]).read_bytes()
        created = client.post(IMAGES, {"fileName": Path(entry["path"]).name, "fileSize": len(data),
                                       "category": category, "referenceName": name}, relationship)
        put_bytes(client, created, data)
        client.patch(f"{IMAGES}/{created['id']}", {"uploaded": True})
        try:
            wait_ready(client, created["id"], sleep)
        except Fatal as error:
            raise Fatal(f"{name}: {error}") from error
        print(f"bild {name} war AWAITING_UPLOAD, Reservierung gelöscht, neu angelegt" if action == "ersetzt"
              else f"bild {name} hochgeladen", flush=True)
    return check_ready(client, library_id, [entry["reference"] for entry in entries])


def ready_images(client, library_id, names):
    """Jedes Bild da und in READY_STATES, Platzierung erlaubt; gibt {Name: Bild} zurück oder Fatal."""
    images = {i.get("referenceName"): i for i in client.get(f"/v1/appAssetLibraries/{library_id}/images")["items"]}
    for name in names:
        if name not in images:
            raise Fatal(f"Bild {name} fehlt in der Bibliothek")
        if images[name].get("state") not in READY_STATES:
            raise Fatal(f"Bild {name} ist {images[name].get('state')}, nicht {' oder '.join(READY_STATES)}")
    return images


def check_ready(client, library_id, names):
    ready_images(client, library_id, names)
    return "bereit"


def lesen(client, app_id, sprache, versions, lookup, root=SCREENSHOTS, plattform="ios"):
    """Nur GET: Version, Lokalisierung, Gruppen mit maxCount, Bestand der Bibliothek, Plan vorhanden/fehlt, Mac."""
    version = editable_version(versions, ASC_PLATFORM[plattform])
    locale, locs, found = ASC_LOCALES[sprache], {}, False
    if version is not None:
        locs = lookup(version["id"])
        found = locale in locs
        print(f"lokalisierung {locale} {'vorhanden' if found else 'fehlt'}", flush=True)
    entries = plan(sprache, root, plattform)
    limits, category = screenshot_rules(client.get(REFDATA))
    print(f"kategorie {SHOT}={category or '-'}", flush=True)
    for group in dict.fromkeys(entry["group"] for entry in entries):
        state = f"vorhanden maxCount={limits[group]}" if group in limits else "fehlt"
        print(f"gruppe {group} {state}", flush=True)
    library_id = client.get(f"/v1/apps/{app_id}/assetLibrary").get("id")
    images = client.get(f"/v1/appAssetLibraries/{library_id}/images")["items"]
    owner = {}
    for image in images:
        placements = client.get(f"{IMAGES}/{image.get('id')}/placements")["items"]
        owner.update({placement["id"]: image.get("referenceName") for placement in placements})
        print(f"bild name={image.get('referenceName', '?')} zustand={image.get('state', '?')} "
              f"platzierungen={len(placements)}", flush=True)
    names = {image.get("referenceName") for image in images}
    for entry in entries:
        if not Path(entry["path"]).is_file():
            print(f"plan {entry['reference']} datei fehlt", flush=True)
            continue
        name = with_digest(entry)
        print(f"plan {name} {'vorhanden' if name in names else 'fehlt'}", flush=True)
    if sprache == "en" and found:
        print_placements(client, locs[locale]["id"], entries, owner)
    warn_mac(versions, plattform)


def owners(client, images):
    """Platzierungs-ID → Bildname über die Platzierungen je Bibliotheksbild (ohne `included`)."""
    return {placement["id"]: image.get("referenceName") for image in images
            for placement in client.get(f"{IMAGES}/{image.get('id')}/placements")["items"]}


def read_group(client, loc_id, group, owner):
    """Platzierungen einer Gruppe in Anzeigereihenfolge als (ID, Bildname oder None, Datensatz)."""
    path = (f"/v1/appStoreVersionLocalizations/{loc_id}/placements?filter[placementType]={SHOT}"
            f"&filter[placementGroup]={group}&sort=placementGroupPosition&limit=200")
    return [(item["id"], owner.get(item["id"]), item) for item in client.get(path)["items"]]


def grouped(entries):
    groups = {}
    for entry in entries:
        groups.setdefault(entry["group"], []).append(entry["reference"])
    return groups


def check_existing(current, want, ersetzen=False):
    """Jedes Plan-Bild höchstens einmal, fremde Platzierungen nur mit `ersetzen`; gibt die fremden IDs zurück."""
    foreign = []
    for group, rows in current.items():
        names = [name for _, name, _ in rows]
        for name in want[group]:
            if names.count(name) > 1:
                raise Fatal(f"Gruppe {group}: {name} ist {names.count(name)}x platziert, nichts geschrieben")
        foreign += [(group, placement_id, name) for placement_id, name, _ in rows if name not in want[group]]
    if foreign and not ersetzen:
        listed = "; ".join(f"{group} {name or '?'} ({placement_id})" for group, placement_id, name in foreign)
        raise Fatal(f"fremde Platzierungen: {listed}; `ersetzen` würde sie löschen, nichts geschrieben")
    return [placement_id for _, placement_id, _ in foreign]


def check_capacity(current, want, limits):
    """Bestand plus fehlende Plan-Bilder je Gruppe ≤ maxCount, sonst Fatal vor dem ersten Schreiben."""
    for group, names in want.items():
        placed = {name for _, name, _ in current[group]}
        total = len(current[group]) + sum(1 for name in names if name not in placed)
        if total > limits[group]:
            raise Fatal(f"Gruppe {group}: {len(current[group])} vorhanden plus fehlende = {total}, "
                        f"maxCount {limits[group]}, nichts geschrieben")


def placement_ids(client, loc_id, groups):
    """Nur gelesen: Platzierungs-IDs je Gruppe in Anzeigereihenfolge."""
    return {group: [placement_id for placement_id, _, _ in read_group(client, loc_id, group, {})] for group in groups}


def published(versions, plattform, locale, lookup):
    """Lokalisierung der neuesten READY_FOR_SALE-Version der Plattform (höchste Nummer), sonst None mit Hinweis."""
    def number(version):
        return [int(p) if p.isdigit() else 0 for p in (attributes(version).get("versionString") or "").split(".")]
    live = [v for v in versions if attributes(v).get("platform") == ASC_PLATFORM[plattform]
            and attributes(v).get("appStoreState") == "READY_FOR_SALE"]
    locs = lookup(max(live, key=number)["id"]) if live else {}
    if locale not in locs:
        print(f"hinweis keine veröffentlichte Version {ASC_PLATFORM[plattform]} mit {locale}, Schutz entfällt",
              flush=True)
        return None
    return locs[locale]["id"]


def guards(client, locs, other, live_id, groups):
    """Andere Sprache und veröffentlichte Version, nur gelesen: (Name, Lokalisierung, IDs je Gruppe)."""
    found = [(other, locs[other]["id"])] if other in locs else []
    found += [("veröffentlichte Version", live_id)] if live_id else []
    return [(label, loc_id, placement_ids(client, loc_id, groups)) for label, loc_id in found]


def good(state):
    return state == "ACTIVE" or str(state).startswith("PARENT_")


def wait_placements(client, pending, sleep):
    """Pollt jede Platzierung bis ACTIVE oder PARENT_*; ASSET_PROCESSING wartet, alles andere ist Fatal."""
    seconds = float(os.environ.get("ASC_POLL_SECONDS", "15"))
    for placement_id, name in pending.items():
        for _ in range(POLLS):
            placement = client.get(f"{PLACEMENTS}/{placement_id}")
            state = placement.get("state")
            if good(state):
                break
            if state != "ASSET_PROCESSING":
                raise Fatal(f"Platzierung {name} ist {state}: {placement.get('stateDetails', '-')}")
            sleep(seconds)
        else:
            raise Fatal(f"Platzierung {name} nach {POLLS} Abfragen noch ASSET_PROCESSING")


def create_missing(client, loc_id, images, want, current):
    """Legt je Plan-Bild ohne eigene Platzierung eine an, Gruppe für Gruppe in Manifest-Reihenfolge."""
    pending = {}
    target = {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": loc_id}}}
    for group, names in want.items():
        placed = {name: (placement_id, item) for placement_id, name, item in current[group]}
        for name in names:
            if name in placed:
                print(f"platzierung {name} schon platziert, übersprungen", flush=True)
                if not good(placed[name][1].get("state")):
                    pending[placed[name][0]] = name
                continue
            relation = {"image": {"data": {"type": "appAssetLibraryImages", "id": images[name]["id"]}}, **target}
            created = client.post(PLACEMENTS, {"placementType": SHOT, "placementGroup": group}, relation)
            pending[created["id"]] = name
            print(f"platzierung {name} angelegt", flush=True)
    return pending


def order_groups(client, loc_id, want, owner):
    """Ein Ordnungsauftrag je Gruppe, nur wenn die gelesene Reihenfolge vom Manifest abweicht."""
    for group, names in want.items():
        rows = read_group(client, loc_id, group, owner)
        found = [name for _, name, _ in rows]
        if found == names or sorted(found) != sorted(names):
            continue
        ids = {name: placement_id for placement_id, name, _ in rows}
        ordered = [{"type": "appAssetLibraryPlacements", "id": ids[name]} for name in names]
        client.post(ORDERING, {"placementGroup": group},
                    {"orderedPlacements": {"data": ordered},
                     "appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": loc_id}}})
        print(f"gruppe {group} geordnet", flush=True)


def verify(client, loc_id, want, owner, before):
    """Gegenprobe: je Gruppe Namen und Reihenfolge = Manifest; andere Sprache und veröffentlichte Version gleich."""
    for group, names in want.items():
        found = [name or placement_id for placement_id, name, _ in read_group(client, loc_id, group, owner)]
        if found != names:
            raise Fatal(f"Gruppe {group}: Soll {', '.join(names)}; Ist {', '.join(found) or 'keine'}")
        print(f"gegenprobe {group} {len(found)} in Manifest-Reihenfolge", flush=True)
    for label, guard_id, earlier in before:
        now = placement_ids(client, guard_id, want)
        for group in want:
            if now[group] != earlier[group]:
                raise Fatal(f"{label} verändert: Gruppe {group} vorher {len(earlier[group])}, "
                            f"nachher {len(now[group])}")
        print(f"{label} {'/'.join(str(len(now[group])) for group in want)} unverändert", flush=True)


def delete_foreign(client, foreign):
    """Löscht nur die fremden Platzierungen aus der Liste der Ziel-Lokalisierung, nie ein Bibliotheksbild."""
    for placement_id in foreign:
        gone = client.delete(f"{PLACEMENTS}/{placement_id}")
        print(f"platzierung {placement_id} {'gelöscht' if gone else 'schon weg'}", flush=True)


def platzieren(client, app_id, sprache, versions, lookup, sleep=time.sleep, root=SCREENSHOTS, plattform="ios",
               ersetzen=False):
    """Platzierungen der Sprache: Vorabprüfung nur GET, Anlegen, Warten, mit `ersetzen` Fremdes löschen, Ordnen,
    Gegenprobe."""
    entries, _, locs, limits = preflight(client, sprache, versions, lookup, root, plattform)
    warn_mac(versions, plattform)
    locale = ASC_LOCALES[sprache]
    loc_id, want = locs[locale]["id"], grouped(entries)
    library_id = client.get(f"/v1/apps/{app_id}/assetLibrary")["id"]
    images = ready_images(client, library_id, [entry["reference"] for entry in entries])
    owner = owners(client, images.values())
    current = {group: read_group(client, loc_id, group, owner) for group in want}
    foreign = check_existing(current, want, ersetzen)
    check_capacity(current, want, limits)
    other = next(ASC_LOCALES[s] for s in SPRACHEN if s != sprache)
    before = guards(client, locs, other, published(versions, plattform, locale, lookup), want)
    pending = create_missing(client, loc_id, images, want, current)
    wait_placements(client, pending, sleep)
    delete_foreign(client, foreign)
    owner = owners(client, [images[name] for names in want.values() for name in names])
    order_groups(client, loc_id, want, owner)
    verify(client, loc_id, want, owner, before)


def print_placements(client, loc_id, entries, owner):
    for group in grouped(entries):
        rows = read_group(client, loc_id, group, owner)
        if not rows:
            print(f"platzierung {group} keine", flush=True)
        for position, (_, name, item) in enumerate(rows, start=1):
            print(f"platzierung {group} {position} {name or '?'} zustand={item.get('state', '?')}", flush=True)


def main(argv):
    rest = argv[3:]
    ersetzen = argv[1:2] == ["platzieren"] and rest[-1:] == ["ersetzen"]
    rest = rest[:-1] if ersetzen else rest
    plattform = rest[0] if rest else "ios"
    if (len(argv) < 3 or len(rest) > 1 or argv[1] not in ACTIONS or argv[2] not in SPRACHEN
            or plattform not in PLATTFORMEN):
        print(f"usage: asc_store_images.py {'|'.join(ACTIONS)} {'|'.join(SPRACHEN)} [{'|'.join(PLATTFORMEN)}] "
              "[ersetzen, nur platzieren]", file=sys.stderr)
        return 2
    action, sprache = argv[1], argv[2]
    try:
        config = read_config()
        app_id = find_app_id(config)
        client = Client(config, app_id)
        versions = app_versions(config, app_id)
        lookup = lambda version_id: localizations(config, version_id)  # noqa: E731
        if action == "lesen":
            lesen(client, app_id, sprache, versions, lookup, plattform=plattform)
            return 0
        if action == "platzieren":
            platzieren(client, app_id, sprache, versions, lookup, plattform=plattform, ersetzen=ersetzen)
            return 0
        print(f"zustand {upload(client, app_id, sprache, versions, lookup, plattform=plattform)}", flush=True)
        return 0
    except Fatal as error:
        print(f"::error::{error}", flush=True)
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
