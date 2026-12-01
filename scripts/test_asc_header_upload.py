"""Tests für asc_header_upload.py: Kopfbilder in Apples Asset-Bibliothek legen, nie platzieren (#772, Teil B).

Die Attrappe liefert Apples dokumentierte Antwortform (App Store Connect API 4.5.0): Referenzdaten als Einzeldatensatz
`appAssetLibraryRefData/1`, Spec-Maße als Spannen, eigene Bibliothek-id, Bilder und Platzierungen als Unterpfade, Zustand
`FAILED` mit `stateDetails`. Geprüft wird die Form der Aufrufe, nicht Apples Annahme: ob Apple die Bilder nimmt, zeigt nur der
echte Lauf.

Aufruf: python3 -m unittest scripts/test_asc_header_upload.py
"""
import contextlib
import copy
import io
import json
import shutil
import sys
import tempfile
import unittest
import urllib.error
import urllib.request
from pathlib import Path
from unittest import mock

SCRIPTS = Path(__file__).resolve().parent
sys.path.insert(0, str(SCRIPTS))

from asc_wait_build import Fatal  # noqa: E402

try:
    import asc_header_upload as hu
except ModuleNotFoundError:
    hu = None

APP, LIBRARY = "APP1", "LIB1"
HEADER_TYPE, CATEGORY = "PRODUCT_PAGE_HEADER_ASSET", "CREATIVE_ASSETS"
WIDE = {"specId": "S169", "alphaAllowed": False, "fileExtensions": ["png"], "compatiblePlacementTypes": [HEADER_TYPE],
        "dimensions": {"minWidth": 5000, "maxWidth": 5300, "minHeight": 2900, "maxHeight": 3000}}
ULTRA = {"specId": "S219", "alphaAllowed": False, "fileExtensions": ["png"], "compatiblePlacementTypes": [HEADER_TYPE],
         "dimensions": {"minWidth": 3840, "maxWidth": 3840, "minHeight": 1600, "maxHeight": 1700}}
OTHER = {"specId": "SX", "compatiblePlacementTypes": ["SEARCH_RESULT_ASSET"],
         "dimensions": {"minWidth": 5000, "maxWidth": 5300, "minHeight": 2900, "maxHeight": 3000}}
PLACEMENT_TYPES = [{"placementTypeId": HEADER_TYPE, "acceptsAssetCategories": [CATEGORY]},
                   {"placementTypeId": "SEARCH_RESULT_ASSET", "acceptsAssetCategories": ["OTHER_ASSETS"]}]
NAMES = [("hell-16x9", 5244, 2950), ("dunkel-16x9", 5244, 2950), ("hell-21x9", 3840, 1646), ("dunkel-21x9", 3840, 1646)]


class FakeClient:
    """Nachbau in Apples Form, mit Zustand: Anlegen vergibt eine Kennung, `uploaded: true` führt über UPLOAD_COMPLETE zu
    PREPARE_FOR_SUBMISSION (oder, für `fail`, zu FAILED). Jeder Pfad außerhalb der dokumentierten bricht den Test."""

    def __init__(self, specs=(WIDE, ULTRA, OTHER), images=(), placements=None, fail=(), delete_answers=None,
                 placement_types=None):
        self.refdata = {"id": "1", "imageSpecs": copy.deepcopy(list(specs)),
                        "placementTypes": copy.deepcopy(PLACEMENT_TYPES if placement_types is None else placement_types)}
        # Gleiche Bildnamen sind möglich (#810, AC-6): die Bibliothek ist eine Liste, keine Abbildung nach Namen.
        self.images = {item["id"]: copy.deepcopy(item) for item in images}
        self.placements = placements or {}
        self.fail = set(fail)
        # #810: Antwort je Bild-id auf DELETE: 404 = schon weg, 409 = Platzierung (Apple: STATE_ERROR.ASSET_HAS_PLACEMENTS).
        self.delete_answers = delete_answers or {}
        self.calls = []
        self.polls = {}
        self.image_seq = len(self.images)

    def get(self, path):
        self.calls.append(("GET", path))
        if path == "/v1/appAssetLibraryRefData/1":
            return copy.deepcopy(self.refdata)
        if path == f"/v1/apps/{APP}/assetLibrary":
            return {"id": LIBRARY}
        if path == f"/v1/appAssetLibraries/{LIBRARY}/images":
            return {"items": copy.deepcopy(list(self.images.values()))}
        parts = path.split("/")
        if len(parts) == 5 and parts[:3] == ["", "v1", "appAssetLibraryImages"] and parts[4] == "placements":
            return {"items": list(self.placements.get(parts[3], []))}
        if len(parts) == 4 and parts[:3] == ["", "v1", "appAssetLibraryImages"]:
            return self.advance(parts[3])
        raise AssertionError(f"unbekannter Pfad {path}")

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
        """#810: nur Bibliotheksbilder in AWAITING_UPLOAD; jeder andere Zustand oder Pfad bricht den Test (AC-11).
        True = gelöscht, False = schon weg (404), 409 wie Client.delete als Fatal."""
        self.calls.append(("DELETE", path))
        parts = path.split("/")
        assert len(parts) == 4 and parts[:3] == ["", "v1", "appAssetLibraryImages"], path
        image_id = parts[3]
        answer = self.delete_answers.get(image_id)
        if answer == 404:
            self.images.pop(image_id, None)
            return False
        assert self.images[image_id]["state"] == "AWAITING_UPLOAD", (path, self.images[image_id]["state"])
        if answer == 409:
            raise Fatal(f"ASC answered HTTP 409 for DELETE {path} (STATE_ERROR.ASSET_HAS_PLACEMENTS)")
        del self.images[image_id]
        return True

    def deletes(self):
        return [call[1] for call in self.calls if call[0] == "DELETE"]

    def writes(self):
        return [call for call in self.calls if call[0] != "GET"]

    def posts(self):
        return [call for call in self.calls if call[0] == "POST"]


class NeedsModule(unittest.TestCase):
    def setUp(self):
        if hu is None:
            self.fail("scripts/asc_header_upload.py fehlt")
        self.root = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.root)
        self.files = []
        for reference, width, height in NAMES:
            path = self.root / f"{reference}.png"
            path.write_bytes(b"png-" + reference.encode())
            self.files.append({"path": path, "reference": reference, "width": width, "height": height})

    def run_upload(self, client, files=None):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            state = hu.upload(client, APP, files or self.files, sleep=lambda seconds: None)
        return state, out.getvalue()


class MatchTests(NeedsModule):
    def test_refdata_read_as_single_record(self):
        client = FakeClient()
        self.run_upload(client)
        gets = [call[1] for call in client.calls if call[0] == "GET"]
        self.assertIn("/v1/appAssetLibraryRefData/1", gets)
        self.assertNotIn("/v1/appAssetLibraryRefData", gets)

    def test_match_by_dimension_range_and_placement(self):
        found, unmatched = hu.match_specs(FakeClient().refdata, self.files)
        self.assertEqual(unmatched, [])
        self.assertEqual(found, {name: CATEGORY for name, _, _ in NAMES})
        edge = [{"reference": "knapp", "width": 5301, "height": 2950}]  # eine Spanne zu breit
        found, unmatched = hu.match_specs(FakeClient().refdata, edge)
        self.assertEqual(found, {})
        self.assertEqual([item["reference"] for item in unmatched], ["knapp"])
        other = [{"reference": "nur-suche", "width": 5244, "height": 2950}]  # passt nur zu einer Spec ohne Kopf-Platzierung
        refdata = FakeClient(specs=[OTHER]).refdata
        self.assertEqual(hu.match_specs(refdata, other), ({}, other))

    def test_stops_without_matching_spec(self):
        client = FakeClient(specs=[{"specId": "SZ", "compatiblePlacementTypes": [HEADER_TYPE],
                                    "dimensions": {"minWidth": 1000, "maxWidth": 1000, "minHeight": 500, "maxHeight": 500}}])
        with self.assertRaises(Fatal) as caught:
            self.run_upload(client)
        self.assertEqual(client.writes(), [])
        self.assertIn("SZ", str(caught.exception))
        self.assertIn("1000", str(caught.exception))

    def test_partial_match_uploads_fitting_and_reports_rest(self):
        client = FakeClient(specs=[ULTRA])
        state, out = self.run_upload(client)
        created = sorted(call[2]["referenceName"] for call in client.posts())
        self.assertEqual(created, ["dunkel-21x9", "hell-21x9"])
        self.assertEqual(state, "bereit")
        for name in ("hell-16x9", "dunkel-16x9"):
            warning = [line for line in out.splitlines() if line.startswith("::warning::") and name in line]
            self.assertEqual(len(warning), 1, name)
            self.assertIn("5244x2950", warning[0])


class UploadTests(NeedsModule):
    def test_uses_library_id_and_relationship(self):
        client = FakeClient()
        self.run_upload(client)
        gets = [call[1] for call in client.calls if call[0] == "GET"]
        self.assertIn(f"/v1/appAssetLibraries/{LIBRARY}/images", gets)
        self.assertEqual(len(client.posts()), 4)
        for call in client.posts():
            self.assertEqual(call[3], {"assetLibrary": {"data": {"type": "appAssetLibraries", "id": LIBRARY}}})
            self.assertEqual(call[2]["category"], CATEGORY)
            self.assertIn("fileName", call[2])
            self.assertIn("fileSize", call[2])

    def test_skips_existing_reference_name(self):
        existing = [{"id": "X1", "referenceName": "hell-16x9", "state": "PREPARE_FOR_SUBMISSION"}]
        client = FakeClient(images=existing)
        self.run_upload(client)
        created = [call[2]["referenceName"] for call in client.posts()]
        self.assertNotIn("hell-16x9", created)
        self.assertEqual(len(created), 3)

    def test_never_places_or_submits(self):
        client = FakeClient()
        self.run_upload(client)
        for reference, _, _ in NAMES:
            posts = [c for c in client.posts() if c[2]["referenceName"] == reference]
            self.assertEqual(len(posts), 1, reference)
        self.assertEqual(len([c for c in client.calls if c[0] == "PUT"]), 4)
        patches = [c for c in client.calls if c[0] == "PATCH"]
        self.assertEqual(len(patches), 4)
        self.assertTrue(all(c[2].get("uploaded") is True for c in patches))
        self.assertEqual({c[0] for c in client.writes()}, {"POST", "PUT", "PATCH"})
        paths = " ".join(str(c[1]) for c in client.calls)
        self.assertNotIn("appAssetLibraryPlacements", paths)
        self.assertNotIn("Submission", paths)
        self.assertNotIn("appAssetLibraryPlacements", Path(hu.__file__).read_text())


class StateTests(NeedsModule):
    def test_wait_reaches_ready_and_stops_on_failed(self):
        client = FakeClient(fail=["kaputt"], images=[
            {"id": "A", "referenceName": "gut", "state": "AWAITING_UPLOAD"},
            {"id": "B", "referenceName": "kaputt", "state": "AWAITING_UPLOAD"}])
        client.patch("/v1/appAssetLibraryImages/A", {"uploaded": True})
        hu.wait_ready(client, "A", lambda seconds: None)
        self.assertEqual(client.images["A"]["state"], "PREPARE_FOR_SUBMISSION")
        client.patch("/v1/appAssetLibraryImages/B", {"uploaded": True})
        before = len(client.calls)
        with self.assertRaises(Fatal) as caught:
            hu.wait_ready(client, "B", lambda seconds: None)
        self.assertIn("Bild entspricht keiner Spec", str(caught.exception))
        self.assertLess(len(client.calls) - before, 5)  # bricht beim ersten FAILED ab, pollt nicht weiter

    def test_state_check_reads_ready_state(self):
        names = [reference for reference, _, _ in NAMES]
        images = [{"id": f"I{i}", "referenceName": n, "state": "PREPARE_FOR_SUBMISSION"} for i, n in enumerate(names)]
        self.assertEqual(hu.check_state(FakeClient(images=images), LIBRARY, names), "bereit")
        waiting = copy.deepcopy(images)
        waiting[2]["state"] = "AWAITING_UPLOAD"
        with self.assertRaises(Fatal):
            hu.check_state(FakeClient(images=waiting), LIBRARY, names)
        with self.assertRaises(Fatal):
            hu.check_state(FakeClient(images=images, placements={"I1": [{"id": "P1"}]}), LIBRARY, names)
        with self.assertRaises(Fatal):
            hu.check_state(FakeClient(images=images[:-1]), LIBRARY, names)


class ExistingImageTests(NeedsModule):
    """#810: ein vorhandenes Bild gleichen Namens wird nach Zustand behandelt (Apple: AWAITING_UPLOAD → UPLOAD_COMPLETE →
    PREPARE_FOR_SUBMISSION, sonst FAILED; APPROVED, ARCHIVED). Halbfertige Reservierungen heilen beim nächsten Lauf."""

    def touching(self, client, image_id):
        return [call for call in client.writes() if image_id in str(call[1])]

    def test_ready_and_approved_images_are_skipped(self):
        existing = [{"id": "X1", "referenceName": "hell-16x9", "state": "PREPARE_FOR_SUBMISSION"},
                    {"id": "X2", "referenceName": "dunkel-16x9", "state": "APPROVED"}]
        client = FakeClient(images=existing)
        state, out = self.run_upload(client)
        self.assertEqual(state, "bereit")
        self.assertEqual(client.deletes(), [])
        self.assertEqual(self.touching(client, "X1"), [])
        self.assertEqual(self.touching(client, "X2"), [])
        created = sorted(call[2]["referenceName"] for call in client.posts())
        self.assertEqual(created, ["dunkel-21x9", "hell-21x9"])
        for name in ("hell-16x9", "dunkel-16x9"):
            self.assertIn(f"bild {name} schon vorhanden, übersprungen", out)

    def test_upload_complete_image_is_waited_for(self):
        existing = [{"id": "X1", "referenceName": "hell-16x9", "state": "UPLOAD_COMPLETE"}]
        client = FakeClient(images=existing)
        state, _ = self.run_upload(client)
        self.assertEqual(state, "bereit")
        self.assertEqual(client.deletes(), [])
        self.assertNotIn("hell-16x9", [call[2]["referenceName"] for call in client.posts()])
        self.assertIn(("GET", "/v1/appAssetLibraryImages/X1"), client.calls)
        self.assertEqual(client.images["X1"]["state"], "PREPARE_FOR_SUBMISSION")

    def test_awaiting_upload_image_is_deleted_and_recreated(self):
        existing = [{"id": "X1", "referenceName": "hell-16x9", "state": "AWAITING_UPLOAD"}]
        client = FakeClient(images=existing)
        state, out = self.run_upload(client)
        self.assertEqual(state, "bereit")
        self.assertNotIn("X1", client.images)
        self.assertEqual(client.deletes(), ["/v1/appAssetLibraryImages/X1"])
        post = next(i for i, c in enumerate(client.calls) if c[0] == "POST" and c[2]["referenceName"] == "hell-16x9")
        new_id = next(item["id"] for item in client.images.values() if item["referenceName"] == "hell-16x9")
        order = [client.calls.index(("GET", "/v1/appAssetLibraryImages/X1/placements")),
                 client.calls.index(("DELETE", "/v1/appAssetLibraryImages/X1")),
                 post,
                 post + 1,  # Bytes direkt nach dem Anlegen
                 next(i for i, c in enumerate(client.calls) if c[0] == "PATCH" and c[1].endswith(f"/{new_id}")),
                 max(i for i, c in enumerate(client.calls) if c == ("GET", f"/v1/appAssetLibraryImages/{new_id}"))]
        self.assertEqual(order, sorted(order), client.calls)
        self.assertEqual(client.calls[post + 1][0], "PUT")
        self.assertEqual(client.calls[order[4]][2], {"uploaded": True})
        self.assertEqual(len([c for c in client.posts() if c[2]["referenceName"] == "hell-16x9"]), 1)
        self.assertIn("bild hell-16x9 war AWAITING_UPLOAD, Reservierung gelöscht, neu angelegt", out)
        self.assertTrue(all(item["state"] == "PREPARE_FOR_SUBMISSION" for item in client.images.values()))
        before = len(client.writes())
        state, out = self.run_upload(client)
        self.assertEqual(state, "bereit")
        self.assertEqual(len(client.writes()), before)
        for name, _, _ in NAMES:
            self.assertIn(f"bild {name} schon vorhanden, übersprungen", out)

    def assert_fatal_before_any_write(self, client, *needles):
        with self.assertRaises(Fatal) as caught:
            self.run_upload(client)
        self.assertEqual(client.writes(), [])
        for needle in needles:
            self.assertIn(needle, str(caught.exception))
        return str(caught.exception)

    def test_awaiting_upload_with_placements_is_fatal_before_any_write(self):
        # dunkel-16x9 steht im Manifest an zweiter Stelle: hell-16x9 darf trotzdem nicht vorher angelegt werden.
        existing = [{"id": "X2", "referenceName": "dunkel-16x9", "state": "AWAITING_UPLOAD"}]
        client = FakeClient(images=existing, placements={"X2": [{"id": "P1"}]})
        self.assert_fatal_before_any_write(client, "dunkel-16x9")
        self.assertIn(("GET", "/v1/appAssetLibraryImages/X2/placements"), client.calls)

    def test_failed_archived_unknown_state_is_fatal_before_any_write(self):
        for state in ("FAILED", "ARCHIVED", "IRGENDWAS_NEUES"):
            with self.subTest(state):
                existing = [{"id": "X3", "referenceName": "hell-21x9", "state": state}]
                self.assert_fatal_before_any_write(FakeClient(images=existing), "hell-21x9", state)

    def test_duplicate_reference_name_is_fatal_before_any_write(self):
        existing = [{"id": "X4", "referenceName": "dunkel-21x9", "state": "PREPARE_FOR_SUBMISSION"},
                    {"id": "X5", "referenceName": "dunkel-21x9", "state": "AWAITING_UPLOAD"}]
        self.assert_fatal_before_any_write(FakeClient(images=existing), "dunkel-21x9", "PREPARE_FOR_SUBMISSION",
                                           "AWAITING_UPLOAD")

    def test_delete_404_means_already_gone(self):
        existing = [{"id": "X1", "referenceName": "hell-16x9", "state": "AWAITING_UPLOAD"}]
        client = FakeClient(images=existing, delete_answers={"X1": 404})
        state, _ = self.run_upload(client)
        self.assertEqual(state, "bereit")
        self.assertEqual(client.deletes(), ["/v1/appAssetLibraryImages/X1"])
        self.assertEqual(len([c for c in client.posts() if c[2]["referenceName"] == "hell-16x9"]), 1)
        self.assertEqual(len(client.posts()), 4)

    def test_delete_409_is_fatal_with_image_name_and_no_retry(self):
        existing = [{"id": "X1", "referenceName": "hell-16x9", "state": "AWAITING_UPLOAD"}]
        client = FakeClient(images=existing, delete_answers={"X1": 409})
        with self.assertRaises(Fatal) as caught:
            self.run_upload(client)
        self.assertTrue(str(caught.exception).startswith("hell-16x9"), str(caught.exception))
        self.assertIn("409", str(caught.exception))
        self.assertEqual(client.deletes(), ["/v1/appAssetLibraryImages/X1"])
        self.assertNotIn("hell-16x9", [call[2]["referenceName"] for call in client.posts()])

    def test_fake_client_rejects_delete_outside_awaiting_upload(self):
        for state in ("PREPARE_FOR_SUBMISSION", "APPROVED", "UPLOAD_COMPLETE", "FAILED", "ARCHIVED"):
            with self.subTest(state):
                client = FakeClient(images=[{"id": "X1", "referenceName": "hell-16x9", "state": state}])
                with self.assertRaises(AssertionError):
                    client.delete("/v1/appAssetLibraryImages/X1")
                self.assertIn("X1", client.images)
        with self.assertRaises(AssertionError):
            FakeClient().delete("/v1/appAssetLibraryPlacements/P1")


class CategoryTests(NeedsModule):
    def test_missing_category_gets_its_own_message(self):
        variants = {"leer": [{"placementTypeId": HEADER_TYPE, "acceptsAssetCategories": []}],
                    "fehlt": [{"placementTypeId": HEADER_TYPE}]}
        for label, types in variants.items():
            with self.subTest(label):
                client = FakeClient(placement_types=types)
                with self.assertRaises(Fatal) as caught:
                    self.run_upload(client)
                text = str(caught.exception)
                self.assertIn("Platzierungstyp PRODUCT_PAGE_HEADER_ASSET nennt keine akzeptierte Kategorie", text)
                self.assertNotIn("Keine Spec", text)
                self.assertEqual(client.writes(), [])


class DocsTests(unittest.TestCase):
    def test_docs_name_the_delete_exception(self):
        """#810 AC-12: die eine Ausnahme vom Nie-Löschen steht in beiden Doku-Köpfen und in CLAUDE.md."""
        if hu is None:
            self.fail("scripts/asc_header_upload.py fehlt")
        import asc_store_images as si
        claude = [line for line in (SCRIPTS.parent / "CLAUDE.md").read_text().splitlines()
                  if "AWAITING_UPLOAD" in line and "ohne Platzierung" in line]
        texts = {"asc_header_upload.py": hu.__doc__ or "", "asc_store_images.py": si.__doc__ or "",
                 "CLAUDE.md": "\n".join(claude)}
        for label, text in texts.items():
            with self.subTest(label):
                flat = " ".join(text.split())
                self.assertIn("AWAITING_UPLOAD", flat)
                self.assertIn("ohne Platzierung", flat)


class LesenTests(NeedsModule):
    def test_lesen_prints_raw_specs_and_never_writes(self):
        images = [{"id": "I1", "referenceName": "hell-21x9", "state": "FAILED", "stateDetails": "x"}]
        client = FakeClient(images=images, placements={"I1": [{"id": "P1"}, {"id": "P2"}]})
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            hu.lesen(client, APP)
        text = out.getvalue()
        self.assertEqual(client.writes(), [])
        for needle in ("S169", "S219", "5000", "5300", "2900", "3000", "3840", "1600", "1700", HEADER_TYPE,
                       "SEARCH_RESULT_ASSET", CATEGORY, "OTHER_ASSETS", "hell-21x9", "FAILED", "imageSpecs"):
            self.assertIn(needle, text, needle)
        self.assertRegex(text, r"platzierungen=2")


class ClientErrorTests(unittest.TestCase):
    def test_client_error_reports_api_code(self):
        if hu is None:
            self.fail("scripts/asc_header_upload.py fehlt")
        body = json.dumps({"errors": [{"status": "409", "code": "STATE_ERROR.INVALID_STATE", "title": "x"}]}).encode()
        url = "https://api.test/v1/appAssetLibraryPlacements?filter[x]=geheim-abfrage"
        error = urllib.error.HTTPError(url, 409, "Conflict", {}, io.BytesIO(body))
        with mock.patch.object(urllib.request, "urlopen", side_effect=error):
            with self.assertRaises(Fatal) as caught:
                hu.Client({}, APP).send("POST", url, b"{}", {"Authorization": "Bearer TOKEN-SECRET"})
        text = str(caught.exception)
        self.assertIn("409", text)
        self.assertIn("STATE_ERROR.INVALID_STATE", text)
        self.assertNotIn("TOKEN-SECRET", text)
        self.assertNotIn("geheim-abfrage", text)


if __name__ == "__main__":
    unittest.main()
