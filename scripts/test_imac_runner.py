"""Tests für Aufräumen und Zustand des iMac-Runners (#1039).

Aufruf: python3 scripts/test_imac_runner.py
`scripts/imac_runner.sh` läuft mit Attrappen für `xcrun`, `tmutil` und `xcodebuild` im PATH und einem temporären HOME.
Ob das echte `simctl` und Time Machine genauso antworten, zeigt nur der Handlauf auf dem iMac (Beleg A der Spec).
"""
import os
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "scripts" / "imac_runner.sh"
TESTFLIGHT = ROOT / ".github" / "workflows" / "testflight.yml"
SELF_HOSTED = "runner.environment == 'self-hosted'"
GUARD = "Free disk on the self-hosted runner"
DAY = 86400

FAKE = r'''#!/bin/bash
echo "$(basename "$0") $*" >> "$FAKE_LOG"
case "$(basename "$0") $1" in
  "xcrun simctl") exit "${FAKE_XCRUN_EXIT:-0}" ;;
  "tmutil listlocalsnapshotdates")
    echo "Snapshot dates for disk /:"
    for d in ${FAKE_SNAPSHOTS:-}; do echo "$d"; done ;;
  "tmutil latestbackup")
    [ -n "${FAKE_LATEST:-}" ] || { echo "no backup" >&2; exit 1; }
    echo "$FAKE_LATEST" ;;
  "xcodebuild -version") echo "Xcode 27.0" ;;
esac
'''


class RunnerScriptTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        base = Path(self.tmp.name)
        self.bin = base / "bin"
        self.bin.mkdir()
        for name in ("xcrun", "tmutil", "xcodebuild"):
            path = self.bin / name
            path.write_text(FAKE)
            path.chmod(0o755)
        self.log = base / "calls.log"
        self.log.write_text("")
        self.home = base / "home"
        self.home.mkdir()

    def tearDown(self):
        self.tmp.cleanup()

    def run_script(self, *args, home=None, **env_extra):
        env = dict(os.environ)
        env.update(HOME=str(home or self.home), PATH=f"{self.bin}:{env['PATH']}", FAKE_LOG=str(self.log))
        env.update(env_extra)
        return subprocess.run(["bash", str(SCRIPT), *args], env=env, capture_output=True, text=True, timeout=60)

    def calls(self):
        return self.log.read_text().splitlines()

    def make_dir(self, path, age_days):
        path.mkdir(parents=True)
        when = time.time() - age_days * DAY
        os.utime(path, (when, when))
        return path

    def support(self, home, kind):
        return home / "Library" / "Developer" / "Xcode" / f"{kind} DeviceSupport"

    def test_clean_deletes_unavailable_simulators(self):
        result = self.run_script("clean")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual([c for c in self.calls() if c.startswith("xcrun")], ["xcrun simctl delete unavailable"])
        self.assertIn("free before", result.stdout)
        self.assertIn("free after", result.stdout)

    def test_clean_without_flag_keeps_device_support(self):
        old_ios = self.make_dir(self.support(self.home, "iOS") / "iPhone17,1 26.2.1 (23C71)", 120)
        old_watch = self.make_dir(self.support(self.home, "watchOS") / "Watch7,1 11.0 (22R1)", 120)
        result = self.run_script("clean")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(old_ios.is_dir())
        self.assertTrue(old_watch.is_dir())

    def test_clean_with_flag_removes_only_old_subfolders(self):
        ios, watch = self.support(self.home, "iOS"), self.support(self.home, "watchOS")
        old_ios = self.make_dir(ios / "iPhone17,1 26.2.1 (23C71)", 120)
        young_ios = self.make_dir(ios / "iPhone17,1 27.0 (24A1)", 10)
        old_watch = self.make_dir(watch / "Watch7,1 11.0 (22R1)", 120)
        young_watch = self.make_dir(watch / "Watch7,1 12.0 (23R1)", 10)
        derived = self.make_dir(self.home / "Library" / "Developer" / "Xcode" / "DerivedData" / "Old", 120)
        stray = ios / "notes.txt"
        stray.write_text("x")
        os.utime(stray, (time.time() - 120 * DAY,) * 2)
        result = self.run_script("clean", "--device-support")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse(old_ios.exists())
        self.assertFalse(old_watch.exists())
        for kept in (young_ios, young_watch, derived, stray):
            self.assertTrue(kept.exists(), kept)
        removed = [l for l in result.stdout.splitlines() if l.startswith("removed ")]
        self.assertEqual(len(removed), 2, result.stdout)

    def test_clean_handles_spaces_in_paths(self):
        home = Path(self.tmp.name) / "home with space"
        home.mkdir()
        old = self.make_dir(self.support(home, "iOS") / "iPhone17,1 26.3 (23D127)", 120)
        result = self.run_script("clean", "--device-support", home=home)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse(old.exists())

    def test_clean_continues_when_simctl_fails(self):
        old = self.make_dir(self.support(self.home, "iOS") / "iPhone17,1 26.3 (23D127)", 120)
        result = self.run_script("clean", "--device-support", FAKE_XCRUN_EXIT="1")
        self.assertIn("simctl delete unavailable failed", result.stdout + result.stderr)
        self.assertFalse(old.exists())

    def test_clean_rejects_unknown_argument(self):
        result = self.run_script("clean", "--everything")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual([c for c in self.calls() if c.startswith("xcrun")], [])

    def test_status_shows_snapshots_and_latest_backup(self):
        result = self.run_script(
            "status", FAKE_SNAPSHOTS="2026-12-02-063346 2026-12-02-073504 2026-12-02-083554",
            FAKE_LATEST="/Volumes/.timemachine/x/2026-12-01-222150.backup/2026-12-01-222150.backup")
        self.assertIn("local snapshots: 3", result.stdout)
        self.assertIn("latest backup: 2026-12-01-222150", result.stdout)
        result = self.run_script("status", FAKE_SNAPSHOTS="", FAKE_LATEST="")
        self.assertIn("local snapshots: 0", result.stdout)
        self.assertIn("latest backup: unbekannt", result.stdout)


class WorkflowTests(unittest.TestCase):
    def test_workflow_cleans_before_disk_guard_in_both_jobs(self):
        jobs = yaml.safe_load(TESTFLIGHT.read_text())["jobs"]
        for job in ("upload", "upload-mac"):
            steps = jobs[job]["steps"]
            names = [s.get("name") for s in steps]
            self.assertIn(GUARD, names, job)
            cleans = [i for i, s in enumerate(steps) if "imac_runner.sh clean" in (s.get("run") or "")]
            self.assertEqual(len(cleans), 1, job)
            step = steps[cleans[0]]
            self.assertLess(cleans[0], names.index(GUARD), job)
            self.assertEqual(step.get("if"), SELF_HOSTED, job)
            self.assertNotIn("--device-support", step["run"], job)


if __name__ == "__main__":
    unittest.main()
