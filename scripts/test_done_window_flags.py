"""Tests für #1057: Erledigt-Fenster in „Jetzt“ unter den UI-Test-Schaltern und Bildnamen in der CI.

Aufruf: python3 scripts/test_done_window_flags.py
Die CI fährt die Datei über `scripts/run_script_tests.py`.

Geprüft wird (Quelltextprüfung, die App läuft hier nicht):
- AC-1: `ContentView.doneWindow` ergibt 600 s unter `--ui-testing-held-done-window`, 20 s unter
  `--ui-testing-long-done-window`, sonst `PendingCompletions.defaultWindow` (3 s in Shared);
- AC-2: `testStruckThroughRowInNowOpensNoMenu` startet mit dem neuen Schalter, seine Prüfungen stehen noch;
- AC-3: `testSwipeStillCompletesInNow` wartet bis zu 30 s auf die Zahl 4;
- AC-4: die Bereinigung der Testbildnamen in `ci.yml` (der echte Ausdruck aus der Datei, ausgeführt) lässt bei
  zufälligen Namen (Startwert 1057) nur `[A-Za-z0-9._ -]` übrig.
"""
import re
import random
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CONTENT_VIEW = ROOT / "LooseEnds" / "App" / "ContentView.swift"
PENDING = ROOT / "Shared" / "Services" / "PendingCompletions.swift"
UI_TESTS = ROOT / "LooseEndsUITests" / "StartNumberTests.swift"
CI = ROOT / ".github" / "workflows" / "ci.yml"

HELD = "--ui-testing-held-done-window"
LONG = "--ui-testing-long-done-window"
ALLOWED = re.compile(r"^[A-Za-z0-9._ -]*$")


def _block(text, start_pattern):
    """Text vom Treffer von `start_pattern` bis zur passenden schließenden Klammer."""
    m = re.search(start_pattern, text)
    if not m:
        return None
    i = text.index("{", m.end() - 1 if text[m.end() - 1] == "{" else m.end())
    depth = 0
    for j in range(i, len(text)):
        if text[j] == "{":
            depth += 1
        elif text[j] == "}":
            depth -= 1
            if depth == 0:
                return text[i:j + 1]
    return None


def _default_window():
    m = re.search(r"static let defaultWindow: TimeInterval = (\d+(?:\.\d+)?)", PENDING.read_text())
    return float(m.group(1)) if m else None


def _done_window(arguments):
    """Wertet die Ternär-Kette in `doneWindow` für die gegebenen Startargumente aus."""
    body = _block(CONTENT_VIEW.read_text(), r"static var doneWindow: TimeInterval\s*\{")
    if body is None:
        raise AssertionError("ContentView.swift has no `doneWindow` getter")
    pairs = re.findall(r'contains\("([^"]+)"\)\s*\?\s*(\d+(?:\.\d+)?)', body)
    tail = re.search(r":\s*PendingCompletions\.defaultWindow\s*\}\s*$", body)
    if tail is None:
        raise AssertionError("`doneWindow` does not fall back to PendingCompletions.defaultWindow")
    for flag, value in pairs:
        if flag in arguments:
            return float(value)
    return _default_window()


class DoneWindowFlagsTests(unittest.TestCase):
    """AC-1: die drei Fensterdauern."""

    def test_default_window_is_three_seconds(self):
        self.assertEqual(_default_window(), 3.0)

    def test_held_flag_gives_600_seconds(self):
        self.assertEqual(_done_window({"--ui-testing", HELD}), 600.0)

    def test_long_flag_still_gives_20_seconds(self):
        self.assertEqual(_done_window({"--ui-testing", LONG}), 20.0)

    def test_without_flag_the_real_window(self):
        self.assertEqual(_done_window({"--ui-testing", "--ui-testing-now-order"}), 3.0)


class StruckThroughTestTests(unittest.TestCase):
    """AC-2 und AC-3: die beiden UI-Tests."""

    def setUp(self):
        self.text = UI_TESTS.read_text()

    def _body(self, name):
        body = _block(self.text, r"func " + name + r"\(\) throws\s*\{")
        self.assertIsNotNone(body, f"{name} not found")
        return body

    def test_struck_through_test_uses_held_flag(self):
        body = self._body("testStruckThroughRowInNowOpensNoMenu")
        launch = re.search(r"app\.launchArguments = \[([^\]]*)\]", body)
        self.assertIsNotNone(launch, "no launchArguments in testStruckThroughRowInNowOpensNoMenu")
        self.assertIn(f'"{HELD}"', launch.group(1))
        self.assertNotIn(f'"{LONG}"', launch.group(1))

    def test_struck_through_test_keeps_its_checks(self):
        body = self._body("testStruckThroughRowInNowOpensNoMenu")
        for needle in (
            "for hold in [1.0, 1.5, 3.0]",
            "assertNoMenuAppears(in: app",
            '"No struck-through row with Undo in Now"',
            "XCTAssertTrue(undo.exists",
            "the struck-through row is gone",
            "undo.tap()",
            '"Undo did not take the completion back"',
            'XCTAssertEqual(number.label, "5", "After Undo the number over Now is not 5")',
            'assertOrder(["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"], in: app, "After Undo")',
        ):
            self.assertIn(needle, body)

    def test_swipe_test_waits_30_seconds_for_four(self):
        body = self._body("testSwipeStillCompletesInNow")
        wait = re.search(r"wait\(for: \[XCTNSPredicateExpectation\(predicate: four, object: number\)\], timeout: (\d+)\)", body)
        self.assertIsNotNone(wait, "testSwipeStillCompletesInNow no longer waits for the number 4")
        self.assertEqual(int(wait.group(1)), 30)
        self.assertIn('assertOrder(["Zahnarzt", "Anna anrufen", "Telefonat", "Wäsche"], in: app, "After the swipe")', body)


class ShotNameSanitizingTests(unittest.TestCase):
    """AC-4: der echte Ausdruck aus ci.yml, mit zufälligen Namen ausgeführt."""

    ALPHABET = (
        "abcXYZ019._ -" '"' "'" "/\\:*?<>|" "äöüÄÖÜß“”„«»éñ" "\t\n" "()[]{}#%&$@!+=,;~`^"
    )

    def setUp(self):
        lines = [line.strip() for line in CI.read_text().splitlines() if line.strip().startswith("stem = re.sub(")]
        self.assertEqual(len(lines), 2, "expected the name cleanup in ui-smoke-lang and in the iPad job")
        self.lines = lines

    def _stem(self, line, name):
        scope = {"re": re}
        scope["a"] = {"suggestedHumanReadableName": name}
        exec(line, scope)
        return scope["stem"]

    def test_quoted_debug_description(self):
        for line in self.lines:
            stem = self._stem(line, 'Debug description for "nowCount"_0_ABC')
            self.assertEqual(stem, "Debug description for -nowCount-")

    def test_random_names_only_keep_allowed_characters(self):
        rng = random.Random(1057)
        for line in self.lines:
            for _ in range(2000):
                name = "".join(rng.choice(self.ALPHABET) for _ in range(rng.randint(0, 40)))
                stem = self._stem(line, name)
                self.assertRegex(stem, ALLOWED, f"name {name!r} gave {stem!r}")
                self.assertEqual(len(stem), len(name.split("_")[0]))

    def test_missing_name_falls_back(self):
        for line in self.lines:
            scope = {"re": re, "a": {}}
            exec(line, scope)
            self.assertEqual(scope["stem"], "shot")


if __name__ == "__main__":
    unittest.main(verbosity=2)
