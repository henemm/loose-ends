"""Tests für die CI auf Xcode 27.0 ohne Absenkung (#178).

Aufruf: python3 scripts/test_ci_xcode27.py
Die Schritte laufen gegen nachgebaute `xcodebuild`/`xcrun`; ob das Image sie wirklich so liefert,
zeigt nur der echte CI-Lauf.
"""
import importlib.util
import json
import os
import random
import shutil
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
GITHUB = ROOT / ".github"
ACTION = GITHUB / "actions" / "select-xcode-27" / "action.yml"
CI = GITHUB / "workflows" / "ci.yml"
STRESS = GITHUB / "workflows" / "speech-stress.yml"
TESTFLIGHT = GITHUB / "workflows" / "testflight.yml"
# #839: the three macOS jobs of the TestFlight run go to the self-hosted runner on the iMac unless the
# input `runner` says `github`; a v* tag has no input and goes to the iMac too.
IMAC_JOBS = ("schema-check", "upload", "upload-mac")
IMAC_RUNS_ON = """${{ (inputs.runner || 'imac') == 'github' && 'xcode-27' || fromJSON('["self-hosted","imac-testflight"]') }}"""
SELF_HOSTED = "runner.environment == 'self-hosted'"
ACTION_REF = "./.github/actions/select-xcode-27"
# #995: jobs that need no Xcode (diff decision, smoke summary, language list) run on Linux and hold no macOS runner.
NO_XCODE_JOBS = ("changes", "ui-smoke", "languages")
RUNTIME_27 = "com.apple.CoreSimulator.SimRuntime.iOS-27-0"
RUNTIME_26 = "com.apple.CoreSimulator.SimRuntime.iOS-26-0"
# #1081: runner images that break iOS 27.0 simulators pick iOS 27.2 instead (scripts/ci_sim_runtime.py).
RUNTIME_27_2 = "com.apple.CoreSimulator.SimRuntime.iOS-27-2"
PREPARE_ACTION = GITHUB / "actions" / "prepare-ui-simulator" / "action.yml"
SIM_RUNTIME = ROOT / "scripts" / "ci_sim_runtime.py"
# #767: the archive checks read MARKETING_VERSION from project.yml; these two lines only read, never write.
READS_PROJECT_YML = (
    """MARKETING=$(sed -n 's/^ *MARKETING_VERSION: *"\\(.*\\)"$/\\1/p' project.yml)""",
    """[ -n "$MARKETING" ] || { echo "::error::MARKETING_VERSION not found in project.yml"; exit 1; }""",
)


def load(path):
    return yaml.safe_load(path.read_text())


def jobs():
    """Alle Jobs aus ci.yml und speech-stress.yml, als (Datei, Job-Schlüssel, Job)."""
    return [(p.name, key, job) for p in (CI, STRESS) for key, job in load(p)["jobs"].items()]


def step_named(job, prefix):
    return next(s for s in job["steps"] if s.get("name", "").startswith(prefix))


def write_exe(folder, name, body):
    path = folder / name
    path.write_text("#!/bin/bash\n" + body)
    path.chmod(path.stat().st_mode | stat.S_IEXEC)


def run_bash(script, fakes, extra_env=None):
    env = {**os.environ, "PATH": f"{fakes}:{os.environ['PATH']}", **(extra_env or {})}
    return subprocess.run(["bash", "-e", "-o", "pipefail", "-c", script],
                          capture_output=True, text=True, env=env)


# #768: writing sed in every spelling (-ni, -i.bak, two spaces, -n -i, --in-place); [[:space:]] for BSD and GNU grep.
LOWERING = r"sed([[:space:]]+-[A-Za-z]+)*[[:space:]]+(-[A-Za-z]*i|--in-place)|26\.0|macos-26|project\.yml"


def lowering_hits(directory):
    result = subprocess.run(["grep", "-rnE", LOWERING, str(directory)], capture_output=True, text=True)
    return [hit for hit in result.stdout.splitlines() if hit.split(":", 2)[2].strip() not in READS_PROJECT_YML]


class SelectXcodeAction(unittest.TestCase):
    def run_check(self, reported):
        script = load(ACTION)["runs"]["steps"][0]["run"]
        with tempfile.TemporaryDirectory() as tmp:
            fakes = Path(tmp)
            write_exe(fakes, "sudo", 'exec "$@"\n')
            write_exe(fakes, "xcode-select", 'echo "xcode-select $*" >> "$CALLS"\n')
            write_exe(fakes, "xcodebuild", f'printf "{reported}\\nBuild version 27A266a\\n"\n')
            calls = fakes / "calls"
            result = run_bash(script, fakes, {"CALLS": str(calls), "RUNNER_ENVIRONMENT": "github-hosted"})
            return result, calls.read_text() if calls.exists() else ""

    def test_selects_fixed_xcode_27_app(self):
        _, calls = self.run_check("Xcode 27.0")
        self.assertIn("-s /Applications/Xcode_27.app", calls)

    def test_accepts_xcode_27_0(self):
        result, _ = self.run_check("Xcode 27.0")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_rejects_other_version(self):
        for reported in ("Xcode 26.6", "Xcode 27.2"):
            result, _ = self.run_check(reported)
            self.assertEqual(result.returncode, 1, reported)
            self.assertIn("::error::", result.stdout + result.stderr, reported)


class SelectXcodeOnTheImac(unittest.TestCase):
    """#839: on the self-hosted runner the action neither uses sudo nor switches the machine's Xcode."""

    def run_check(self, version, build):
        script = load(ACTION)["runs"]["steps"][0]["run"]
        with tempfile.TemporaryDirectory() as tmp:
            fakes = Path(tmp)
            write_exe(fakes, "sudo", 'echo "sudo $*" >> "$CALLS"; exec "$@"\n')
            write_exe(fakes, "xcode-select", 'echo "xcode-select $*" >> "$CALLS"\n')
            write_exe(fakes, "xcodebuild", f'printf "{version}\\nBuild version {build}\\n"\n')
            calls, env_file = fakes / "calls", fakes / "github_env"
            env_file.touch()
            result = run_bash(script, fakes, {"CALLS": str(calls), "GITHUB_ENV": str(env_file),
                                              "RUNNER_ENVIRONMENT": "self-hosted"})
            return result, calls.read_text() if calls.exists() else "", env_file.read_text()

    def test_self_hosted_never_uses_sudo_or_xcode_select(self):
        result, calls, env = self.run_check("Xcode 27.2", "27B52")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(calls, "", "kein sudo, kein xcode-select auf dem iMac")
        self.assertIn("DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer", env.splitlines())

    def test_self_hosted_accepts_released_27(self):
        # 27A266a is the real build version of the released Xcode 27.0 (xcodereleases.com): a trailing letter is no beta.
        for version, build in (("Xcode 27.2", "27B52"), ("Xcode 27.0", "27A266a"), ("Xcode 27", "27A100")):
            with self.subTest(version=version):
                result, _, _ = self.run_check(version, build)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_self_hosted_rejects_other_major(self):
        for version, build in (("Xcode 26.6", "17F113"), ("Xcode 28.0", "28A1"), ("Xcode 270.1", "270A1")):
            with self.subTest(version=version):
                result, _, env = self.run_check(version, build)
                self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
                self.assertIn("::error::", result.stdout + result.stderr)

    def test_self_hosted_never_looks_at_xcode_beta(self):
        # The beta boundary is the fixed path: Apple ships betas as Xcode-beta.app, the build version tells nothing.
        script = load(ACTION)["runs"]["steps"][0]["run"]
        self.assertNotIn("Xcode-beta", script)
        self.assertIn("DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer", script)


class TestFlightOnTheImac(unittest.TestCase):
    """#839: TestFlight archives on the iMac by default; GitHub's xcode-27 stays the fallback."""

    def workflow(self):
        return load(TESTFLIGHT)

    def test_testflight_jobs_default_to_the_imac(self):
        jobs_ = self.workflow()["jobs"]
        for key in IMAC_JOBS:
            self.assertEqual(jobs_[key]["runs-on"], IMAC_RUNS_ON, key)
            self.assertIn(ACTION_REF, [s.get("uses") for s in jobs_[key]["steps"]], key)
        for key in ("confirm", "confirm-mac"):
            self.assertEqual(jobs_[key]["runs-on"], "ubuntu-latest", key)
        for path in sorted((GITHUB / "workflows").glob("*.yml")):
            for key, job in load(path)["jobs"].items():
                if path == TESTFLIGHT and key in IMAC_JOBS:
                    continue
                self.assertIn(job.get("runs-on"), ("xcode-27", "ubuntu-latest", None), f"{path.name}:{key}")

    def test_runner_input_offers_imac_and_github(self):
        # PyYAML reads the key `on` as True.
        inputs = self.workflow()[True]["workflow_dispatch"]["inputs"]
        runner = inputs["runner"]
        self.assertEqual(runner["type"], "choice")
        self.assertEqual(runner["options"], ["imac", "github"])
        self.assertEqual(runner["default"], "imac")
        self.assertFalse(runner.get("required", False))

    def test_label_only_in_testflight(self):
        for path in sorted(p for p in GITHUB.rglob("*") if p.is_file()):
            text = path.read_text(errors="ignore")
            if "imac-testflight" in text:
                self.assertEqual(path, TESTFLIGHT, path)
            if "self-hosted" in text:
                self.assertIn(path, (TESTFLIGHT, ACTION), path)
        self.assertIn("imac-testflight", TESTFLIGHT.read_text())

    def test_disk_guard_and_cleanup_only_on_self_hosted(self):
        for key in ("upload", "upload-mac"):
            steps = self.workflow()["jobs"][key]["steps"]
            self.assertEqual(steps[0].get("uses"), "actions/checkout@v7", key)
            # #1039: "Clean throwaway data" stands between checkout and the guard, so find the guard by name.
            guard = next((s for s in steps if s.get("name", "").startswith("Free disk on the self-hosted runner")), {})
            self.assertTrue(guard, key)
            self.assertEqual(guard.get("if"), SELF_HOSTED, key)
            cleanup = steps[-1]
            self.assertIn("always()", cleanup.get("if", ""), key)
            self.assertIn(SELF_HOSTED, cleanup.get("if", ""), key)

    def run_guard(self, key, free_gib):
        steps = self.workflow()["jobs"][key]["steps"]
        script = next(s for s in steps if s.get("name") == "Free disk on the self-hosted runner")["run"]
        with tempfile.TemporaryDirectory() as tmp:
            fakes, work = Path(tmp) / "bin", Path(tmp) / "work"
            fakes.mkdir()
            work.mkdir()
            # A df that answers in the unit asked for (-k, -m, -g), POSIX columns, 1 KiB blocks by default.
            write_exe(fakes, "df", f"""
unit=1024
for a in "$@"; do case "$a" in -*m*) unit=1048576;; -*g*) unit=1073741824;; esac; done
avail=$(( {free_gib} * 1073741824 / unit ))
echo "Filesystem 1024-blocks Used Available Capacity Mounted on"
echo "/dev/disk3s5 971350180 900000000 $avail 99% /System/Volumes/Data"
""")
            return run_bash(f"cd {work}\n{script}", fakes, {"GITHUB_WORKSPACE": str(work)})

    def test_disk_guard_stops_below_10_gib(self):
        for key in ("upload", "upload-mac"):
            low = self.run_guard(key, 9)
            self.assertEqual(low.returncode, 1, f"{key}: {low.stdout}{low.stderr}")
            self.assertIn("::error::", low.stdout + low.stderr, key)
            ok = self.run_guard(key, 11)
            self.assertEqual(ok.returncode, 0, f"{key}: {ok.stdout}{ok.stderr}")

    def test_cleanup_stays_in_the_workspace(self):
        jobs_ = self.workflow()["jobs"]
        for key, archive in (("upload", "Archive"), ("upload-mac", "Archive (macOS)")):
            step = next(s for s in jobs_[key]["steps"] if s.get("name") == archive)
            self.assertIn("-derivedDataPath build/DerivedData", step["run"], key)
            script = jobs_[key]["steps"][-1]["run"]
            with tempfile.TemporaryDirectory() as tmp:
                home, work = Path(tmp) / "home", Path(tmp) / "work"
                other = home / "Library" / "Developer" / "Xcode" / "DerivedData" / "LooseEnds-session-x"
                other.mkdir(parents=True)
                (work / "build" / "DerivedData" / "Build").mkdir(parents=True)
                (work / "build" / "LooseEnds.xcarchive").mkdir()
                (work / "project.yml").write_text("keep")
                result = subprocess.run(["bash", "-e", "-o", "pipefail", "-c", script], cwd=work,
                                        capture_output=True, text=True,
                                        env={**os.environ, "HOME": str(home), "GITHUB_WORKSPACE": str(work)})
                self.assertEqual(result.returncode, 0, f"{key}: {result.stdout}{result.stderr}")
                self.assertFalse((work / "build").exists(), key)
                self.assertTrue(other.is_dir(), f"{key}: DerivedData anderer Sitzungen bleibt")
                self.assertTrue((work / "project.yml").exists(), key)


class Workflows(unittest.TestCase):
    def test_every_job_runs_on_xcode_27_with_the_action(self):
        for name, key, job in jobs():
            if name == "ci.yml" and key in NO_XCODE_JOBS:
                self.assertEqual(job["runs-on"], "ubuntu-latest", f"{name}:{key}")
                continue
            self.assertEqual(job["runs-on"], "xcode-27", f"{name}:{key}")
            uses = [s.get("uses") for s in job["steps"]]
            self.assertIn(ACTION_REF, uses, f"{name}:{key}")

    def test_no_lowering_anywhere_in_github(self):
        self.assertEqual(lowering_hits(GITHUB), [], "Absenkung noch vorhanden")

    def test_sed_pattern_catches_every_writing_spelling(self):
        spellings = ("sed -i 's/a/b/' f", "sed -ni 's/a/b/p' f", "sed -i.bak 's/a/b/' f",
                     "sed  -i 's/a/b/' f", "sed -n -i 's/a/b/p' f", "sed --in-place 's/a/b/' f")
        for line in spellings:
            with self.subTest(line=line), tempfile.TemporaryDirectory() as tmp:
                copy = Path(tmp) / ".github"
                shutil.copytree(GITHUB, copy)
                (copy / "probe.sh").write_text(line + "\n")
                self.assertNotEqual(lowering_hits(copy), [], line)

    def test_sed_pattern_ignores_reading_sed(self):
        with tempfile.TemporaryDirectory() as tmp:
            copy = Path(tmp) / ".github"
            shutil.copytree(GITHUB, copy)
            (copy / "probe.sh").write_text("sed -n 1p f\nsed -n 's/a/b/p' f\n")
            self.assertEqual(lowering_hits(copy), [])

    def test_unit_job_runs_every_script_test(self):
        """#185: every scripts/test_*.py runs in CI, in one step, before Xcode."""
        steps = load(CI)["jobs"]["unit-tests"]["steps"]
        step = step_named(load(CI)["jobs"]["unit-tests"], "Script tests")
        # #995: the parallel runner instead of a serial `unittest discover`, with the venv's Python.
        self.assertIn('"$RUNNER_TEMP/script-tests/bin/python" scripts/run_script_tests.py', step["run"])
        self.assertNotIn("unittest discover", step["run"])
        names = [s.get("name") for s in steps]
        self.assertLess(names.index("Script tests"), names.index("Build and test"))

    def test_check_names_unchanged(self):
        names = {job["name"] for _, _, job in jobs()}
        for expected in ("Unit Tests (macOS destination)", "Build (iOS Simulator)", "UI Smoke (iOS Simulator)",
                         "Shipped languages", "UI iPad (iOS Simulator)", "Mac Gallery (macOS)"):
            self.assertIn(expected, names)

    def test_ui_smoke_has_a_diagnosis_step_that_never_fails(self):
        job = load(CI)["jobs"]["ui-smoke-shard"]
        step = step_named(job, "Diagnose")
        self.assertTrue(step.get("continue-on-error"), "Diagnose darf den Lauf nie abbrechen")
        self.assertIn("xcodebuild -version", step["run"])

    def test_workflows_wait_for_the_simulator_to_finish_booting(self):
        for workflow, key, first_use in ((CI, "ui-smoke-shard", "Run UI smoke tests"), (STRESS, "stress", "Build for testing")):
            steps = load(workflow)["jobs"][key]["steps"]
            names = [s.get("name") for s in steps]
            wait = step_named(load(workflow)["jobs"][key], "Wait until the simulator")
            self.assertIn('simctl bootstatus "$SIM_UDID" -b', wait["run"], workflow.name)
            self.assertLess(names.index(wait["name"]), names.index(first_use), workflow.name)
            self.assertLess(names.index(step_named(load(workflow)["jobs"][key], "Pick a simulator")["name"]),
                            names.index(wait["name"]), workflow.name)

    def test_ui_smoke_lets_the_simulator_settle_and_runs_without_parallel_clones(self):
        job = load(CI)["jobs"]["ui-smoke-shard"]
        names = [s.get("name") for s in job["steps"]]
        settle = step_named(job, "Let the simulator settle")
        self.assertTrue(settle.get("continue-on-error"), "Das Abwarten darf den Lauf nie abbrechen")
        self.assertLessEqual(settle.get("timeout-minutes", 999), 5)
        self.assertGreater(names.index(settle["name"]), names.index(step_named(job, "Wait until the simulator")["name"]))
        self.assertLess(names.index(settle["name"]), names.index("Run UI smoke tests"))
        self.assertIn("-parallel-testing-enabled NO", step_named(job, "Run UI smoke tests")["run"])
        self.assertIn("com.apple.PosterBoard", settle["run"])
        self.assertIn("|| true", settle["run"], "Jeder Abschaltversuch darf scheitern")

    def test_unit_job_prints_measurement_reports_into_its_own_log(self):
        job = load(CI)["jobs"]["unit-tests"]
        names = [s.get("name") for s in job["steps"]]
        step = step_named(job, "Print measurement reports")
        self.assertTrue(step.get("continue-on-error"), "Der Bericht darf den Lauf nie abbrechen")
        self.assertEqual(step.get("if"), "always() && needs.changes.outputs.app == 'true'")  # #995
        self.assertIn("-REPORT BEGIN", step["run"])
        self.assertIn("-REPORT END", step["run"])
        self.assertGreater(names.index(step["name"]), names.index("Build and test"))
        self.assertLess(names.index(step["name"]), names.index("Upload test results"))


class MacGallery(unittest.TestCase):
    """#511: the Mac app photographed in CI, never on Henning's Mac."""

    def job(self):
        return load(CI)["jobs"]["mac-gallery"]

    def names(self):
        return [s.get("name") for s in self.job()["steps"]]

    def test_job_runs_on_xcode_27_and_never_fails_silently(self):
        job = self.job()
        self.assertEqual(job["name"], "Mac Gallery (macOS)")
        self.assertEqual(job["runs-on"], "xcode-27")
        self.assertIn(ACTION_REF, [s.get("uses") for s in job["steps"]])
        self.assertNotIn("continue-on-error", job, "Eine still scheiternde Galerie ist kein Nachweis")

    def test_job_limit_keeps_a_quarter_in_reserve(self):
        # #974: gemessen 2026-11-23/24 auf main und #993: 36,0–41,3 min je Lauf, also ≥ 56 min Limit
        # für höchstens 75 % Auslastung; mit 40 min brach jeder zweite Lauf ohne Testfehler ab.
        self.assertGreaterEqual(self.job()["timeout-minutes"], 56)

    def test_runs_only_the_mac_gallery_on_the_mac_with_ad_hoc_signing(self):
        run = step_named(self.job(), "Run Mac gallery")["run"]
        self.assertIn("-destination 'platform=macOS'", run)
        self.assertIn("-only-testing:LooseEndsUITests/MacGalleryTests", run)
        self.assertEqual(run.count("-only-testing:"), 1, "nur die Galerie, nicht alle UI-Tests")
        self.assertIn("-resultBundlePath MacGallery.xcresult", run)
        for arg in ("CODE_SIGN_IDENTITY=-", "CODE_SIGN_STYLE=Manual", "DEVELOPMENT_TEAM=", "CODE_SIGN_ENTITLEMENTS="):
            self.assertIn(arg, run.split(), arg)

    def test_click_test_runs_in_the_sandbox_of_the_real_app(self):
        """#544: the click test's app carries the App Sandbox of project.yml; without it the open panel opened
        in CI and not in the TestFlight app. Build, re-sign with the generated entitlements, then test."""
        job, names = self.job(), self.names()
        sandbox = step_named(job, "Sandbox of the real app")
        build = step_named(job, "Build the click test")
        sign = step_named(job, "Sign the app with the sandbox")
        test = step_named(job, "Run the click test in the sandbox")
        self.assertIn("scripts/mac_ci_entitlements.py \"$RUNNER_TEMP/mac-sandbox.plist\"", sandbox["run"])
        self.assertIn("build-for-testing", build["run"])
        self.assertIn("codesign --force --sign - --entitlements \"$RUNNER_TEMP/mac-sandbox.plist\"", sign["run"])
        self.assertIn("test-without-building", test["run"])
        self.assertIn("-only-testing:LooseEndsUITests/MacDetailClickTests", test["run"])
        self.assertEqual(test["run"].count("-only-testing:"), 1)
        for step in (build, test):
            self.assertIn("-derivedDataPath build/click", step["run"])
        order = [names.index(s["name"]) for s in (sandbox, build, sign, test)]
        self.assertEqual(order, sorted(order), "Sandbox, Bau, Signatur, Test in dieser Reihenfolge")
        self.assertGreater(order[0], names.index(step_named(job, "Enable UI automation")["name"]))
        for step in (sandbox, build, sign, test):
            self.assertEqual(step.get("if"), "${{ !cancelled() }}", "auch nach einer roten Galerie")

    def test_automation_mode_is_enabled_before_the_test(self):
        names = self.names()
        step = step_named(self.job(), "Enable UI automation")
        self.assertIn("sudo automationmodetool enable-automationmode-without-authentication", step["run"])
        self.assertIn("DevToolsSecurity -enable", step["run"])
        self.assertLess(names.index(step["name"]), names.index(step_named(self.job(), "Run Mac gallery")["name"]))

    def test_diagnosis_export_and_upload_run_after_a_failure(self):
        job, names = self.job(), self.names()
        test_at = names.index(step_named(job, "Run Mac gallery")["name"])
        diagnose = step_named(job, "Diagnose UI automation")
        self.assertTrue(diagnose.get("continue-on-error"), "Die Diagnose darf den Lauf nie abbrechen")
        for prefix in ("Diagnose UI automation", "Export Mac gallery", "Upload Mac gallery"):
            step = step_named(job, prefix)
            self.assertEqual(step.get("if"), "always()", prefix)
            self.assertGreater(names.index(step["name"]), test_at, prefix)
        upload = step_named(job, "Upload Mac gallery")
        self.assertEqual(upload["with"]["name"], "MacGallery")
        self.assertEqual(upload["with"]["path"], "MacGallery")

    def test_export_keeps_only_mac_gallery_attachments(self):
        script = step_named(self.job(), "Export Mac gallery")["run"]
        manifest = [{"attachments": [
            {"suggestedHumanReadableName": "mac-gallery-light-1-start_0_AB12.png", "exportedFileName": "a.png"},
            {"suggestedHumanReadableName": "mac-gallery-light-window-size_0_CD34.txt", "exportedFileName": "b.txt"},
            {"suggestedHumanReadableName": "gallery-light-1-start_0_EF56.png", "exportedFileName": "c.png"},
            {"suggestedHumanReadableName": "Screenshot at failure_0_GH78.png", "exportedFileName": "d.png"},
        ]}]
        with tempfile.TemporaryDirectory() as tmp:
            fakes, work = Path(tmp) / "bin", Path(tmp) / "work"
            fakes.mkdir()
            work.mkdir()
            write_exe(fakes, "xcrun", """
out=""; while [ $# -gt 0 ]; do [ "$1" = "--output-path" ] && out="$2"; shift; done
cp "$FIXTURE"/* "$out"/
""")
            fixture = Path(tmp) / "fixture"
            fixture.mkdir()
            (fixture / "manifest.json").write_text(json.dumps(manifest))
            for name in ("a.png", "b.txt", "c.png", "d.png"):
                (fixture / name).write_text(name)
            result = run_bash(f"cd {work}\n{script}", fakes, {"FIXTURE": str(fixture)})
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertEqual(sorted(p.name for p in (work / "MacGallery").iterdir()),
                             ["mac-gallery-light-1-start.png", "mac-gallery-light-window-size.txt"])

    def test_ui_smoke_neither_runs_nor_exports_the_mac_gallery(self):
        smoke = load(CI)["jobs"]["ui-smoke-shard"]
        self.assertNotIn("MacGallery", yaml.safe_dump(smoke))
        self.assertEqual(step_named(smoke, "Upload design gallery")["with"]["name"], "DesignGallery-${{ matrix.shard }}")

    MAC_SOURCES = ("MacGalleryTests.swift", "MacUITestSupport.swift", "MacDetailClickTests.swift")

    def mac_source(self, name):
        lines = [l for l in (ROOT / "LooseEndsUITests" / name).read_text().splitlines()
                 if l.strip() and not l.lstrip().startswith("//")]
        self.assertEqual(lines[0].strip(), "#if os(macOS)", name)
        self.assertEqual(lines[-1].strip(), "#endif", name)
        return "\n".join(lines)

    def test_gallery_source_is_mac_only(self):
        # The helpers moved to MacUITestSupport with #544; gallery and click test share them.
        sources = {name: self.mac_source(name) for name in self.MAC_SOURCES}
        combined = "\n".join(sources.values())
        for name in ("mac-gallery-", "window-size", "viewRow_new", "startCaptureField", "detailRawTextMarker"):
            self.assertIn(name, combined, name)
        self.assertIn(".screenshot()", combined)
        for name, source in sources.items():
            self.assertNotIn("app.screenshot()", source, f"{name}: das Hauptfenster, nicht der ganze Bildschirm")
        for name in ("MacGalleryTests.swift", "MacDetailClickTests.swift"):
            self.assertIn("mac-gallery-", sources[name], f"{name} liefert Bilder ins Artefakt MacGallery")

    def test_click_test_clicks_the_fields_and_both_pickers(self):
        """#544: the click test reaches Note, subtask, File and Photo; the gallery only photographs ("Add more" gone, #560)."""
        source = self.mac_source("MacDetailClickTests.swift")
        for identifier in ("noteField", "subtaskTextField", "addFileButton", "addPhotoButton"):
            self.assertIn(identifier, source, identifier)
        self.assertIn("hasKeyboardFocus", source, "der Klick muss den Fokus setzen, nicht nur treffen")

    def test_claude_md_names_the_mac_gallery(self):
        text = (ROOT / "CLAUDE.md").read_text()
        for name in ("Mac Gallery (macOS)", "MacGallery", "mac-gallery-"):
            self.assertTrue(name in text, f"CLAUDE.md nennt {name} nicht")


class PickSimulator(unittest.TestCase):
    """#1081: every pick step takes its runtime from scripts/ci_sim_runtime.py, which reads `ImageVersion`.

    The three steps (composite action for iphone and ipad, `ui-smoke-shard`, `stress`) run against a faked
    `xcrun`; the host's own `ImageVersion` never leaks in, so the tests hold on a broken runner image too.
    """

    STEPS = (("action", "iphone"), ("action", "ipad"), (CI, "ui-smoke-shard"), (STRESS, "stress"))

    def pick(self, where, kind, devices, image):
        script = step_named(load(PREPARE_ACTION)["runs"], "Pick a simulator")["run"] if where == "action" \
            else step_named(load(where)["jobs"][kind], "Pick a simulator")["run"]
        with tempfile.TemporaryDirectory() as tmp:
            fakes = Path(tmp)
            (fakes / "devices.json").write_text(json.dumps({"devices": devices}))
            write_exe(fakes, "xcrun", """
if [ "$*" = "simctl list devices available -j" ]; then cat "$FAKES/devices.json"
elif [ "$*" = "simctl list devices available" ]; then cat "$FAKES/devices.json"
elif [ "$1 $2" = "simctl boot" ]; then exit 0
else echo "unexpected xcrun $*" >&2; exit 2; fi
""")
            env_file = fakes / "github_env"
            env_file.touch()
            env = {k: v for k, v in os.environ.items() if k != "ImageVersion"}
            env.update({"PATH": f"{fakes}:{os.environ['PATH']}", "FAKES": str(fakes), "GITHUB_ENV": str(env_file),
                        "DEVICE_KIND": kind if where == "action" else "iphone"})
            if image is not None:
                env["ImageVersion"] = image
            result = subprocess.run(["bash", "-e", "-o", "pipefail", "-c", script],
                                    capture_output=True, text=True, env=env, cwd=ROOT)
            return result, env_file.read_text()

    @staticmethod
    def device(name, udid):
        return {"name": name, "udid": udid, "state": "Shutdown", "isAvailable": True}

    def both_runtimes(self):
        return {
            RUNTIME_26: [self.device("iPhone 17", "OLD-PHONE"), self.device("iPad Pro 13-inch (M5)", "OLD-PAD")],
            RUNTIME_27: [self.device("iPhone 17", "R270-PHONE"), self.device("iPad Pro 13-inch (M5)", "R270-PAD")],
            RUNTIME_27_2: [self.device("iPhone 17", "R272-PHONE"), self.device("iPad Pro 13-inch (M5)", "R272-PAD")],
        }

    @staticmethod
    def expected(where, kind, prefix):
        return f"SIM_UDID={prefix}-{'PAD' if where == 'action' and kind == 'ipad' else 'PHONE'}"

    def label(self, where, kind):
        return f"{where if where == 'action' else where.name}/{kind}"

    def test_broken_image_picks_ios_27_2(self):
        for where, kind in self.STEPS:
            result, env = self.pick(where, kind, self.both_runtimes(), "20261216.0451.1")
            self.assertEqual(result.returncode, 0, self.label(where, kind) + result.stdout + result.stderr)
            self.assertIn(self.expected(where, kind, "R272"), env, self.label(where, kind))
            self.assertIn(f"runtime={RUNTIME_27_2}", result.stdout + result.stderr, self.label(where, kind))

    def test_other_image_picks_ios_27_0(self):
        for image in ("20261123.0387.2", "20270105.0010.1", "", None):
            for where, kind in self.STEPS:
                result, env = self.pick(where, kind, self.both_runtimes(), image)
                tag = f"{self.label(where, kind)} image={image!r}"
                self.assertEqual(result.returncode, 0, tag + result.stdout + result.stderr)
                self.assertIn(self.expected(where, kind, "R270"), env, tag)

    def test_missing_device_under_chosen_runtime_fails(self):
        cases = (
            ("20261216.0451.1", RUNTIME_27_2, {RUNTIME_27: self.both_runtimes()[RUNTIME_27],
                                               RUNTIME_27_2: [self.device("iPhone 16e", "OTHER")]}),
            ("20261123.0387.2", RUNTIME_27, {RUNTIME_27_2: self.both_runtimes()[RUNTIME_27_2],
                                             RUNTIME_27: [self.device("iPhone 16e", "OTHER")]}),
        )
        for image, runtime, devices in cases:
            for where, kind in self.STEPS:
                result, env = self.pick(where, kind, devices, image)
                tag = f"{self.label(where, kind)} image={image}"
                self.assertNotEqual(result.returncode, 0, tag)
                errors = [line for line in (result.stdout + result.stderr).splitlines() if "::error::" in line]
                self.assertTrue(errors, tag)
                self.assertIn(runtime, errors[0], tag + " – the error line must name the chosen runtime")
                self.assertNotIn("SIM_UDID", env, tag)

    def test_no_pick_step_names_a_fixed_runtime(self):
        scripts = {"action": step_named(load(PREPARE_ACTION)["runs"], "Pick a simulator")["run"],
                   "ci": step_named(load(CI)["jobs"]["ui-smoke-shard"], "Pick a simulator")["run"],
                   "stress": step_named(load(STRESS)["jobs"]["stress"], "Pick a simulator")["run"]}
        for name, script in scripts.items():
            self.assertNotIn("SimRuntime.iOS-27", script, name)
            self.assertIn("scripts/ci_sim_runtime.py", script, name)


def load_sim_runtime():
    spec = importlib.util.spec_from_file_location("ci_sim_runtime", SIM_RUNTIME)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class SimRuntimeRule(unittest.TestCase):
    """#1081: iOS 27.2 exactly on the runner images known to break iOS 27.0 simulators, else iOS 27.0."""

    @staticmethod
    def random_versions(rng, broken, n=400):
        versions = []
        for _ in range(n):
            roll = rng.random()
            if roll < 0.3:
                base = rng.choice(broken)
                versions.append(base + rng.choice(["", f".{rng.randint(0, 30)}", str(rng.randint(0, 9))]))
            elif roll < 0.6:
                # near misses: one digit of a broken prefix changed
                base = list(rng.choice(broken))
                i = rng.choice([j for j, c in enumerate(base) if c.isdigit()])
                base[i] = rng.choice([d for d in "0123456789" if d != base[i]])
                versions.append("".join(base) + f".{rng.randint(0, 9)}")
            else:
                versions.append(f"{rng.randint(2025, 2028)}{rng.randint(1, 12):02d}{rng.randint(1, 28):02d}"
                                f".{rng.randint(0, 9999):04d}.{rng.randint(0, 9)}")
        return versions

    def test_rule_holds_for_any_image_version(self):
        module = load_sim_runtime()
        broken = tuple(module.BROKEN_IMAGES)
        self.assertIn("20261216.0451", broken)
        rng = random.Random(1081)
        versions = self.random_versions(rng, broken)
        self.assertGreaterEqual(len(versions), 200)
        hits = 0
        for version in versions:
            want = RUNTIME_27_2 if any(version.startswith(p) for p in broken) else RUNTIME_27
            hits += want == RUNTIME_27_2
            self.assertEqual(module.runtime_for(version), want, version)
        self.assertTrue(0 < hits < len(versions), "the sample must hold both outcomes")

    def test_empty_or_missing_image_is_ios_27_0(self):
        module = load_sim_runtime()
        self.assertEqual(module.runtime_for(None), RUNTIME_27)
        self.assertEqual(module.runtime_for(""), RUNTIME_27)

    def run_script(self, image):
        env = {k: v for k, v in os.environ.items() if k != "ImageVersion"}
        if image is not None:
            env["ImageVersion"] = image
        return subprocess.run(["python3", str(SIM_RUNTIME)], capture_output=True, text=True, env=env, cwd=ROOT)

    def test_script_prints_the_runtime_and_logs_the_image(self):
        for image, runtime in ((None, RUNTIME_27), ("", RUNTIME_27), ("20261123.0387.2", RUNTIME_27),
                               ("20261216.0451.1", RUNTIME_27_2)):
            result = self.run_script(image)
            self.assertEqual(result.returncode, 0, f"{image!r}: {result.stderr}")
            self.assertEqual(result.stdout.strip(), runtime, repr(image))
            self.assertIn(f"image={image or ''} runtime={runtime}", result.stderr, repr(image))

    def test_testflight_doc_names_the_rule(self):
        text = (ROOT / "docs" / "reference" / "testflight.md").read_text()
        for name in ("ci_sim_runtime.py", "BROKEN_IMAGES", "20261216.0451", "iOS 27.2"):
            self.assertIn(name, text, name)


class SpeechStressOnXcode27(unittest.TestCase):
    """Nachtrag 2026-10-06: Befunde aus Lauf 37415827670."""

    def test_stress_runs_skip_the_600_second_diagnostics(self):
        script = step_named(load(STRESS)["jobs"]["stress"], "Run CaptureCancelCrashTests")["run"]
        self.assertIn("test-without-building", script)
        self.assertIn("-collect-test-diagnostics never", script)

    def test_no_server_recognition_dialog_left_to_decline(self):
        # #64: recognition runs on the device only, so the dialog that could swallow the cancel tap
        # is gone, and with it the launch argument that declined it.
        capture = (ROOT / "LooseEnds" / "Speech" / "SpeechCapture.swift").read_text()
        self.assertNotIn("serverConsent", capture)
        self.assertNotIn("requiresOnDeviceRecognition", capture)
        source = (ROOT / "LooseEndsUITests" / "CaptureCancelCrashTests.swift").read_text()
        self.assertNotIn("-speechServerRecognitionAllowed", source)


class Sources(unittest.TestCase):
    def test_no_compiler_switch_left(self):
        result = subprocess.run(["grep", "-rn", "--include=*.swift", "compiler(>=6.4)",
                                 str(ROOT / "Shared"), str(ROOT / "LooseEnds"), str(ROOT / "Measurement")],
                                capture_output=True, text=True)
        self.assertEqual(result.stdout, "")

    def test_claude_md_describes_the_new_ci(self):
        text = (ROOT / "CLAUDE.md").read_text()
        self.assertIn("xcode-27", text.split("## Ship")[0])
        self.assertNotIn("lowers the deployment", text)
        self.assertIn("docs/reference/testflight.md", text.split("## Ship")[0])


if __name__ == "__main__":
    unittest.main(verbosity=2)
