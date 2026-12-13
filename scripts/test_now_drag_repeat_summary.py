"""Tests für #1050: Auswertung des Wiederholungslaufs der drei Ziehtests in „Jetzt“.

Aufruf: python3 scripts/test_now_drag_repeat_summary.py
Die CI fährt die Datei über `scripts/run_script_tests.py`.

Geprüft wird `scripts/now_drag_repeat_summary.py`:
- generisch (AC-7): über zufällig erzeugte Protokolle mit festem Startwert 1050 gilt je Arm und Test
  Nenner = Zahl der Fälle, Zähler = Zahl der `failed`-Zeilen, Rate = Zähler / Nenner;
- an benannten Randfällen (Test 2 bis 5 der Spec): kein Ausfall, nur Ausfälle, fehlender Test,
  Nenner ungleich `--expected`, fremde Tests im Protokoll, leere Datei;
- Zusatzversuche (Test 5b, AC-4c): Zeilen `LE_DRAG_EXTRA_ATTEMPT <n>` zwischen „started“ und „passed|failed“
  eines Ziehtests werden je Arm und Test gezählt und ändern Nenner, Zähler und Ausgang nicht.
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


def run(module, arms: dict[str, str], expected: int, tests=()) -> tuple[int, str]:
    """Schreibt je Arm eine Protokolldatei und ruft `main` wie die CI; liefert Ausgang und Ausgabe."""
    with tempfile.TemporaryDirectory() as folder:
        argv = ["--expected", str(expected)]
        for test in tests:
            argv += ["--test", test]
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


def started(test: str) -> str:
    """So schreibt xcodebuild den Beginn eines Testfalls ins Protokoll."""
    return f"Test Case '-[LooseEndsUITests.StartNumberTests {test}]' started.\n"


def marker(attempt: int, seconds: float = 31.07) -> str:
    """So kommt eine Aktivität des Tests im Protokoll an: eingerückt, mit Zeitstempel davor."""
    return f"    t = {seconds:8.2f}s LE_DRAG_EXTRA_ATTEMPT {attempt}\n"


def repetition(test: str, passed: bool, extra: int) -> str:
    """Eine Wiederholung: Beginn, Aktivitäten, darunter `extra` Zusatzversuche, Ende."""
    lines = [started(test), "    t =     0.01s Start Test at 2026-12-07 07:25:12.975\n"]
    lines += [marker(attempt) for attempt in range(1, extra + 1)]
    lines.append("    t =    40.00s Tear Down\n")
    return "".join(lines) + line(test, passed)


class ChosenTestsTests(unittest.TestCase):
    """#1057: `--test` zählt genau die genannten Tests, ohne `--test` bleiben es die Ziehtests."""

    CHOSEN = ("testStruckThroughRowInNowOpensNoMenu", "testSwipeStillCompletesInNow")

    def test_random_logs_count_only_the_chosen_tests(self):
        """Beliebige Mischungen: je genanntem Test Nenner und Ausfälle exakt, Ziehtests fallen heraus."""
        module = load_summary()
        rng = random.Random(1057)
        for _ in range(200):
            expected = {t: [0, 0] for t in self.CHOSEN}
            parts = []
            for _ in range(rng.randint(0, 40)):
                test = rng.choice(self.CHOSEN + DRAG_TESTS)
                passed = rng.random() < 0.7
                parts.append(line(test, passed))
                if test in expected:
                    expected[test][0] += 1
                    expected[test][1] += 0 if passed else 1
            counts = module.count("".join(parts), self.CHOSEN)
            self.assertEqual(set(counts), set(self.CHOSEN))
            for test, (total, failed) in expected.items():
                self.assertEqual((counts[test].total, counts[test].failed), (total, failed), test)

    def test_main_reports_the_chosen_tests(self):
        """`main --test …`: Bericht nennt die gewählten Tests, keinen Ziehtest; ein fehlender bricht mit 1 ab."""
        module = load_summary()
        text = line(self.CHOSEN[0], True) * 19 + line(self.CHOSEN[0], False)
        code, out = run(module, {"standard": text}, expected=20, tests=self.CHOSEN)
        self.assertEqual(code, 1, out)
        self.assertRegex(out, rf"standard\s.*{self.CHOSEN[0]}.*\b20\b.*\b1\b.*0\.050")
        self.assertIn(f"Fehlt: Arm standard {self.CHOSEN[1]}", out)
        for test in DRAG_TESTS:
            self.assertNotIn(test, out)


class ExtraAttemptTests(unittest.TestCase):
    """Test 5b: Zusatzversuche werden je Arm und Test gezählt und sind kein Ausfall."""

    def test_random_logs_count_extra_attempts(self):
        """200 zufällige Durchgänge: je Wiederholung 0–2 Markerzeilen; Nenner, Zähler, Ausgang wie ohne sie."""
        module = load_summary()
        rng = random.Random(1050)
        for case in range(200):
            arms_with, arms_without, truth = {}, {}, {}
            for arm in [f"{0.5 * (n + 1)}" for n in range(rng.randint(1, 4))]:
                with_markers, without = [], []
                for test in DRAG_TESTS + OTHER_TESTS:
                    extras = 0
                    for _ in range(rng.randint(1, 30)):
                        ok, extra = rng.random() < 0.8, rng.randint(0, 2)
                        extras += extra
                        with_markers.append(repetition(test, ok, extra))
                        without.append(repetition(test, ok, 0))
                    truth[(arm, test)] = extras
                arms_with[arm], arms_without[arm] = "".join(with_markers), "".join(without)
                counts, plain = module.count(arms_with[arm]), module.count(arms_without[arm])
                for test in DRAG_TESTS:
                    with self.subTest(case=case, arm=arm, test=test):
                        self.assertEqual(counts[test].extra, truth[(arm, test)])
                        self.assertEqual(plain[test].extra, 0)
                        self.assertEqual((counts[test].total, counts[test].failed),
                                         (plain[test].total, plain[test].failed))
            code_with, _ = run(module, arms_with, expected=20)
            code_without, _ = run(module, arms_without, expected=20)
            self.assertEqual(code_with, code_without, f"Durchgang {case}")

    def test_no_extra_attempt_is_reported_as_zero(self):
        """Randfall: kein Zusatzversuch → die Spalte steht da und nennt 0."""
        module = load_summary()
        text = "".join(repetition(test, True, 0) * 20 for test in DRAG_TESTS)
        code, out = run(module, {"standard": text}, expected=20)
        self.assertEqual(code, 0, out)
        self.assertIn("Zusatzversuche", out)
        for test in DRAG_TESTS:
            self.assertEqual(module.count(text)[test].extra, 0)
            self.assertRegex(out, rf"\| standard \| {test} \| 20 \| 0 \| 0\.000 \| 0 \|")

    def test_extra_attempt_in_a_failed_repetition_counts_as_both(self):
        """Randfall: Zusatzversuche in einer ausgefallenen Wiederholung zählen als Zusatzversuch und als Ausfall."""
        module = load_summary()
        test = DRAG_TESTS[0]
        text = repetition(test, False, 2) + repetition(test, True, 1) + repetition(test, True, 0)
        got = module.count(text)[test]
        self.assertEqual((got.total, got.failed, got.extra), (3, 1, 3))
        others = "".join(repetition(other, True, 0) * 3 for other in DRAG_TESTS[1:])
        code, out = run(module, {"1.5": text + others}, expected=3)
        self.assertEqual(code, 0, out)
        self.assertRegex(out, rf"\| 1\.5 \| {test} \| 3 \| 1 \| 0\.333 \| 3 \|")

    def test_marker_outside_a_test_case_does_not_count(self):
        """Randfall: Marker vor dem ersten Fall, zwischen zwei Fällen, nach dem letzten und in einem fremden Test."""
        module = load_summary()
        test = DRAG_TESTS[0]
        text = (marker(1) + repetition(test, True, 1) + marker(2) + repetition(OTHER_TESTS[0], True, 2)
                + repetition(test, False, 0) + marker(1))
        got = module.count(text)[test]
        self.assertEqual((got.total, got.failed, got.extra), (2, 1, 1))
        for other in DRAG_TESTS[1:]:
            self.assertEqual(module.count(text)[other].extra, 0)


UI_TESTS = ROOT / "LooseEndsUITests" / "StartNumberTests.swift"
DRAG_HELPER = ROOT / "LooseEndsUITests" / "ListDrag.swift"  # der gemeinsame Ziehhelfer seit #1066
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
        source = DRAG_HELPER.read_text(encoding="utf-8")
        self.assertIn("LE_DRAG_HOLD", source, "LE_DRAG_HOLD fehlt in ListDrag.swift")
        helper = source[source.index("func drag(_ title: String, onto target:"):]
        self.assertNotIn("forDuration: 0.5", helper, "drag( hält noch fest 0,5 s")
        self.assertIn("dragHold", helper, "drag( nutzt dragHold nicht")
        self.assertIn("#1050", source, "Kommentar mit #1050 an der Konstante fehlt")
        # #1066 AC-13: StartNumberTests zieht nur über den gemeinsamen Helfer.
        tests = UI_TESTS.read_text(encoding="utf-8")
        self.assertIn("ListDrag(", tests, "StartNumberTests nutzt ListDrag nicht")
        self.assertNotIn("thenDragTo", tests.split("// MARK: No menu")[0], "StartNumberTests hat einen eigenen Ziehcode")

    def test_repeat_workflow_counts_every_iteration(self):
        """Schnitt 1: Wiederholung ohne Retry, Haltedauer je Arm an den Test, Auswertung durch das Skript."""
        self.assertTrue(WORKFLOW.is_file(), f"{WORKFLOW.relative_to(ROOT)} fehlt")
        text = WORKFLOW.read_text(encoding="utf-8")
        self.assertIn("workflow_dispatch", text)
        self.assertIn("-test-iterations", text)
        self.assertNotIn("-retry-tests-on-failure", text)
        self.assertIn("TEST_RUNNER_LE_DRAG_HOLD", text)
        self.assertIn("now_drag_repeat_summary.py", text)
        self.assertIn("-only-testing:LooseEndsUITests/StartNumberTests/$test", text)
        for test in DRAG_TESTS:
            self.assertIn(test, text, "ohne Eingabe `tests` laufen die drei Ziehtests")
        self.assertIn('args+=(--test "$test")', text, "die Auswertung zählt die gewählten Tests (#1057)")


if __name__ == "__main__":
    unittest.main()
