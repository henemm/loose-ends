"""Auswertung des Wiederholungslaufs der drei Ziehtests in „Jetzt“ für #1050.

Liest je Arm (Haltedauer in Sekunden oder `standard` = ohne `LE_DRAG_HOLD`) das Protokoll eines
`xcodebuild test-without-building … -test-iterations N` und zählt aus den Zeilen
„Test Case '-[… StartNumberTests <test>]' passed|failed“ je Ziehtest: Nenner (passed + failed), Zähler (failed)
und Rate = Zähler / Nenner. Zeilen anderer Tests zählen nicht mit.

Dazu zählt es je Ziehtest die Zusatzversuche des Ziehhelfers: Zeilen, die `LE_DRAG_EXTRA_ATTEMPT` enthalten und
zwischen „Test Case '…' started“ und „passed|failed“ desselben Ziehtests stehen. Ein Zusatzversuch ist kein Ausfall
und ändert Nenner, Zähler, Rate und Ausgang nicht; eine solche Zeile außerhalb eines Ziehtests zählt nicht.

Mit `--expected N` nennt es jede Abweichung des Nenners von N. Ausgang 1, wenn in einem Arm ein Ziehtest fehlt
(Nenner 0, auch bei leerer Datei), sonst 0: Ausfälle sind Messwert, kein Fehler des Skripts. Die Ausgabe enthält
nur Arme, Testnamen und Zahlen.

Aufruf: python3 scripts/now_drag_repeat_summary.py --arm 0.5=drag-0.5.log [--arm 1.5=drag-1.5.log …] [--expected N]
"""
import argparse
import re
import sys
from dataclasses import dataclass
from pathlib import Path

DRAG_TESTS = (
    "testDraggedRowStaysWhereItWasDropped",
    "testMiddleRowDraggedToTheEnd",
    "testMiddleRowDraggedToTheMiddle",
)
# Nur Zeilen, die so beginnen: dieselbe Zeichenfolge mitten in einer Fehlermeldung zählt nicht.
_CASE = re.compile(r"^[ \t]*Test Case '-\[(?:[\w.]+\.)?StartNumberTests (\w+)\]' (started|passed|failed)")
# Der Ziehhelfer schreibt je Zusatzversuch eine Aktivität dieses Namens (`StartNumberTests.drag`).
EXTRA_ATTEMPT = "LE_DRAG_EXTRA_ATTEMPT"


@dataclass
class Count:
    """Nenner, Zähler und Zusatzversuche eines Ziehtests in einem Arm."""

    total: int = 0
    failed: int = 0
    extra: int = 0

    @property
    def rate(self) -> float:
        return self.failed / self.total if self.total else 0.0


def count(text: str, tests=DRAG_TESTS) -> dict:
    """Je gezählter Test (Standard: die Ziehtests) ein `Count` aus dem Protokoll; fremde Tests fallen heraus."""
    counts = {test: Count() for test in tests}
    running = None  # der Test, dessen „started“ zuletzt stand und der noch kein Ende hat
    for line in text.splitlines():
        match = _CASE.match(line)
        if match is None:
            if running in counts and EXTRA_ATTEMPT in line:
                counts[running].extra += 1
            continue
        test, verdict = match.groups()
        running = test if verdict == "started" else None
        if verdict == "started" or test not in counts:
            continue
        counts[test].total += 1
        if verdict == "failed":
            counts[test].failed += 1
    return counts


def _arm(value: str):
    arm, sep, path = value.partition("=")
    if not sep or not arm or not path:
        raise argparse.ArgumentTypeError(f"--arm erwartet <Sekunden>=<Datei>, nicht {value!r}")
    return arm, Path(path)


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--arm", type=_arm, action="append", required=True, help="<Sekunden>=<Protokoll>")
    parser.add_argument("--test", action="append", default=None,
                        help="Testname aus StartNumberTests, wiederholbar; ohne: die drei Ziehtests (#1057)")
    parser.add_argument("--expected", type=int, default=None, help="erwarteter Nenner je Test (Iterationen)")
    args = parser.parse_args(argv)

    missing = []
    deviations = []
    print("| Arm (s) | Test | Nenner | Ausfälle | Rate | Zusatzversuche |")
    print("|---|---|---|---|---|---|")
    for arm, path in args.arm:
        text = path.read_text(encoding="utf-8", errors="replace") if path.is_file() else ""
        for test, got in count(text, tuple(args.test or DRAG_TESTS)).items():
            rate = f"{got.rate:.3f}" if got.total else "–"
            print(f"| {arm} | {test} | {got.total} | {got.failed} | {rate} | {got.extra} |")
            if got.total == 0:
                missing.append((arm, test))
            elif args.expected is not None and got.total != args.expected:
                deviations.append((arm, test, got.total))

    if deviations or missing:
        print()
    for arm, test, total in deviations:
        print(f"Abweichung: Arm {arm} {test} Nenner {total}, erwartet {args.expected}")
    for arm, test in missing:
        print(f"Fehlt: Arm {arm} {test} lief nicht (Nenner 0)")
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
