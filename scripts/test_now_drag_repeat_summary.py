"""Tests für #1050: Auswertung des Wiederholungslaufs der drei Ziehtests in „Jetzt“.

Aufruf: python3 scripts/test_now_drag_repeat_summary.py
Die CI fährt die Datei über `scripts/run_script_tests.py`.

Geprüft wird `scripts/now_drag_repeat_summary.py`:
- generisch (AC-7): über zufällig erzeugte Protokolle mit festem Startwert 1050 gilt je Arm und Test
  Nenner = Zahl der Fälle, Zähler = Zahl der `failed`-Zeilen, Rate = Zähler / Nenner;
- an benannten Randfällen (Test 2 bis 5 der Spec): kein Ausfall, nur Ausfälle, fehlender Test,
  Nenner ungleich `--expected`, fremde Tests im Protokoll, leere Datei.
"""
import importlib.util
import io
import random
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "scripts" / "now_drag_repeat_summary.py"

DRAG_TESTS = (
    "testDraggedRowStaysWhereItWasDropped",
    "testMiddleRowDraggedToTheEnd",
    "testMiddleRowDraggedToTheMiddle",
)
OTHER_TESTS = ("testPressAndDragOpensNoMenu", "testStruckThroughRowInNowOpensNoMenu")


def load_summary():
    """Lädt das Auswerteskript als Modul; fehlt es, schlägt der Test mit klarer Meldung fehl."""
    if not SCRIPT.is_file():
        raise AssertionError(f"{SCRIPT.relative_to(ROOT)} fehlt")
    spec = importlib.util.spec_from_file_location("now_drag_repeat_summary", SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def line(test: str, passed: bool, seconds: float = 12.3) -> str:
    """So schreibt xcodebuild das Ende eines Testfalls ins Protokoll."""
    verdict = "passed" if passed else "failed"
    return f"Test Case '-[LooseEndsUITests.StartNumberTests {test}]' {verdict} ({seconds:.3f} seconds).\n"


def noise(rng: random.Random) -> str:
    """Zeilen, die nie zählen dürfen: Start eines Falls, Fehlermeldung, Zusammenfassung."""
    test = rng.choice(DRAG_TESTS)
    return rng.choice([
        f"Test Case '-[LooseEndsUITests.StartNumberTests {test}]' started.\n",
        f"StartNumberTests.swift:42: error: -[LooseEndsUITests.StartNumberTests {test}] : "
        "XCTAssertEqual failed: After the drag: expected Wäsche here, found Anna anrufen\n",
        "Test Suite 'StartNumberTests' failed at 2026-12-06 14:00:00.000.\n",
        "\t Executed 3 tests, with 1 failure (0 unexpected) in 40.1 (40.2) seconds\n",
    ])


def run(module, arms: dict[str, str], expected: int) -> tuple[int, str]:
    """Schreibt je Arm eine Protokolldatei und ruft `main` wie die CI; liefert Ausgang und Ausgabe."""
    with tempfile.TemporaryDirectory() as folder:
        argv = ["--expected", str(expected)]
        for index, (arm, text) in enumerate(arms.items()):
            path = Path(folder) / f"drag-{index}.log"
            path.write_text(text, encoding="utf-8")
            argv += ["--arm", f"{arm}={path}"]
        out = io.StringIO()
        with redirect_stdout(out):
            code = module.main(argv)
        return code, out.getvalue()


class CountTests(unittest.TestCase):
    """`count(text)` liefert je Ziehtest Nenner, Zähler und Rate."""

    def test_random_logs_counted_exactly(self):
        """AC-7: 200 zufällige Durchgänge, je 1–4 Arme, je Test 1–60 Wiederholungen, gemischt mit Fremdzeilen."""
        module = load_summary()
        rng = random.Random(1050)
        for case in range(200):
            arm_count = rng.randint(1, 4)
            total_cases = total_failed = seen_cases = seen_failed = 0
            for _ in range(arm_count):
                truth = {}
                lines = []
                for test in DRAG_TESTS:
                    runs = rng.randint(1, 60)
                    outcomes = [rng.random() < rng.random() for _ in range(runs)]
                    truth[test] = (runs, outcomes.count(False))
                    lines += [line(test, ok, rng.uniform(5, 40)) for ok in outcomes]
                lines += [noise(rng) for _ in range(rng.randint(0, 20))]
                lines += [line(rng.choice(OTHER_TESTS), rng.random() < 0.5) for _ in range(rng.randint(0, 5))]
                rng.shuffle(lines)
                counts = module.count("".join(lines))
                for test, (runs, failed) in truth.items():
                    got = counts[test]
                    with self.subTest(case=case, test=test):
                        self.assertEqual(got.total, runs)
                        self.assertEqual(got.failed, failed)
                        self.assertAlmostEqual(got.rate, failed / runs)
                    seen_cases += got.total
                    seen_failed += got.failed
                    total_cases += runs
                    total_failed += failed
            self.assertEqual((seen_cases, seen_failed), (total_cases, total_failed), f"Durchgang {case}")

    def test_foreign_tests_never_count(self):
        """Test 5: Zeilen anderer Tests derselben Klasse zählen nicht mit."""
        module = load_summary()
        text = line(DRAG_TESTS[0], True) + "".join(line(t, False) for t in OTHER_TESTS)
        counts = module.count(text)
        self.assertEqual((counts[DRAG_TESTS[0]].total, counts[DRAG_TESTS[0]].failed), (1, 0))
        for test in DRAG_TESTS[1:]:
            self.assertEqual(counts[test].total, 0)
        for test in OTHER_TESTS:
            self.assertNotIn(test, counts)


class MainTests(unittest.TestCase):
    """`main(argv)`: Bericht und Ausgang wie in der Spec."""

    def all_tests(self, passed: int, failed: int) -> str:
        return "".join(line(t, True) * passed + line(t, False) * failed for t in DRAG_TESTS)

    def test_arm_without_failure(self):
        """Test 2: kein Ausfall → Zähler 0, Rate 0, Ausgang 0."""
        module = load_summary()
        code, out = run(module, {"1.5": self.all_tests(20, 0)}, expected=20)
        self.assertEqual(code, 0, out)
        for test in DRAG_TESTS:
            self.assertRegex(out, rf"1\.5\s.*{test}.*\b20\b.*\b0\b.*0(\.0+)?\b")

    def test_arm_with_only_failures(self):
        """Test 3: alle Wiederholungen ausgefallen → Rate 1; Ausfälle sind Messwert, Ausgang 0."""
        module = load_summary()
        code, out = run(module, {"0.5": self.all_tests(0, 20)}, expected=20)
        self.assertEqual(code, 0, out)
        for test in DRAG_TESTS:
            self.assertRegex(out, rf"0\.5\s.*{test}.*\b20\b.*\b20\b.*\b1(\.0+)?\b")
        self.assertEqual(module.count(self.all_tests(0, 20))[DRAG_TESTS[0]].rate, 1.0)

    def test_missing_test_is_named_and_fails(self):
        """Test 4: fehlt ein erwarteter Test in einem Arm, nennt der Bericht ihn, Ausgang 1."""
        module = load_summary()
        text = line(DRAG_TESTS[0], True) * 20 + line(DRAG_TESTS[1], True) * 20
        code, out = run(module, {"1.0": text}, expected=20)
        self.assertEqual(code, 1, out)
        self.assertIn(DRAG_TESTS[2], out)
        self.assertRegex(out, r"(?i)fehlt")

    def test_denominator_differs_from_expected(self):
        """Test 4: Nenner ungleich --expected wird genannt, ist aber kein Fehler (Ausgang 0)."""
        module = load_summary()
        text = line(DRAG_TESTS[0], True) * 19 + line(DRAG_TESTS[1], True) * 20 + line(DRAG_TESTS[2], False) * 20
        code, out = run(module, {"1.0": text}, expected=20)
        self.assertEqual(code, 0, out)
        self.assertRegex(out, rf"{DRAG_TESTS[0]}.*19.*20|Abweichung.*{DRAG_TESTS[0]}")
        self.assertRegex(out, r"(?i)abweich")

    def test_empty_file(self):
        """Test 5: leere Datei → Nenner 0, Ausgang 1."""
        module = load_summary()
        code, out = run(module, {"0.5": ""}, expected=20)
        self.assertEqual(code, 1, out)
        for test in DRAG_TESTS:
            self.assertIn(test, out)

    def test_several_arms_reported_separately(self):
        """Jeder Arm erscheint mit eigenen Zahlen; ein fehlender Test in einem Arm macht den Ausgang 1."""
        module = load_summary()
        code, out = run(module, {"0.5": self.all_tests(15, 5), "1.5": self.all_tests(20, 0)}, expected=20)
        self.assertEqual(code, 0, out)
        self.assertIn("0.5", out)
        self.assertIn("1.5", out)
        self.assertRegex(out, r"0\.25")


UI_TESTS = ROOT / "LooseEndsUITests" / "StartNumberTests.swift"
WORKFLOW = ROOT / ".github" / "workflows" / "now-drag-repeat.yml"


def function_body(source: str, name: str) -> str:
    """Rumpf einer Swift-Funktion bis zur nächsten `func` auf gleicher Einrückung."""
    start = source.index(f"func {name}(")
    rest = source[start + 1:]
    end = rest.find("\n    func ")
    following = rest.find("\n    private func ")
    ends = [e for e in (end, following) if e >= 0]
    return source[start:start + 1 + min(ends)] if ends else source[start:]


class LineStartTests(unittest.TestCase):
    """Randfall: gezählt wird nur, was am Zeilenanfang steht."""

    def test_case_text_inside_an_error_line_is_not_counted(self):
        """Eine Fehlermeldung, die mitten in der Zeile ein Fallende zitiert, zählt nicht."""
        module = load_summary()
        quoted = line("testDraggedRowStaysWhereItWasDropped", True, 1.0)
        text = (line("testDraggedRowStaysWhereItWasDropped", False)
                + "StartNumberTests.swift:42: error: unexpected output: " + quoted
                + "    " + line("testMiddleRowDraggedToTheEnd", True))
        counts = module.count(text)
        dropped = counts["testDraggedRowStaysWhereItWasDropped"]
        self.assertEqual((dropped.total, dropped.failed), (1, 1))
        indented = counts["testMiddleRowDraggedToTheEnd"]
        self.assertEqual((indented.total, indented.failed), (1, 0))


class SourceTests(unittest.TestCase):
    """Gegenprobe am Quelltext für AC-3 und Schnitt 1; Wirkung belegen Simulator- und CI-Läufe."""

    longMessage = False  # Meldungen nennen nur das Gesuchte, nie den ganzen Quelltext

    def test_drag_tests_share_one_helper(self):
        """AC-3: alle drei Ziehtests rufen `drag(` und keiner hat einen eigenen `press(forDuration:thenDragTo:`."""
        source = UI_TESTS.read_text(encoding="utf-8")
        for test in DRAG_TESTS:
            body = function_body(source, test)
            with self.subTest(test=test):
                self.assertIn("drag(", body, f"{test} ruft den Ziehhelfer drag( nicht auf")
                self.assertNotIn("thenDragTo", body, f"{test} hat einen eigenen press(…thenDragTo:)")

    def test_hold_comes_from_one_place(self):
        """Schnitt 2: die Haltedauer liest `LE_DRAG_HOLD`, der Helfer hält nicht mehr fest 0,5 s."""
        source = UI_TESTS.read_text(encoding="utf-8")
        self.assertIn("LE_DRAG_HOLD", source, "LE_DRAG_HOLD fehlt in StartNumberTests.swift")
        helper = function_body(source, "drag")
        self.assertNotIn("forDuration: 0.5", helper, "drag( hält noch fest 0,5 s")
        self.assertIn("dragHold", helper, "drag( nutzt dragHold nicht")
        self.assertIn("#1050", source, "Kommentar mit #1050 an der Konstante fehlt")

    def test_repeat_workflow_counts_every_iteration(self):
        """Schnitt 1: Wiederholung ohne Retry, Haltedauer je Arm an den Test, Auswertung durch das Skript."""
        self.assertTrue(WORKFLOW.is_file(), f"{WORKFLOW.relative_to(ROOT)} fehlt")
        text = WORKFLOW.read_text(encoding="utf-8")
        self.assertIn("workflow_dispatch", text)
        self.assertIn("-test-iterations", text)
        self.assertNotIn("-retry-tests-on-failure", text)
        self.assertIn("TEST_RUNNER_LE_DRAG_HOLD", text)
        self.assertIn("now_drag_repeat_summary.py", text)
        for test in DRAG_TESTS:
            self.assertIn(f"StartNumberTests/{test}", text)


if __name__ == "__main__":
    unittest.main()
