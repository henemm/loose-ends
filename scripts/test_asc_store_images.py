"""Tests für asc_store_images.py: Store-Bilder einer Sprache in Apples Asset-Bibliothek legen (#842, 4c-1) und die
englischen auf der en-US-Seite der bearbeitbaren Version platzieren, ordnen und gegenprüfen (4c-2). Nie löschen, nie einreichen,
de-DE nie beschreiben.

Die Attrappe liefert Apples dokumentierte Form (Datenmodell `AppAssetLibraryRefDatum`, gelesen 2026-11-08):
`features[].featureId` mit `placementPolicies[].placementType` und `groupLimits[]` aus `groupIds` und `maxCount`,
`placementTypes[]` mit `placementTypeId` und `acceptsAssetCategories`, `placementProfileGroups[]` mit
`placementProfileGroupId`. Die Gruppennamen sind die echten aus dem Lauf der Store-Probe 42515431363, nicht die veralteten
der Probe-Fixtures. Versionen kommen roh (id + attributes) wie aus `asc_version_texts.app_versions`, Lokalisierungen über
eine übergebene Funktion. Platzierungen folgen „Placing assets on your App Store surfaces“ (gelesen 2026-11-09): Anlegen
`POST /v1/appAssetLibraryPlacements` (Attribute `placementType`, `placementGroup`; Relationen `image`,
`appStoreVersionLocalization`), Ordnen `POST /v1/appAssetLibraryPlacementOrderingRequests` (Attribut `placementGroup`,
Relationen `orderedPlacements`, `appStoreVersionLocalization`), Lesen je Lokalisierung und Gruppe sortiert nach
`placementGroupPosition` ohne Positionsfeld (die Reihenfolge der Antwort ist die Ordnung), Zustand je Platzierung über
`GET /v1/appAssetLibraryPlacements/{id}`, `ACTIVE` wie in der Store-Probe 42519049719. Ob Apple die Bilder nimmt, zeigt nur der
echte Lauf.

Aufruf: python3 -m unittest scripts/test_asc_store_images.py
"""
import contextlib
import copy
import hashlib
import io
import json
import re
import shutil
import struct
import sys
import tempfile
import unittest
import urllib.error
import urllib.parse
import urllib.request
import zlib
from pathlib import Path
from unittest import mock

SCRIPTS = Path(__file__).resolve().parent
ROOT = SCRIPTS.parent
sys.path.insert(0, str(SCRIPTS))

from asc_wait_build import Fatal  # noqa: E402

try:
    import asc_store_images as si
except ModuleNotFoundError:
    si = None

APP, LIBRARY = "APP1", "LIB1"
IPHONE, IPAD, WATCH = "IPHONE_DYNAMIC_ISLAND_MEDIUM_PROFILE", "IPAD_13_PROFILE", "WATCH_SERIES_10_PROFILE"
SHOT, CATEGORY = "APP_SCREENSHOT", "APP_SCREENSHOTS_AND_PREVIEWS"
SIZES = {"iphone": (1206, 2622), "ipad": (2064, 2752), "watch": (416, 496), "mac": (1280, 800)}


def png(width, height):
    """Kleinste PNG mit echtem Dateikopf (IHDR) im gewünschten Maß; Bildinhalt egal."""
    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
            + chunk(b"IEND", b""))


def digest(data):
    """#996: die ersten 8 Hex von SHA-256 der Dateibytes."""
    return hashlib.sha256(data).hexdigest()[:8]


def hashed(name):
    """#996: Bildname mit Prüfsumme, so wie ihn das Testverzeichnis ergibt (Bytes hängen nur vom Gerätemaß ab)."""
    return f"{name}-{digest(png(*SIZES[name.split('-')[1]]))}"


EN_PLAIN = ([f"en-iphone-{n}" for n in ("01-start", "02-erfassen", "03-neu", "04-detail", "05-erledigt")]
            + [f"en-ipad-{n}" for n in ("01-start", "02-erfassen", "03-neu", "04-detail", "05-erledigt")]
            + ["en-watch-01-jetzt", "en-watch-02-gespeichert"])
EN_NAMES = [hashed(name) for name in EN_PLAIN]
DE_PLAIN = ["de" + name[2:] for name in EN_PLAIN]
DE_NAMES = [hashed(name) for name in DE_PLAIN]
IOS = {"id": "V101", "attributes": {"platform": "IOS", "versionString": "1.0.1", "appStoreState": "PREPARE_FOR_SUBMISSION"}}
IOS_OLD = {"id": "V100", "attributes": {"platform": "IOS", "versionString": "1.0", "appStoreState": "READY_FOR_SALE"}}
MAC_OLD = {"id": "M100", "attributes": {"platform": "MAC_OS", "versionString": "1.0", "appStoreState": "READY_FOR_SALE"}}
VERSIONS = [IOS, IOS_OLD, MAC_OLD]
LOC_EN, LOC_DE = "L-en-US", "L-de-DE"
PLACEMENTS = "/v1/appAssetLibraryPlacements"
ORDERING = "/v1/appAssetLibraryPlacementOrderingRequests"
EN_GROUPS = {IPHONE: EN_NAMES[:5], IPAD: EN_NAMES[5:10], WATCH: EN_NAMES[10:]}
DE_COUNTS = {IPHONE: 5, IPAD: 5, WATCH: 2}


def refdata(limits=None, groups=(IPHONE, IPAD, WATCH, "MAC_PROFILE")):
    """Ein Datensatz wie `/v1/appAssetLibraryRefData/1`, flach (id + Attribute). Die Grenzen der eigenen Produktseiten
    (3 je Gruppe) stehen daneben, damit das Skript die der App-Store-Version liest."""
    limits = limits or {group: 10 for group in groups}
    return {"id": "1",
            "features": [
                {"featureId": "CUSTOM_PRODUCT_PAGES", "placementPolicies": [
                    {"placementType": SHOT, "groupLimits": [{"groupIds": list(groups), "maxCount": 3}]}]},
                {"featureId": "APP_STORE_VERSIONS", "placementPolicies": [
                    {"placementType": "PRODUCT_PAGE_HEADER_ASSET", "groupLimits": [{"groupIds": ["DEFAULT_PROFILE"],
                                                                                    "maxCount": 1}]},
                    {"placementType": SHOT, "groupLimits": [{"groupIds": [g], "maxCount": n}
                                                            for g, n in limits.items()]}]}],
            "placementTypes": [{"placementTypeId": SHOT, "acceptsAssetCategories": [CATEGORY]},
                               {"placementTypeId": "PRODUCT_PAGE_HEADER_ASSET",
                                "acceptsAssetCategories": ["CREATIVE_ASSETS"]}],
            "placementProfileGroups": [{"placementProfileGroupId": g, "platform": "IOS"} for g in groups]}


class FakeClient:
    """Nachbau in Apples Form, mit Zustand: Anlegen vergibt eine Kennung, `uploaded: true` führt über UPLOAD_COMPLETE zu
    PREPARE_FOR_SUBMISSION (oder, für `fail`, zu FAILED). Jeder Pfad außerhalb der dokumentierten bricht den Test."""

    def __init__(self, ref=None, images=(), placements=None, fail=(), slots=(), reverse_new=False,
                 ignore_ordering=False, lose=(), placement_fail=(), processing=2, tamper=None, delete_answers=None):
        self.refdata = ref or refdata()
        self.images = {item["id"]: copy.deepcopy(item) for item in images}
        self.image_seq = len(self.images)
        # #810: Antwort je Bild-id auf DELETE: 404 = schon weg, 409 = Platzierung (STATE_ERROR.ASSET_HAS_PLACEMENTS).
        self.delete_answers = delete_answers or {}
        self.placements = placements or {}
        self.fail = set(fail)
        self.calls = []
        self.polls = {}
        # Platzierungen in Anzeigereihenfolge: id, image, loc, group, state; `lost` = angelegt, aber nie gelistet.
        self.slots = [copy.deepcopy(slot) for slot in slots]
        self.reverse_new, self.ignore_ordering = reverse_new, ignore_ordering
        self.lose, self.placement_fail, self.processing = set(lose), set(placement_fail), processing
        self.next_id = 0
        # #996: `tamper(self)` läuft einmal beim ersten Schreibaufruf (fremde Änderung mitten im Lauf).
        self.tamper = tamper

    def written(self):
        if self.tamper is not None:
            tamper, self.tamper = self.tamper, None
            tamper(self)

    def get(self, path):
        self.calls.append(("GET", path))
        if path == "/v1/appAssetLibraryRefData/1":
            return copy.deepcopy(self.refdata)
        if path == f"/v1/apps/{APP}/assetLibrary":
            return {"id": LIBRARY}
        if path == f"/v1/appAssetLibraries/{LIBRARY}/images":
            return {"items": copy.deepcopy(list(self.images.values()))}
        base, _, query = path.partition("?")
        parts = base.split("/")
        if len(parts) == 5 and parts[:3] == ["", "v1", "appStoreVersionLocalizations"] and parts[4] == "placements":
            params = dict(urllib.parse.parse_qsl(query))
            assert params.get("sort") == "placementGroupPosition", path
            assert params.get("filter[placementType]") == SHOT, path
            assert params.get("filter[placementGroup]"), path
            return {"items": [self.public(slot) for slot in self.visible(parts[3], params["filter[placementGroup]"])]}
        if query:
            raise AssertionError(f"unbekannter Pfad {path}")
        if len(parts) == 5 and parts[:3] == ["", "v1", "appAssetLibraryImages"] and parts[4] == "placements":
            own = [{"id": slot["id"]} for slot in self.slots if slot["image"] == parts[3] and not slot.get("lost")]
            return {"items": list(self.placements.get(parts[3], [])) + own}
        if len(parts) == 4 and parts[:3] == ["", "v1", "appAssetLibraryImages"]:
            return self.advance(parts[3])
        if len(parts) == 4 and parts[:3] == ["", "v1", "appAssetLibraryPlacements"]:
            return self.advance_slot(parts[3])
        raise AssertionError(f"unbekannter Pfad {path}")

    def visible(self, loc, group):
        return [slot for slot in self.slots if slot["loc"] == loc and slot["group"] == group and not slot.get("lost")]

    def names(self, loc, group):
        return [self.images[slot["image"]]["referenceName"] for slot in self.visible(loc, group)]

    @staticmethod
    def public(slot):
        record = {"id": slot["id"], "placementType": SHOT, "placementGroup": slot["group"], "state": slot["state"]}
        if "stateDetails" in slot:
            record["stateDetails"] = slot["stateDetails"]
        return record

    def advance_slot(self, slot_id):
        slot = next(slot for slot in self.slots if slot["id"] == slot_id)
        if slot["state"] == "ASSET_PROCESSING":
            self.polls[slot_id] = self.polls.get(slot_id, 0) + 1
            if self.polls[slot_id] >= self.processing:
                if self.images[slot["image"]]["referenceName"] in self.placement_fail:
                    slot["state"], slot["stateDetails"] = "FAILED", "Platzierung abgelehnt"
                else:
                    slot["state"] = "ACTIVE"
        return self.public(slot)

    def place(self, attributes, relationships):
        assert set(attributes) == {"placementType", "placementGroup"}, attributes
        assert attributes["placementType"] == SHOT, attributes
        assert set(relationships) == {"image", "appStoreVersionLocalization"}, relationships
        image, loc = relationships["image"]["data"], relationships["appStoreVersionLocalization"]["data"]
        assert image["type"] == "appAssetLibraryImages" and image["id"] in self.images, image
        assert loc["type"] == "appStoreVersionLocalizations", loc
        self.next_id += 1
        slot = {"id": f"P{self.next_id}", "image": image["id"], "loc": loc["id"], "group": attributes["placementGroup"],
                "state": "ASSET_PROCESSING", "lost": self.images[image["id"]]["referenceName"] in self.lose}
        if self.reverse_new:
            self.slots.insert(0, slot)
        else:
            self.slots.append(slot)
        return self.public(slot)

    def order(self, attributes, relationships):
        assert set(attributes) == {"placementGroup"}, attributes
        assert set(relationships) == {"orderedPlacements", "appStoreVersionLocalization"}, relationships
        loc = relationships["appStoreVersionLocalization"]["data"]
        assert loc["type"] == "appStoreVersionLocalizations", loc
        ordered = relationships["orderedPlacements"]["data"]
        assert all(item["type"] == "appAssetLibraryPlacements" for item in ordered), ordered
        ids = [item["id"] for item in ordered]
        group = self.visible(loc["id"], attributes["placementGroup"])
        assert set(ids) <= {slot["id"] for slot in group}, ids
        if not self.ignore_ordering:
            rest = [slot for slot in self.slots if slot["id"] not in ids]
            self.slots = rest + [next(slot for slot in group if slot["id"] == i) for i in ids]
        return {"id": f"O{len(self.calls)}"}

    def advance(self, image_id):
        item = self.images[image_id]
        if item["state"] == "UPLOAD_COMPLETE":
            self.polls[image_id] = self.polls.get(image_id, 0) + 1
            if self.polls[image_id] >= 2:
                failed = item["referenceName"] in self.fail
                item["state"] = "FAILED" if failed else "PREPARE_FOR_SUBMISSION"
                if failed:
                    item["stateDetails"] = "Bild entspricht keiner Spec"
        return copy.deepcopy(item)

    def post(self, path, attributes, relationships):
        self.calls.append(("POST", path, attributes, relationships))
        self.written()
        if path == PLACEMENTS:
            return self.place(attributes, relationships)
        if path == ORDERING:
            return self.order(attributes, relationships)
        assert path == "/v1/appAssetLibraryImages", path
        self.image_seq += 1
        new = {"id": f"I{self.image_seq}", "referenceName": attributes["referenceName"], "state": "AWAITING_UPLOAD",
               "uploadOperations": [{"method": "PUT", "url": "https://upload.test/x", "offset": 0,
                                     "length": attributes["fileSize"], "requestHeaders": []}]}
        self.images[new["id"]] = new
        return copy.deepcopy(new)

    def put(self, url, data, headers=None):
        self.calls.append(("PUT", url, len(data)))

    def patch(self, path, attributes):
        self.calls.append(("PATCH", path, attributes))
        item = self.images[path.rsplit("/", 1)[1]]
        if attributes.get("uploaded"):
            item["state"] = "UPLOAD_COMPLETE"
        return copy.deepcopy(item)

    def delete(self, path):
        """#996: Platzierungen; #810: ein Bibliotheksbild nur in AWAITING_UPLOAD, jeder andere Zustand bricht den Test
        (AC-11). True = gelöscht, False = schon weg (404), 409 wie Client.delete als Fatal."""
        self.calls.append(("DELETE", path))
        self.written()
        parts = path.split("/")
        if len(parts) == 4 and parts[:3] == ["", "v1", "appAssetLibraryImages"]:
            answer = self.delete_answers.get(parts[3])
            if answer == 404:
                self.images.pop(parts[3], None)
                return False
            assert self.images[parts[3]]["state"] == "AWAITING_UPLOAD", (path, self.images[parts[3]]["state"])
            if answer == 409:
                raise Fatal(f"ASC answered HTTP 409 for DELETE {path} (STATE_ERROR.ASSET_HAS_PLACEMENTS)")
            del self.images[parts[3]]
            return True
        assert len(parts) == 4 and parts[:3] == ["", "v1", "appAssetLibraryPlacements"], path
        before = len(self.slots)
        self.slots = [slot for slot in self.slots if slot["id"] != parts[3]]
        return len(self.slots) < before

    def deletes(self):
        return [call[1] for call in self.calls if call[0] == "DELETE"]

    def writes(self):
        return [call for call in self.calls if call[0] != "GET"]

    def posts(self):
        return [call for call in self.calls if call[0] == "POST" and call[1] == "/v1/appAssetLibraryImages"]

    def placement_posts(self):
        return [call for call in self.calls if call[0] == "POST" and call[1] == PLACEMENTS]

    def ordering_posts(self):
        return [call for call in self.calls if call[0] == "POST" and call[1] == ORDERING]


class NeedsModule(unittest.TestCase):
    """Legt ein Bildverzeichnis wie `docs/store/screenshots/` an: das echte en-Manifest, Dateien mit echtem PNG-Kopf."""

    def setUp(self):
        if si is None:
            self.fail("scripts/asc_store_images.py fehlt")
        self.root = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.root)
        self.manifest = json.loads((ROOT / "docs/store/screenshots/en/manifest.json").read_text())
        self.write_tree(self.manifest)
        self.write_tree(json.loads((ROOT / "docs/store/screenshots/de/manifest.json").read_text()), sprache="de")

    def write_tree(self, manifest, skip=(), sizes=None, sprache="en"):
        base = self.root / sprache
        if base.exists():
            shutil.rmtree(base)
        base.mkdir(parents=True)
        (base / "manifest.json").write_text(json.dumps(manifest))
        for device in manifest["geraete"]:
            folder = base / device["ordner"]
            folder.mkdir()
            width, height = (sizes or {}).get(device["geraet"], map(int, device["pixel"].split("x")))
            for name in device["dateien"]:
                if f"{device['geraet']}/{name}" not in skip:
                    (folder / name).write_bytes(png(width, height))

    def localizations(self, locales=("de-DE", "en-US")):
        """Lokalisierungen je Version mit eigenen Kennungen: bearbeitbare iOS `L-…`, bearbeitbare Mac `ML-…`, jede andere
        Version `L<Version>-…` (#996: die veröffentlichte Version hat eigene Platzierungen)."""
        def lookup(version_id):
            self.asked.append(version_id)
            prefix = {"V101": "L-", "M101": "ML-"}.get(version_id, f"L{version_id}-")
            return {locale: {"id": f"{prefix}{locale}", "attributes": {"locale": locale}} for locale in locales}
        self.asked = []
        return lookup

    def run_upload(self, client, versions=VERSIONS, locales=("de-DE", "en-US")):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            state = si.upload(client, APP, "en", versions, self.localizations(locales), sleep=lambda seconds: None,
                              root=self.root)
        return state, out.getvalue()

    def run_lesen(self, client, versions=VERSIONS):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            si.lesen(client, APP, "en", versions, self.localizations(), root=self.root)
        return out.getvalue()

    def run_place(self, client, versions=VERSIONS, locales=("de-DE", "en-US"), sprache="en", ersetzen=False, **kwargs):
        out, sleeps = io.StringIO(), []
        extra = {"ersetzen": True} if ersetzen else {}
        with contextlib.redirect_stdout(out):
            si.platzieren(client, APP, sprache, versions, self.localizations(locales), sleep=sleeps.append,
                          root=self.root, **extra, **kwargs)
        return out.getvalue(), sleeps


def ready_library(names=EN_NAMES, prefix="R", state="PREPARE_FOR_SUBMISSION"):
    return [{"id": f"{prefix}{i}", "referenceName": name, "state": state} for i, name in enumerate(names)]


def german_page():
    """Die de-DE-Seite wie in der Store-Probe 42519049719: 5 iPhone, 5 iPad, 2 Watch, alle ACTIVE."""
    images, slots = [], []
    for group, count in DE_COUNTS.items():
        for n in range(count):
            image_id = f"G-{group}-{n}"
            images.append({"id": image_id, "referenceName": f"de-{group.lower()}-{n}", "state": "PREPARE_FOR_SUBMISSION"})
            slots.append({"id": f"D-{group}-{n}", "image": image_id, "loc": LOC_DE, "group": group, "state": "ACTIVE"})
    return images, slots


def en_slots(names, prefix="E"):
    """Vorhandene en-US-Platzierungen der genannten Plan-Bilder (Kennungen aus `ready_library`), Zustand ACTIVE."""
    group_of = {name: group for group, members in EN_GROUPS.items() for name in members}
    return [{"id": f"{prefix}{i}", "image": f"R{EN_NAMES.index(name)}", "loc": LOC_EN, "group": group_of[name],
             "state": "ACTIVE"} for i, name in enumerate(names)]


def place_client(library=None, en=(), **kwargs):
    """Bibliothek mit den 12 bereiten en-Bildern und der de-DE-Seite; `en` = schon vorhandene en-US-Platzierungen."""
    german_images, german_slots = german_page()
    images = (ready_library() if library is None else library) + german_images
    return FakeClient(images=images, slots=german_slots + list(en), **kwargs)


class PlanTests(NeedsModule):
    def test_plan_names_and_groups(self):
        entries = si.plan("en", hashed=True)
        groups = {"iphone": IPHONE, "ipad": IPAD, "watch": WATCH}
        for entry, plain in zip(entries, EN_PLAIN, strict=True):
            path = Path(entry["path"]).resolve()
            self.assertEqual(entry["reference"], f"{plain}-{digest(path.read_bytes())}")
            device = entry["reference"].split("-")[1]
            self.assertEqual(entry["group"], groups[device], entry["reference"])
            self.assertEqual(path.parent.parent, (ROOT / "docs/store/screenshots/en").resolve())
            self.assertEqual(path.name, plain.split("-", 2)[2] + ".png")
            self.assertTrue(path.exists(), path)
        self.assertFalse([e for e in entries if "mac" in e["reference"]])
        self.assertEqual([(e["width"], e["height"]) for e in entries[:1] + entries[5:6] + entries[10:11]],
                         [(1206, 2622), (2064, 2752), (416, 496)])


class LesenTests(NeedsModule):
    def test_read_only_never_writes(self):
        images = [{"id": "H1", "referenceName": "hell-16x9", "state": "PREPARE_FOR_SUBMISSION"},
                  {"id": "R0", "referenceName": EN_NAMES[0], "state": "AWAITING_UPLOAD"}]
        client = FakeClient(images=images, placements={"H1": [{"id": "P1"}]})
        text = self.run_lesen(client)
        self.assertEqual(client.writes(), [])
        self.assertTrue(all(call[0] == "GET" for call in client.calls))
        self.assertIn("1.0.1", text)
        self.assertIn("en-US", text)
        for group in (IPHONE, IPAD, WATCH):
            self.assertRegex(text, rf"{group}\b.*maxCount=10")
        self.assertRegex(text, r"hell-16x9.*PREPARE_FOR_SUBMISSION.*platzierungen=1")
        self.assertRegex(text, rf"plan {EN_NAMES[0]} vorhanden")
        self.assertRegex(text, rf"plan {EN_NAMES[-1]} fehlt")
        self.assertRegex(text, r"(?m)^::warning::.*Mac")


class UploadTests(NeedsModule):
    def test_upload_creates_all_and_never_places(self):
        client = FakeClient()
        state, out = self.run_upload(client)
        self.assertEqual(state, "bereit")
        self.assertEqual(sorted(call[2]["referenceName"] for call in client.posts()), sorted(EN_NAMES))
        for call in client.posts():
            self.assertEqual(call[2]["category"], CATEGORY)
            self.assertEqual(call[3], {"assetLibrary": {"data": {"type": "appAssetLibraries", "id": LIBRARY}}})
            self.assertEqual(call[2]["fileName"], "-".join(call[2]["referenceName"].split("-")[2:-1]) + ".png")
            self.assertGreater(call[2]["fileSize"], 0)
        self.assertEqual(len([c for c in client.calls if c[0] == "PUT"]), len(EN_NAMES))
        patches = [c for c in client.calls if c[0] == "PATCH"]
        self.assertEqual(len(patches), len(EN_NAMES))
        self.assertTrue(all(c[2] == {"uploaded": True} for c in patches))
        self.assertTrue(all(item["state"] == "PREPARE_FOR_SUBMISSION" for item in client.images.values()))
        self.assertEqual({c[0] for c in client.writes()}, {"POST", "PUT", "PATCH"})
        paths = " ".join(str(c[1]) for c in client.calls)
        for forbidden in ("appAssetLibraryPlacements", "OrderingRequests", "Submission"):
            self.assertNotIn(forbidden, paths)
        self.assertEqual(client.deletes(), [])
        self.assertNotIn("Submission", Path(si.__file__).read_text())

    def test_second_run_creates_nothing(self):
        client = FakeClient()
        self.run_upload(client)
        before = len(client.writes())
        state, out = self.run_upload(client)
        self.assertEqual(state, "bereit")
        self.assertEqual(len(client.writes()), before)
        for name in EN_NAMES:
            self.assertIn(f"bild {name} schon vorhanden, übersprungen", out)

    def test_existing_names_of_other_language_are_untouched(self):
        others = [{"id": "D1", "referenceName": "01-start", "state": "PREPARE_FOR_SUBMISSION"},
                  {"id": "D2", "referenceName": "de-iphone-01-start", "state": "PREPARE_FOR_SUBMISSION"},
                  {"id": "D3", "referenceName": "en-iphone-01-start", "state": "APPROVED"},
                  {"id": "D4", "referenceName": DE_NAMES[0], "state": "PREPARE_FOR_SUBMISSION"}]
        client = FakeClient(images=others)
        self.run_upload(client)
        for other in others:
            self.assertEqual(client.images[other["id"]], other)
        touched = [c for c in client.writes() if c[0] == "PATCH" and c[1].rsplit("/", 1)[1] in ("D1", "D2", "D3", "D4")]
        self.assertEqual(touched, [])
        self.assertTrue(all(c[2]["referenceName"].startswith("en-") for c in client.posts()))
        self.assertEqual(len(client.posts()), len(EN_NAMES))


class AbortTests(NeedsModule):
    def assert_aborts(self, needle, client=None, **kwargs):
        client = client or FakeClient()
        with self.assertRaises(Fatal) as caught:
            self.run_upload(client, **kwargs)
        self.assertEqual(client.writes(), [], needle)
        self.assertIn(needle, str(caught.exception))

    def test_aborts_before_any_write(self):
        with self.subTest("keine bearbeitbare iOS-Version"):
            self.assert_aborts("IOS", versions=[IOS_OLD, MAC_OLD])
        with self.subTest("zwei bearbeitbare iOS-Versionen"):
            twin = {"id": "V102", "attributes": {**IOS["attributes"], "versionString": "1.0.2"}}
            self.assert_aborts("IOS", versions=[IOS, twin, MAC_OLD])
        with self.subTest("keine en-US-Lokalisierung"):
            self.assert_aborts("en-US", locales=("de-DE",))
        with self.subTest("Gruppe fehlt in den Referenzdaten"):
            self.assert_aborts(WATCH, client=FakeClient(ref=refdata(groups=(IPHONE, IPAD))))
        with self.subTest("mehr Bilder als maxCount"):
            self.assert_aborts(IPAD, client=FakeClient(ref=refdata(limits={IPHONE: 10, IPAD: 4, WATCH: 10})))
        with self.subTest("Bilddatei fehlt"):
            self.write_tree(self.manifest, skip=("ipad/03-neu.png",))
            self.assert_aborts("03-neu.png")
        with self.subTest("Pixelmaß weicht ab"):
            self.write_tree(self.manifest, sizes={"watch": (410, 502)})
            self.assert_aborts("410x502")


class MacTests(NeedsModule):
    def test_mac_without_editable_version_is_skipped_with_warning(self):
        client = FakeClient()
        state, out = self.run_upload(client)
        self.assertEqual(state, "bereit")
        warnings = [line for line in out.splitlines() if line.startswith("::warning::")]
        self.assertEqual(len(warnings), 1)
        self.assertIn("Mac", warnings[0])
        self.assertFalse([c for c in client.posts() if "mac" in c[2]["referenceName"]])
        self.assertEqual(self.asked, ["V101"])


class StateTests(NeedsModule):
    def test_failed_processing_is_an_error(self):
        client = FakeClient(fail=[EN_NAMES[8]])
        with self.assertRaises(Fatal) as caught:
            self.run_upload(client)
        self.assertIn("Bild entspricht keiner Spec", str(caught.exception))
        self.assertIn(EN_NAMES[8], str(caught.exception))

    def test_ready_check_requires_ready_and_allows_placement(self):
        images = ready_library()
        self.assertEqual(si.check_ready(FakeClient(images=images), LIBRARY, EN_NAMES), "bereit")
        placed = FakeClient(images=images, placements={"R7": [{"id": "P1"}]})
        self.assertEqual(si.check_ready(placed, LIBRARY, EN_NAMES), "bereit")
        waiting = copy.deepcopy(images)
        waiting[3]["state"] = "AWAITING_UPLOAD"
        with self.assertRaises(Fatal) as caught:
            si.check_ready(FakeClient(images=waiting), LIBRARY, EN_NAMES)
        self.assertIn(EN_NAMES[3], str(caught.exception))
        self.assertIn("AWAITING_UPLOAD", str(caught.exception))
        with self.assertRaises(Fatal) as caught:
            si.check_ready(FakeClient(images=images[:-1]), LIBRARY, EN_NAMES)
        self.assertIn(EN_NAMES[-1], str(caught.exception))

    def test_waiting_image_from_broken_run_heals_on_second_run(self):
        """#810 AC-10: Lauf 1 brach nach dem Anlegen ab (S1 in AWAITING_UPLOAD); Lauf 2 löscht die Reservierung, legt neu an
        und endet bereit; ein weiterer Lauf schreibt nichts mehr."""
        stuck = [{"id": "S1", "referenceName": EN_NAMES[10], "state": "AWAITING_UPLOAD"}]
        client = FakeClient(images=stuck)
        state, out = self.run_upload(client)
        self.assertEqual(state, "bereit")
        self.assertEqual(client.deletes(), ["/v1/appAssetLibraryImages/S1"])
        self.assertNotIn("S1", client.images)
        self.assertEqual(len([c for c in client.posts() if c[2]["referenceName"] == EN_NAMES[10]]), 1)
        self.assertIn(f"bild {EN_NAMES[10]} war AWAITING_UPLOAD, Reservierung gelöscht, neu angelegt", out)
        self.assertEqual(sorted(item["referenceName"] for item in client.images.values()), sorted(EN_NAMES))
        self.assertTrue(all(item["state"] == "PREPARE_FOR_SUBMISSION" for item in client.images.values()))
        before = len(client.writes())
        state, _ = self.run_upload(client)
        self.assertEqual(state, "bereit")
        self.assertEqual(len(client.writes()), before)

    def test_errors_from_existing_images_carry_the_name(self):
        """#810 AC-10: Fehler der gemeinsamen Funktion tragen `{name}: ` vorn, Vorprüfung ohne Schreibaufruf."""
        with self.subTest("DELETE 409"):
            stuck = [{"id": "S1", "referenceName": EN_NAMES[10], "state": "AWAITING_UPLOAD"}]
            client = FakeClient(images=stuck, delete_answers={"S1": 409})
            with self.assertRaises(Fatal) as caught:
                self.run_upload(client)
            self.assertTrue(str(caught.exception).startswith(f"{EN_NAMES[10]}: "), str(caught.exception))
            self.assertEqual(client.deletes(), ["/v1/appAssetLibraryImages/S1"])
        with self.subTest("FAILED vor jedem Schreiben"):
            broken = [{"id": "S2", "referenceName": EN_NAMES[7], "state": "FAILED"}]
            client = FakeClient(images=broken)
            with self.assertRaises(Fatal) as caught:
                self.run_upload(client)
            self.assertTrue(str(caught.exception).startswith(f"{EN_NAMES[7]}: "), str(caught.exception))
            self.assertIn("FAILED", str(caught.exception))
            self.assertEqual(client.writes(), [])

    def test_fake_client_rejects_delete_outside_awaiting_upload(self):
        """#810 AC-11: die Attrappe lässt ein Löschen anderer Zustände nie durch; Platzierungen bleiben löschbar (#996)."""
        for state in ("PREPARE_FOR_SUBMISSION", "APPROVED", "UPLOAD_COMPLETE", "FAILED", "ARCHIVED"):
            with self.subTest(state):
                client = FakeClient(images=[{"id": "S1", "referenceName": EN_NAMES[0], "state": state}])
                with self.assertRaises(AssertionError):
                    client.delete("/v1/appAssetLibraryImages/S1")
                self.assertIn("S1", client.images)
        placed = FakeClient(slots=[{"id": "P1", "image": "S1", "loc": "L-en-US", "group": IPHONE, "state": "ACTIVE"}])
        self.assertTrue(placed.delete("/v1/appAssetLibraryPlacements/P1"))


class MainTests(unittest.TestCase):
    def setUp(self):
        if si is None:
            self.fail("scripts/asc_store_images.py fehlt")

    def test_language_input_is_checked(self):
        for argv in (["asc_store_images.py", "hochladen", "fr"], ["asc_store_images.py", "lesen", "fr"],
                     ["asc_store_images.py", "platzieren", "fr"], ["asc_store_images.py", "ordnen", "en"],
                     ["asc_store_images.py", "lesen"]):
            with self.subTest(argv=argv), mock.patch.object(si, "read_config") as config, \
                    mock.patch.object(si, "find_app_id") as find, mock.patch.object(si, "Client") as client:
                err = io.StringIO()
                with contextlib.redirect_stderr(err), contextlib.redirect_stdout(io.StringIO()):
                    code = si.main(argv)
                self.assertEqual(code, 2)
                self.assertTrue(err.getvalue().strip())
                config.assert_not_called()
                find.assert_not_called()
                client.assert_not_called()


class WorkflowFileTests(unittest.TestCase):
    def test_workflow_runs_tests_first_and_hides_the_key(self):
        path = ROOT / ".github/workflows/asc-store-images.yml"
        self.assertTrue(path.exists(), path)
        text = path.read_text()
        tests = text.find("python3 -m unittest scripts/test_asc_store_images.py")
        run = text.find("python3 scripts/asc_store_images.py")
        self.assertGreater(tests, -1)
        self.assertGreater(run, tests)
        self.assertIn("workflow_dispatch", text)
        self.assertIn("pull_request", text)
        self.assertIn("github.event_name == 'workflow_dispatch'", text)
        self.assertIn("umask 077", text)
        self.assertIn("trap", text)
        for line in text.splitlines():
            if "echo" in line or "cat " in line:
                self.assertNotIn("ASC_PRIVATE_KEY", line)


class PlaceTests(NeedsModule):
    """4c-2: Platzieren auf en-US, Ordnen nur bei Abweichung, Wiederholung ohne Doppelanlage."""

    def assert_manifest_order(self, client):
        for group, names in EN_GROUPS.items():
            self.assertEqual(client.names(LOC_EN, group), names, group)

    def test_place_creates_all_in_manifest_order(self):
        client = place_client()
        self.run_place(client)
        posts = client.placement_posts()
        self.assertEqual(len(posts), 12)
        by_id = {item["id"]: item["referenceName"] for item in client.images.values()}
        created = {}
        for _, _, attributes, relationships in posts:
            self.assertEqual(attributes["placementType"], SHOT)
            self.assertEqual(relationships["appStoreVersionLocalization"]["data"],
                             {"type": "appStoreVersionLocalizations", "id": LOC_EN})
            created.setdefault(attributes["placementGroup"], []).append(by_id[relationships["image"]["data"]["id"]])
        self.assertEqual(created, EN_GROUPS)
        self.assertEqual({group: len(names) for group, names in created.items()}, {IPHONE: 5, IPAD: 5, WATCH: 2})
        self.assert_manifest_order(client)

    def test_place_orders_only_on_difference(self):
        with self.subTest("Reihenfolge stimmt schon"):
            client = place_client()
            self.run_place(client)
            self.assertEqual(client.ordering_posts(), [])
        with self.subTest("Apple liefert die neuen Platzierungen umgekehrt"):
            client = place_client(reverse_new=True)
            self.run_place(client)
            orders = client.ordering_posts()
            self.assertEqual(sorted(call[2]["placementGroup"] for call in orders), sorted(EN_GROUPS))
            for _, _, attributes, relationships in orders:
                self.assertEqual(relationships["appStoreVersionLocalization"]["data"]["id"], LOC_EN)
                ids = [item["id"] for item in relationships["orderedPlacements"]["data"]]
                image_of = {slot["id"]: client.images[slot["image"]]["referenceName"] for slot in client.slots}
                self.assertEqual([image_of[i] for i in ids], EN_GROUPS[attributes["placementGroup"]])
            self.assert_manifest_order(client)

    def test_second_run_places_nothing(self):
        client = place_client()
        self.run_place(client)
        before = len(client.writes())
        out, _ = self.run_place(client)
        self.assertEqual(len(client.writes()), before)
        for name in EN_NAMES:
            self.assertIn(f"platzierung {name} schon platziert, übersprungen", out)
        self.assert_manifest_order(client)

    def test_resume_after_partial_run_places_only_missing(self):
        client = place_client(en=en_slots(EN_NAMES[:3]))
        self.run_place(client)
        placed = [client.images[call[3]["image"]["data"]["id"]]["referenceName"] for call in client.placement_posts()]
        self.assertEqual(sorted(placed), sorted(EN_NAMES[3:]))
        self.assert_manifest_order(client)
        for group in EN_GROUPS:
            names = client.names(LOC_EN, group)
            self.assertEqual(len(names), len(set(names)), group)


class PlaceGuardTests(NeedsModule):
    """4c-2: alles, was das Platzieren verhindert, greift vor dem ersten Schreiben; de-DE wird nie beschrieben."""

    def assert_aborts(self, needles, client=None, **kwargs):
        client = client or place_client()
        with self.assertRaises(Fatal) as caught:
            self.run_place(client, **kwargs)
        self.assertEqual(client.writes(), [], needles)
        for needle in needles:
            self.assertIn(needle, str(caught.exception))

    def test_foreign_placement_aborts_without_write(self):
        foreign = {"id": "X1", "referenceName": "fremd-von-hand", "state": "PREPARE_FOR_SUBMISSION"}
        slot = {"id": "XP", "image": "X1", "loc": LOC_EN, "group": IPAD, "state": "ACTIVE"}
        self.assert_aborts((IPAD, "fremd-von-hand"), client=place_client(library=ready_library() + [foreign], en=[slot]))

    def test_duplicate_placement_of_same_image_aborts(self):
        twice = en_slots([EN_NAMES[1]], prefix="A") + en_slots([EN_NAMES[1]], prefix="B")
        self.assert_aborts((EN_NAMES[1],), client=place_client(en=twice))

    def test_preflight_aborts_before_any_write(self):
        with self.subTest("keine bearbeitbare iOS-Version"):
            self.assert_aborts(("IOS",), versions=[IOS_OLD, MAC_OLD])
        with self.subTest("zwei bearbeitbare iOS-Versionen"):
            twin = {"id": "V102", "attributes": {**IOS["attributes"], "versionString": "1.0.2"}}
            self.assert_aborts(("IOS",), versions=[IOS, twin, MAC_OLD])
        with self.subTest("keine en-US-Lokalisierung"):
            self.assert_aborts(("en-US",), locales=("de-DE",))
        with self.subTest("Plan-Bild fehlt in der Bibliothek"):
            self.assert_aborts((EN_NAMES[-1],), client=place_client(library=ready_library(EN_NAMES[:-1])))
        with self.subTest("Plan-Bild wartet noch auf den Upload"):
            waiting = ready_library()
            waiting[6]["state"] = "AWAITING_UPLOAD"
            self.assert_aborts((EN_NAMES[6], "AWAITING_UPLOAD"), client=place_client(library=waiting))
        with self.subTest("Gruppe fehlt in den Referenzdaten"):
            client = place_client()
            client.refdata = refdata(groups=(IPHONE, IPAD))
            self.assert_aborts((WATCH,), client=client)
        with self.subTest("mehr Bilder als maxCount"):
            client = place_client()
            client.refdata = refdata(limits={IPHONE: 4, IPAD: 10, WATCH: 10})
            self.assert_aborts((IPHONE,), client=client)

    def test_never_deletes_submits_or_writes_german(self):
        client = place_client(reverse_new=True)
        before = copy.deepcopy([slot for slot in client.slots if slot["loc"] == LOC_DE])
        self.run_place(client)
        self.run_place(client)
        self.assertTrue(client.placement_posts())
        self.assertTrue(client.ordering_posts())
        for call in client.calls:
            self.assertNotEqual(call[0], "DELETE")
            self.assertNotIn("submission", str(call[1]).lower())
        for call in client.writes():
            self.assertEqual(call[0], "POST", call[:2])
            body = json.dumps(call[3])
            self.assertIn(LOC_EN, body)
            self.assertNotIn(LOC_DE, body)
        self.assertEqual([slot for slot in client.slots if slot["loc"] == LOC_DE], before)
        for group, count in DE_COUNTS.items():
            self.assertEqual(len(client.names(LOC_DE, group)), count, group)

    def test_processing_waits_and_failure_is_an_error(self):
        client = place_client(processing=3)
        _, sleeps = self.run_place(client)
        self.assertTrue(sleeps)
        self.assertTrue(all(slot["state"] == "ACTIVE" for slot in client.slots))
        client = place_client(placement_fail=[EN_NAMES[8]])
        with self.assertRaises(Fatal) as caught:
            self.run_place(client)
        for needle in (EN_NAMES[8], "FAILED", "Platzierung abgelehnt"):
            self.assertIn(needle, str(caught.exception))

    def test_verification_detects_wrong_order_or_count(self):
        with self.subTest("Ordnen wirkt nicht"):
            client = place_client(reverse_new=True, ignore_ordering=True)
            with self.assertRaises(Fatal) as caught:
                self.run_place(client)
            self.assertRegex(str(caught.exception), f"{IPHONE}|{IPAD}|{WATCH}")
        with self.subTest("eine Platzierung fehlt nach dem Anlegen"):
            client = place_client(lose=[EN_NAMES[4]])
            with self.assertRaises(Fatal) as caught:
                self.run_place(client)
            text = str(caught.exception)
            self.assertIn(IPHONE, text)
            self.assertIn(EN_NAMES[4], text)
        with self.subTest("richtiger Stand"):
            out, _ = self.run_place(place_client())
            self.assertRegex(out, r"de-DE\D*5/5/2 unverändert")


class PlaceReadTests(NeedsModule):
    def test_lesen_shows_en_placements_and_never_writes(self):
        client = place_client(en=en_slots(EN_GROUPS[IPHONE]))
        text = self.run_lesen(client)
        self.assertTrue(all(call[0] == "GET" for call in client.calls))
        for position, name in enumerate(EN_GROUPS[IPHONE], start=1):
            self.assertRegex(text, rf"(?m)^platzierung {IPHONE} {position} {name} zustand=ACTIVE$")
        self.assertLess(text.find(EN_GROUPS[IPHONE][0] + " zustand"), text.find(EN_GROUPS[IPHONE][4] + " zustand"))
        for group in (IPAD, WATCH):
            self.assertRegex(text, rf"(?m)^platzierung {group} keine$")

    def test_upload_ready_check_allows_placement(self):
        client = place_client(en=en_slots(EN_NAMES))
        state, out = self.run_upload(client)
        self.assertEqual(state, "bereit")
        self.assertEqual(client.writes(), [])
        for name in EN_NAMES:
            self.assertIn(f"bild {name} schon vorhanden, übersprungen", out)


class PlaceWorkflowTests(unittest.TestCase):
    def test_workflow_offers_platzieren_and_serializes(self):
        text = (ROOT / ".github/workflows/asc-store-images.yml").read_text()
        options = text[text.find("aktion:"):text.find("sprache:")]
        for option in ("- lesen", "- hochladen", "- platzieren"):
            self.assertIn(option, options)
        self.assertRegex(text, r"(?m)^concurrency:")
        self.assertIn("group: asc-store-images", text)
        self.assertRegex(text, r"cancel-in-progress:\s*false")
        self.assertIn('scripts/asc_store_images.py "$AKTION" "$SPRACHE"', text)
        self.assertLess(text.find("python3 -m unittest scripts/test_asc_store_images.py"),
                        text.find("python3 scripts/asc_store_images.py"))


MAC = {"id": "M101", "attributes": {"platform": "MAC_OS", "versionString": "1.0.1", "appStoreState": "PREPARE_FOR_SUBMISSION"}}
MAC_GROUP = "MAC_PROFILE"
MAC_NAMES = [hashed(f"en-mac-{n}") for n in ("01-start", "03-neu", "04-detail", "05-erledigt")]
MLOC_EN, MLOC_DE = "ML-en-US", "ML-de-DE"
MAC_VERSIONS = [IOS, IOS_OLD, MAC, MAC_OLD]


def mac_ready(names=MAC_NAMES):
    return [{"id": f"RM{i}", "referenceName": name, "state": "PREPARE_FOR_SUBMISSION"} for i, name in enumerate(names)]


def mac_de_slots():
    """Die vier von Apple übernommenen deutschen Mac-Bilder (Store-Lesen 2026-11-09), alle ACTIVE."""
    return ([{"id": f"MD{n}", "image": f"MG{n}", "loc": MLOC_DE, "group": MAC_GROUP, "state": "ACTIVE"} for n in range(4)],
            [{"id": f"MG{n}", "referenceName": f"de-mac-{n}", "state": "PREPARE_FOR_SUBMISSION"} for n in range(4)])


def mac_en_slots(names, prefix="ME"):
    return [{"id": f"{prefix}{i}", "image": f"RM{MAC_NAMES.index(name)}", "loc": MLOC_EN, "group": MAC_GROUP,
             "state": "ACTIVE"} for i, name in enumerate(names)]


def mac_client(library=None, en=(), **kwargs):
    """Bibliothek mit den vier bereiten Mac-Bildern und der deutschen Mac-Seite; `en` = vorhandene Mac-en-US-Platzierungen."""
    de_slots, de_images = mac_de_slots()
    images = (mac_ready() if library is None else library) + de_images
    return FakeClient(images=images, slots=de_slots + list(en), **kwargs)


class MacNeeds(NeedsModule):
    """Wie NeedsModule; die Lokalisierungen der bearbeitbaren Mac-Version tragen eigene Kennungen (`ML-…`)."""

    def run_mac(self, action, client, versions=MAC_VERSIONS, locales=("de-DE", "en-US"), plattform="mac"):
        out, sleeps = io.StringIO(), []
        with contextlib.redirect_stdout(out):
            if action == "lesen":
                si.lesen(client, APP, "en", versions, self.localizations(locales), root=self.root, plattform=plattform)
            elif action == "hochladen":
                si.upload(client, APP, "en", versions, self.localizations(locales), sleep=sleeps.append, root=self.root,
                          plattform=plattform)
            else:
                si.platzieren(client, APP, "en", versions, self.localizations(locales), sleep=sleeps.append,
                              root=self.root, plattform=plattform)
        return out.getvalue()


class MacPlanTests(MacNeeds):
    def test_mac_plan_is_only_mac_and_ios_plan_unchanged(self):
        entries = si.plan("en", ROOT / "docs/store/screenshots", "mac", hashed=True)
        self.assertEqual([e["reference"].rsplit("-", 1)[0] for e in entries], [n.rsplit("-", 1)[0] for n in MAC_NAMES])
        for entry in entries:
            self.assertEqual(entry["reference"].rsplit("-", 1)[1], digest(Path(entry["path"]).read_bytes()))
        for entry in entries:
            self.assertEqual((entry["group"], entry["width"], entry["height"]), (MAC_GROUP, 1280, 800))
            self.assertTrue(Path(entry["path"]).exists(), entry["path"])
        ios = si.plan("en", hashed=True)
        self.assertEqual([e["reference"].rsplit("-", 1)[0] for e in ios], EN_PLAIN)
        self.assertEqual(len(ios), 12)
        self.assertFalse([e for e in ios if "mac" in e["reference"]])


class MacPlaceTests(MacNeeds):
    def test_mac_place_creates_four_on_mac_localization_only(self):
        client = mac_client()
        out = self.run_mac("platzieren", client)
        posts = client.placement_posts()
        by_id = {item["id"]: item["referenceName"] for item in client.images.values()}
        self.assertEqual([by_id[c[3]["image"]["data"]["id"]] for c in posts], MAC_NAMES)
        for _, _, attributes, relationships in posts:
            self.assertEqual(attributes, {"placementType": SHOT, "placementGroup": MAC_GROUP})
            self.assertEqual(relationships["appStoreVersionLocalization"]["data"],
                             {"type": "appStoreVersionLocalizations", "id": MLOC_EN})
        self.assertEqual(client.names(MLOC_EN, MAC_GROUP), MAC_NAMES)
        self.assertEqual(client.names(MLOC_DE, MAC_GROUP), [f"de-mac-{n}" for n in range(4)])
        self.assertEqual(self.asked[0], "M101")
        self.assertLessEqual(set(self.asked), {"M101", "M100"})
        for call in client.calls:
            for foreign in (IPHONE, IPAD, WATCH, LOC_EN, LOC_DE):
                self.assertNotRegex(" ".join(str(part) for part in call), rf"(?<![A-Za-z]){re.escape(foreign)}", call)
        self.assertRegex(out, r"(?m)^gegenprobe MAC_PROFILE 4 in Manifest-Reihenfolge$")
        self.assertIn("de-DE 4 unverändert", out)

    def test_mac_second_run_places_nothing(self):
        client = mac_client()
        self.run_mac("platzieren", client)
        before = len(client.writes())
        out = self.run_mac("platzieren", client)
        self.assertEqual(len(client.writes()), before)
        for name in MAC_NAMES:
            self.assertIn(f"platzierung {name} schon platziert, übersprungen", out)

    def test_mac_orders_only_on_difference(self):
        with self.subTest("Reihenfolge stimmt schon"):
            client = mac_client()
            self.run_mac("platzieren", client)
            self.assertEqual(client.ordering_posts(), [])
        with self.subTest("Apple liefert die neuen Platzierungen umgekehrt"):
            client = mac_client(reverse_new=True)
            self.run_mac("platzieren", client)
            orders = client.ordering_posts()
            self.assertEqual([call[2] for call in orders], [{"placementGroup": MAC_GROUP}])
            self.assertEqual(orders[0][3]["appStoreVersionLocalization"]["data"]["id"], MLOC_EN)
            image_of = {slot["id"]: client.images[slot["image"]]["referenceName"] for slot in client.slots}
            ids = [item["id"] for item in orders[0][3]["orderedPlacements"]["data"]]
            self.assertEqual([image_of[i] for i in ids], MAC_NAMES)
            self.assertEqual(client.names(MLOC_EN, MAC_GROUP), MAC_NAMES)

    def test_mac_foreign_or_duplicate_aborts_without_write(self):
        foreign = [{"id": "MX", "image": "MG0", "loc": MLOC_EN, "group": MAC_GROUP, "state": "ACTIVE"}]
        twice = mac_en_slots(MAC_NAMES[:1]) + mac_en_slots(MAC_NAMES[:1], prefix="MY")
        for label, en, needle in (("fremd", foreign, "fremde"), ("doppelt", twice, "2x")):
            with self.subTest(label):
                client = mac_client(en=en)
                with self.assertRaises(Fatal) as caught:
                    self.run_mac("platzieren", client)
                self.assertEqual(client.writes(), [])
                self.assertIn(needle, str(caught.exception))

    def test_mac_preflight_aborts_before_any_write(self):
        def aborts(needle, client=None, **kwargs):
            client = client or mac_client()
            with self.assertRaises(Fatal) as caught:
                self.run_mac("platzieren", client, **kwargs)
            self.assertEqual(client.writes(), [], needle)
            self.assertIn(needle, str(caught.exception))
        with self.subTest("keine bearbeitbare Mac-Version"):
            aborts("MAC_OS", versions=[IOS, IOS_OLD, MAC_OLD])
        with self.subTest("zwei bearbeitbare Mac-Versionen"):
            twin = {"id": "M102", "attributes": {**MAC["attributes"], "versionString": "1.0.2"}}
            aborts("MAC_OS", versions=[IOS, MAC, twin])
        with self.subTest("keine en-US-Lokalisierung"):
            aborts("en-US", locales=("de-DE",))
        with self.subTest("Mac-Bild fehlt"):
            aborts("en-mac-05-erledigt", client=mac_client(library=mac_ready(MAC_NAMES[:3])))
        with self.subTest("Mac-Bild nicht bereit"):
            library = mac_ready()
            library[3]["state"] = "AWAITING_UPLOAD"
            aborts("AWAITING_UPLOAD", client=mac_client(library=library))
        with self.subTest("MAC_PROFILE fehlt in den Referenzdaten"):
            aborts(MAC_GROUP, client=mac_client(ref=refdata(groups=(IPHONE, IPAD, WATCH))))
        with self.subTest("maxCount zu klein"):
            aborts(MAC_GROUP, client=mac_client(ref=refdata(limits={IPHONE: 10, IPAD: 10, WATCH: 10, MAC_GROUP: 3})))
        with self.subTest("Pixelmaß weicht ab"):
            self.write_tree(self.manifest, sizes={"mac": (1280, 801)})
            aborts("1280x801")

    def test_never_deletes_submits_or_writes_german_on_mac(self):
        client = mac_client(reverse_new=True)
        self.run_mac("platzieren", client)
        self.run_mac("platzieren", client)
        allowed = {"/v1/appAssetLibraryImages", PLACEMENTS, ORDERING}
        for call in client.writes():
            self.assertEqual(call[0], "POST", call)
            self.assertIn(call[1], allowed, call)
            if call[1] != "/v1/appAssetLibraryImages":
                self.assertEqual(call[3]["appStoreVersionLocalization"]["data"]["id"], MLOC_EN, call)
        self.assertFalse([c for c in client.calls if c[0] == "DELETE" or "submission" in str(c).lower()])
        self.assertEqual(len(client.names(MLOC_DE, MAC_GROUP)), 4)


class MacUploadReadTests(MacNeeds):
    def test_mac_upload_creates_only_missing_mac_images(self):
        client = FakeClient()
        self.run_mac("hochladen", client)
        posts = client.posts()
        self.assertEqual([c[2]["referenceName"] for c in posts], MAC_NAMES)
        for call in posts:
            self.assertEqual(call[2]["category"], CATEGORY)
        self.assertEqual(len([c for c in client.calls if c[0] == "PUT"]), 4)
        self.assertEqual(len([c for c in client.calls if c[0] == "PATCH" and c[2].get("uploaded")]), 4)
        self.assertEqual({i["state"] for i in client.images.values()}, {"PREPARE_FOR_SUBMISSION"})
        self.run_mac("hochladen", client)
        self.assertEqual(len(client.posts()), 4)

    def test_ios_run_untouched_by_mac_images(self):
        mac_slots = mac_en_slots(MAC_NAMES)
        client = place_client(library=ready_library() + mac_ready(), en=mac_slots)
        out = self.run_mac("platzieren", client, plattform="ios")
        self.assertEqual(len(client.placement_posts()), 12)
        for _, _, _, relationships in client.placement_posts():
            self.assertEqual(relationships["appStoreVersionLocalization"]["data"]["id"], LOC_EN)
        self.assertEqual(self.asked[0], "V101")
        self.assertLessEqual(set(self.asked), {"V101", "V100"})
        self.assertFalse([c for c in client.calls if MAC_GROUP in str(c) or MLOC_EN in str(c)])
        self.assertRegex(out, r"(?m)^::warning::.*Mac")

    def test_mac_lesen_shows_group_and_placements_and_never_writes(self):
        client = mac_client(en=mac_en_slots(MAC_NAMES[:2]))
        text = self.run_mac("lesen", client)
        self.assertTrue(all(call[0] == "GET" for call in client.calls))
        self.assertIn("en-US vorhanden", text)
        self.assertRegex(text, rf"{MAC_GROUP}\b.*maxCount=10")
        self.assertRegex(text, rf"kategorie {SHOT}={CATEGORY}")
        self.assertRegex(text, rf"plan {MAC_NAMES[0]} vorhanden")
        self.assertRegex(text, rf"plan {MAC_NAMES[3]} vorhanden")
        self.assertRegex(text, rf"(?m)^platzierung {MAC_GROUP} 1 {MAC_NAMES[0]} zustand=ACTIVE$")
        self.assertRegex(text, rf"(?m)^platzierung {MAC_GROUP} 2 {MAC_NAMES[1]} zustand=ACTIVE$")
        for group in (IPHONE, IPAD, WATCH):
            self.assertNotIn(group, text)
        empty = self.run_mac("lesen", mac_client())
        self.assertRegex(empty, rf"(?m)^platzierung {MAC_GROUP} keine$")


class MacMainTests(unittest.TestCase):
    def setUp(self):
        if si is None:
            self.fail("scripts/asc_store_images.py fehlt")

    def run_main(self, *args, action="platzieren"):
        with mock.patch.object(si, "read_config"), mock.patch.object(si, "find_app_id"), \
                mock.patch.object(si, "Client"), mock.patch.object(si, "app_versions"), \
                mock.patch.object(si, "localizations"), mock.patch.object(si, action) as called:
            out, err = io.StringIO(), io.StringIO()
            with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
                code = si.main(["asc_store_images.py", *args])
        return code, called, out.getvalue(), err.getvalue()

    @staticmethod
    def platform_of(called):
        call = called.call_args
        return call.kwargs.get("plattform") or ("mac" if "mac" in call.args else "ios")

    def test_main_platform_argument(self):
        for args, action, expected in ((("platzieren", "en", "mac"), "platzieren", "mac"),
                                       (("lesen", "en", "ios"), "lesen", "ios"),
                                       (("lesen", "en"), "lesen", "ios"),
                                       (("platzieren", "en", "ios"), "platzieren", "ios")):
            with self.subTest(args=args):
                code, called, _, _ = self.run_main(*args, action=action)
                self.assertEqual(code, 0)
                called.assert_called_once()
                self.assertEqual(self.platform_of(called), expected)
        for args in (("lesen", "en", "tv"), ("lesen", "en", "mac", "x"), ("hochladen", "en", "")):
            with self.subTest(args=args):
                code, called, _, err = self.run_main(*args, action="lesen")
                self.assertEqual(code, 2)
                called.assert_not_called()
                self.assertTrue(err.strip())


class MacWorkflowTests(unittest.TestCase):
    def test_workflow_offers_plattform(self):
        text = (ROOT / ".github/workflows/asc-store-images.yml").read_text()
        start = text.find("plattform:")
        self.assertGreater(start, -1)
        block = text[start:text.find("pull_request:")]
        self.assertIn("- ios", block)
        self.assertIn("- mac", block)
        self.assertRegex(block, r"default:\s*ios")
        self.assertIn('scripts/asc_store_images.py "$AKTION" "$SPRACHE" "$PLATTFORM"', text)
        self.assertIn("PLATTFORM: ${{ inputs.plattform }}", text)
        self.assertLess(text.find("python3 -m unittest scripts/test_asc_store_images.py"),
                        text.find("python3 scripts/asc_store_images.py"))
        self.assertRegex(text, r"cancel-in-progress:\s*false")
        for line in text.splitlines():
            if "echo" in line or "cat " in line:
                self.assertNotIn("ASC_PRIVATE_KEY", line)


# --- #996: ersetzen, Prüfsumme, APPROVED, Wächter -------------------------------------------------------------------

LIVE_EN = "LV100-en-US"
OTHER_STATES = ("AWAITING_UPLOAD", "IN_REVIEW", "FAILED", "ARCHIVED")


def old_page(loc, names=EN_PLAIN, image_prefix="O", slot_prefix="OE"):
    """Die alten Bilder ohne Prüfsumme (von Apple als APPROVED übernommen) und ihre Platzierungen in `loc`."""
    group_of = {name: group for group, members in EN_GROUPS.items() for name in members}
    images = [{"id": f"{image_prefix}{i}", "referenceName": name, "state": "APPROVED"} for i, name in enumerate(names)]
    slots = [{"id": f"{slot_prefix}{i}", "image": f"{image_prefix}{i}", "loc": loc,
              "group": group_of[EN_NAMES[i]], "state": "ACTIVE"} for i in range(len(names))]
    return images, slots


def replace_client(**kwargs):
    """en-US der bearbeitbaren Version trägt die alten Bilder (OE…), die veröffentlichte 1.0 dieselben Bilder (LE…),
    de-DE seine Seite; die neuen Bilder mit Prüfsumme liegen bereit in der Bibliothek."""
    old_images, old_slots = old_page(LOC_EN)
    live_slots = [{**slot, "id": slot["id"].replace("OE", "LE"), "loc": LIVE_EN} for slot in old_slots]
    german_images, german_slots = german_page()
    return FakeClient(images=ready_library() + old_images + german_images,
                      slots=german_slots + old_slots + live_slots, **kwargs)


def ids(client, loc, groups=EN_GROUPS):
    return {group: [slot["id"] for slot in client.visible(loc, group)] for group in groups}


class ReadyStateTests(NeedsModule):
    def test_ready_states_are_prepare_and_approved(self):
        for state in ("PREPARE_FOR_SUBMISSION", "APPROVED"):
            with self.subTest(state=state):
                client = place_client(library=ready_library(state=state))
                self.run_place(client)
                self.assertEqual(len(client.placement_posts()), 12)
        for state in OTHER_STATES:
            with self.subTest(state=state):
                library = ready_library()
                library[4]["state"] = state
                client = place_client(library=library)
                with self.assertRaises(Fatal) as caught:
                    self.run_place(client, ersetzen=True)
                self.assertIn(state, str(caught.exception))
                self.assertIn(EN_NAMES[4], str(caught.exception))
                self.assertEqual(client.writes(), [])
        with self.subTest("frisch hochgeladen wartet nur auf PREPARE_FOR_SUBMISSION"):
            from asc_header_upload import wait_ready
            client = FakeClient(images=[{"id": "A1", "referenceName": EN_NAMES[0], "state": "APPROVED"}])
            with self.assertRaises(Fatal):
                wait_ready(client, "A1", lambda seconds: None)


class HashedNameTests(NeedsModule):
    def test_reference_name_carries_sha256_prefix(self):
        first = si.plan("en", self.root, hashed=True)
        path = Path(first[0]["path"])
        self.assertEqual(first[0]["reference"], f"{EN_PLAIN[0]}-{digest(path.read_bytes())}")
        self.assertRegex(first[0]["reference"], r"-[0-9a-f]{8}$")
        path.write_bytes(path.read_bytes() + b"andere Bytes")
        second = si.plan("en", self.root, hashed=True)
        self.assertNotEqual(first[0]["reference"], second[0]["reference"])
        self.assertEqual(second[0]["reference"], f"{EN_PLAIN[0]}-{digest(path.read_bytes())}")
        self.assertEqual([e["reference"] for e in first[1:]], [e["reference"] for e in second[1:]])
        old = [{"id": "Q1", "referenceName": EN_PLAIN[0], "state": "APPROVED"},
               {"id": "Q2", "referenceName": f"{EN_PLAIN[0]} (1)", "state": "PREPARE_FOR_SUBMISSION"},
               {"id": "Q3", "referenceName": EN_NAMES[0], "state": "PREPARE_FOR_SUBMISSION"}]
        client = FakeClient(images=old)
        self.run_upload(client)
        created = [call[2]["referenceName"] for call in client.posts()]
        self.assertIn(second[0]["reference"], created)
        self.assertEqual(len(created), len(EN_NAMES))
        for item in old:
            self.assertEqual(client.images[item["id"]], item)
        self.assertFalse([c for c in client.writes() if c[0] != "POST" and c[1].rsplit("/", 1)[-1] in ("Q1", "Q2", "Q3")])
        self.assertEqual(client.deletes(), [])


class MissingFileTests(NeedsModule):
    def test_lesen_tolerates_missing_files(self):
        self.write_tree(self.manifest, skip=("ipad/03-neu.png",))
        client = place_client()
        text = self.run_lesen(client)
        self.assertTrue(all(call[0] == "GET" for call in client.calls))
        self.assertRegex(text, r"(?m)^plan en-ipad-03-neu datei fehlt$")
        self.assertRegex(text, rf"(?m)^plan {EN_NAMES[0]} vorhanden$")
        for action in ("hochladen", "platzieren"):
            with self.subTest(action):
                client = place_client()
                with self.assertRaises(Fatal) as caught:
                    if action == "hochladen":
                        self.run_upload(client)
                    else:
                        self.run_place(client, ersetzen=True)
                self.assertIn("03-neu.png", str(caught.exception))
                self.assertEqual(client.writes(), [])


class ClientDeleteTests(unittest.TestCase):
    def test_client_delete_handles_404_and_errors(self):
        import asc_header_upload as hu
        config = {"base": "https://api.test", "key_id": "K", "issuer": "I", "key_file": "f"}
        path = "/v1/appAssetLibraryPlacements/P9"
        bearer = "TOK-" + "geheim"

        class Answer(io.BytesIO):
            def __enter__(self):
                return self

            def __exit__(self, *args):
                return False

        seen = []

        def ok(request, timeout):
            seen.append((request.get_method(), request.full_url, request.get_header("Authorization")))
            return Answer(b"")
        with mock.patch.object(hu, "make_token", return_value=bearer), \
                mock.patch.object(urllib.request, "urlopen", side_effect=ok):
            self.assertIs(hu.Client(config, APP).delete(path), True)
        self.assertEqual(seen, [("DELETE", "https://api.test" + path, f"Bearer {bearer}")])
        for code, expected in ((404, False), (500, Fatal)):
            body = json.dumps({"errors": [{"code": "X", "detail": "vertraulicher Antworttext"}]}).encode()
            error = urllib.error.HTTPError("https://api.test" + path + "?q=privat-abfrage", code, "x", {},
                                           io.BytesIO(body))
            with self.subTest(code=code), mock.patch.object(hu, "make_token", return_value=bearer), \
                    mock.patch.object(urllib.request, "urlopen", side_effect=error):
                if expected is Fatal:
                    with self.assertRaises(Fatal) as caught:
                        hu.Client(config, APP).delete(path + "?q=privat-abfrage")
                    text = str(caught.exception)
                    for needle in ("500", "DELETE", path):
                        self.assertIn(needle, text)
                    for hidden in (bearer, "vertraulicher Antworttext", "privat-abfrage"):
                        self.assertNotIn(hidden, text)
                else:
                    self.assertIs(hu.Client(config, APP).delete(path), False)

    def test_client_get_follows_next_links(self):
        """#996: Listen über mehr als eine Seite (Apple liefert ohne limit nur die erste Seite)."""
        import asc_header_upload as hu
        config = {"base": "https://api.test", "key_id": "K", "issuer": "I", "key_file": "f"}
        path = "/v1/appAssetLibraries/L1/images"
        pages = {
            "https://api.test" + path: {"data": [{"id": "A", "attributes": {"referenceName": "a"}}],
                                                       "links": {"next": "https://api.test" + path + "?cursor=2"}},
            "https://api.test" + path + "?cursor=2": {"data": [{"id": "B", "attributes": {"referenceName": "b"}}],
                                                      "links": {"next": "https://api.test" + path + "?cursor=3"}},
            "https://api.test" + path + "?cursor=3": {"data": [], "links": {"next": "https://api.test" + path + "?cursor=4"}},
        }
        seen = []

        class Answer(io.BytesIO):
            def __enter__(self):
                return self

            def __exit__(self, *args):
                return False

        def answer(request, timeout):
            seen.append((request.get_method(), request.full_url))
            return Answer(json.dumps(pages[request.full_url]).encode())
        with mock.patch.object(hu, "make_token", return_value="T"), \
                mock.patch.object(urllib.request, "urlopen", side_effect=answer):
            items = hu.Client(config, APP).get(path)["items"]
        self.assertEqual([i["id"] for i in items], ["A", "B"])
        self.assertEqual([m for m, _ in seen], ["GET"] * 3)
        pages["https://api.test/v1/apps/X"] = {"data": {"id": "X", "attributes": {}}}
        with mock.patch.object(hu, "make_token", return_value="T"), \
                mock.patch.object(urllib.request, "urlopen", side_effect=answer):
            single = hu.Client(config, APP).get("/v1/apps/X")
        self.assertEqual(single["id"], "X")
        self.assertEqual(seen[-1], ("GET", "https://api.test/v1/apps/X"))


class ErsetzenMainTests(MacMainTests):
    def test_ersetzen_argument_only_for_platzieren(self):
        for args, action in ((("lesen", "en", "ios", "ersetzen"), "lesen"),
                             (("hochladen", "de", "mac", "ersetzen"), "upload"),
                             (("platzieren", "en", "foo", "ersetzen"), "platzieren"),
                             (("platzieren", "en", "ersetzen", "extra"), "platzieren")):
            with self.subTest(args=args):
                code, called, _, err = self.run_main(*args, action=action)
                self.assertEqual(code, 2)
                called.assert_not_called()
                self.assertTrue(err.strip())
        for args, plattform, sprache, ersetzen in ((("platzieren", "en", "ersetzen"), "ios", "en", True),
                                                   (("platzieren", "de", "mac", "ersetzen"), "mac", "de", True),
                                                   (("platzieren", "de"), "ios", "de", False)):
            with self.subTest(args=args):
                code, called, _, _ = self.run_main(*args)
                self.assertEqual(code, 0)
                called.assert_called_once()
                self.assertEqual(self.platform_of(called), plattform)
                self.assertIn(sprache, called.call_args.args)
                self.assertEqual(called.call_args.kwargs.get("ersetzen", False), ersetzen)


class ReplaceGuardTests(NeedsModule):
    def test_without_switch_foreign_aborts_naming_all_and_never_deletes(self):
        client = replace_client()
        with self.assertRaises(Fatal) as caught:
            self.run_place(client)
        text = str(caught.exception)
        for slot in [slot for slot in client.slots if slot["loc"] == LOC_EN]:
            name = client.images[slot["image"]]["referenceName"]
            self.assertTrue(slot["id"] in text or name in text, slot["id"])
        self.assertIn("ersetzen", text)
        self.assertEqual(client.writes(), [])
        twice = en_slots([EN_NAMES[1]], prefix="A") + en_slots([EN_NAMES[1]], prefix="B")
        client = place_client(en=twice)
        with self.assertRaises(Fatal) as caught:
            self.run_place(client, ersetzen=True)
        self.assertIn(EN_NAMES[1], str(caught.exception))
        self.assertEqual(client.writes(), [])

    def test_capacity_aborts_before_any_write(self):
        client = replace_client(ref=refdata(limits={IPHONE: 7, IPAD: 10, WATCH: 10}))
        with self.assertRaises(Fatal) as caught:
            self.run_place(client, ersetzen=True)
        text = str(caught.exception)
        for needle in (IPHONE, "10", "7"):
            self.assertIn(needle, text)
        self.assertEqual(client.writes(), [])


class ReplaceTests(NeedsModule):
    def test_replace_order_and_scope_of_deletes(self):
        client = replace_client(reverse_new=True)
        live_before, german_before = ids(client, LIVE_EN), ids(client, LOC_DE, DE_COUNTS)
        old = {slot["id"] for slot in client.slots if slot["loc"] == LOC_EN}
        self.run_place(client, ersetzen=True)
        calls = client.calls
        first_write = next(i for i, c in enumerate(calls) if c[0] != "GET")
        kinds = [("place" if c[1] == PLACEMENTS else "order" if c[1] == ORDERING else "delete" if c[0] == "DELETE"
                  else "other") for c in calls if c[0] != "GET"]
        self.assertNotIn("other", kinds)
        self.assertEqual(kinds, sorted(kinds, key=["place", "delete", "order"].index))
        self.assertEqual(sorted(client.deletes()), sorted(f"{PLACEMENTS}/{i}" for i in old))
        last_poll = max(i for i, c in enumerate(calls) if c[0] == "GET" and re.fullmatch(rf"{PLACEMENTS}/P\d+", c[1]))
        first_delete = next(i for i, c in enumerate(calls) if c[0] == "DELETE")
        self.assertLess(last_poll, first_delete)
        self.assertTrue(any(LIVE_EN in str(c[1]) for c in calls[:first_write]))
        self.assertTrue(any(LIVE_EN in str(c[1]) for c in calls[first_delete:]))
        orders = [c[2]["placementGroup"] for c in client.ordering_posts()]
        self.assertEqual(len(orders), len(set(orders)))
        for group, names in EN_GROUPS.items():
            self.assertEqual(client.names(LOC_EN, group), names, group)
        self.assertEqual(ids(client, LIVE_EN), live_before)
        self.assertEqual(ids(client, LOC_DE, DE_COUNTS), german_before)
        self.assertFalse([p for p in client.deletes() if "appAssetLibraryImages" in p])
        for call in client.writes():
            if call[0] == "POST":
                self.assertEqual(call[3]["appStoreVersionLocalization"]["data"]["id"], LOC_EN, call[:2])

    def test_second_run_with_switch_changes_nothing(self):
        client = replace_client(reverse_new=True)
        self.run_place(client, ersetzen=True)
        before = len(client.writes())
        out, _ = self.run_place(client, ersetzen=True)
        self.assertEqual(len(client.writes()), before)
        self.assertRegex(out, r"(?m)^gegenprobe ")
        with self.subTest("Teilabbruch nach dem Anlegen"):
            client = replace_client()
            client.slots += en_slots(EN_NAMES, prefix="N")
            self.run_place(client, ersetzen=True)
            self.assertEqual(client.placement_posts(), [])
            self.assertEqual(sorted(client.deletes()), sorted(f"{PLACEMENTS}/OE{i}" for i in range(12)))
            for group, names in EN_GROUPS.items():
                self.assertEqual(client.names(LOC_EN, group), names, group)


class GermanReplaceTests(NeedsModule):
    def german_client(self, **kwargs):
        """de-DE trägt die alte deutsche Seite (fremd), en-US die fertigen englischen Platzierungen."""
        german_images, german_slots = german_page()
        library = ready_library() + ready_library(DE_NAMES, prefix="RD") + german_images
        return FakeClient(images=library, slots=german_slots + en_slots(EN_NAMES), **kwargs)

    def test_place_de_and_other_language_unchanged(self):
        client = self.german_client(reverse_new=True)
        english_before = ids(client, LOC_EN)
        old = {slot["id"] for slot in client.slots if slot["loc"] == LOC_DE}
        self.run_place(client, sprache="de", ersetzen=True)
        de_groups = {IPHONE: DE_NAMES[:5], IPAD: DE_NAMES[5:10], WATCH: DE_NAMES[10:]}
        for group, names in de_groups.items():
            self.assertEqual(client.names(LOC_DE, group), names, group)
        self.assertEqual(ids(client, LOC_EN), english_before)
        self.assertEqual(sorted(client.deletes()), sorted(f"{PLACEMENTS}/{i}" for i in old))
        for call in client.writes():
            if call[0] == "POST":
                self.assertEqual(call[3]["appStoreVersionLocalization"]["data"]["id"], LOC_DE, call[:2])
        with self.subTest("en ersetzen lässt de-DE gleich"):
            client = replace_client()
            german_before = ids(client, LOC_DE, DE_COUNTS)
            self.run_place(client, ersetzen=True)
            self.assertEqual(ids(client, LOC_DE, DE_COUNTS), german_before)
        for sprache, factory, loc in (("de", self.german_client, LOC_EN), ("en", replace_client, LOC_DE)):
            with self.subTest(f"andere Sprache ändert sich während {sprache}"):
                def tamper(fake, loc=loc):
                    victim = next(slot for slot in fake.slots if slot["loc"] == loc)
                    fake.slots.remove(victim)
                client = factory(tamper=tamper)
                with self.assertRaises(Fatal) as caught:
                    self.run_place(client, sprache=sprache, ersetzen=True)
                self.assertIn("en-US" if sprache == "de" else "de-DE", str(caught.exception))


class LiveGuardTests(NeedsModule):
    def test_live_guard_reads_before_and_after_and_aborts_on_difference(self):
        older = {"id": "V099", "attributes": {"platform": "IOS", "versionString": "0.9",
                                              "appStoreState": "READY_FOR_SALE"}}
        client = replace_client()
        self.run_place(client, ersetzen=True, versions=[IOS, older, IOS_OLD, MAC_OLD])
        live = [i for i, c in enumerate(client.calls) if c[0] == "GET" and LIVE_EN in c[1]]
        writes = [i for i, c in enumerate(client.calls) if c[0] != "GET"]
        self.assertTrue(live and writes)
        self.assertLess(live[0], writes[0])
        self.assertGreater(live[-1], writes[-1])
        self.assertFalse([c for c in client.calls if "LV099" in str(c)])
        self.assertNotIn("V099", self.asked)

        def tamper(fake):
            fake.slots = [slot for slot in fake.slots if slot["id"] != "LE3"]
        client = replace_client(tamper=tamper)
        with self.assertRaises(Fatal) as caught:
            self.run_place(client, ersetzen=True)
        self.assertIn("veröffentlichte Version verändert", str(caught.exception))
        self.assertIn(IPHONE, str(caught.exception))

        client = place_client()
        out, _ = self.run_place(client, versions=[IOS, MAC_OLD])
        self.assertIn("keine veröffentlichte Version", out)
        self.assertEqual(len(client.placement_posts()), 12)


class ReplaceWorkflowTests(unittest.TestCase):
    def test_workflow_offers_ersetzen(self):
        text = (ROOT / ".github/workflows/asc-store-images.yml").read_text()
        start = text.find("      ersetzen:")
        self.assertGreater(start, -1)
        block = text[start:text.find("pull_request:")]
        self.assertRegex(block, r"type:\s*boolean")
        self.assertRegex(block, r"default:\s*false")
        self.assertIn("ERSETZEN: ${{ inputs.ersetzen }}", text)
        self.assertRegex(text, r'"\$ERSETZEN" = "true"')
        self.assertIn('scripts/asc_store_images.py "$AKTION" "$SPRACHE" "$PLATTFORM"', text)
        options = text[text.find("sprache:"):text.find("plattform:")]
        self.assertIn("- de", options)
        self.assertNotIn("nur en", text)
        self.assertLess(text.find("python3 -m unittest scripts/test_asc_store_images.py"),
                        text.find("python3 scripts/asc_store_images.py"))
        self.assertRegex(text, r"cancel-in-progress:\s*false")
        head = text[:text.find("name:")]
        self.assertNotIn("nie löschen", head)
        self.assertIn("ersetzen", head)
        key = "ASC_PRIVATE" + "_KEY"
        for line in text.splitlines():
            if "echo" in line or "cat " in line:
                self.assertNotIn(key, line)


if __name__ == "__main__":
    unittest.main()
