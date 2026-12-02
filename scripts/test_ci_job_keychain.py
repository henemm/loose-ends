"""Tests für den Job-Schlüsselbund auf dem iMac-Runner (#839 Schnitt 2).

Aufruf: python3 scripts/test_ci_job_keychain.py
`scripts/ci_job_keychain.sh` läuft gegen ein nachgebautes `security` (Umgebungsvariable SECURITY), das Standard,
Suchliste und vorhandene Schlüsselbünde in Dateien führt und jeden Aufruf protokolliert. Ob das echte `security`
und Xcode genauso arbeiten, zeigt nur der echte Lauf (Belege A–D der Spec).
"""
import os
import shlex
import subprocess
import tempfile
import unittest
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "scripts" / "ci_job_keychain.sh"
TESTFLIGHT = ROOT / ".github" / "workflows" / "testflight.yml"
SELF_HOSTED = "runner.environment == 'self-hosted'"
PREPARE = "Prepare the job keychain"
RESTORE = "Restore the keychain"
KEY_STEP = "Store the App Store Connect API key"

# Nachgebautes `security`: Zustand in $FAKE_KC_STATE (default, list, calls.log); Schlüsselbünde sind Dateien.
FAKE_SECURITY = r'''#!/usr/bin/env python3
import os, sys
state = os.environ["FAKE_KC_STATE"]
args = sys.argv[1:]
with open(os.path.join(state, "calls.log"), "a") as f:
    f.write(" ".join(args) + "\n")
def read(name):
    with open(os.path.join(state, name)) as f:
        return f.read().splitlines()
def write(name, lines):
    with open(os.path.join(state, name), "w") as f:
        f.write("".join(l + "\n" for l in lines))
cmd, rest = args[0], args[1:]
if rest[:2] == ["-d", "user"]:
    rest = rest[2:]
if cmd == "default-keychain":
    if rest[:1] == ["-s"]:
        if os.environ.get("FAKE_KC_STUCK_DEFAULT") != "1":
            write("default", rest[1:2])
    else:
        print('    "%s"' % read("default")[0])
elif cmd == "list-keychains":
    if rest[:1] == ["-s"]:
        write("list", rest[1:])
    else:
        for line in read("list"):
            print('    "%s"' % line)
elif cmd == "create-keychain":
    path = rest[-1]
    open(path, "w").close()
elif cmd == "delete-keychain":
    path = rest[-1]
    if os.path.exists(path):
        os.remove(path)
    write("list", [l for l in read("list") if l != path])
elif cmd in ("unlock-keychain", "set-keychain-settings", "show-keychain-info"):
    pass
else:
    sys.stderr.write("fake security: unknown %s\n" % cmd)
    sys.exit(2)
'''


class Box:
    """Ein Spielplatz: HOME mit Anmelde-Schlüsselbund, RUNNER_TEMP, nachgebautes `security`."""

    def __init__(self):
        self.tmp = tempfile.TemporaryDirectory()
        base = Path(self.tmp.name)
        self.home = base / "home"
        self.login = self.home / "Library" / "Keychains" / "login.keychain-db"
        self.login.parent.mkdir(parents=True)
        self.login.write_text("login")
        self.runner_temp = base / "actions-runner-loose-ends" / "_work" / "_temp"
        self.runner_temp.mkdir(parents=True)
        self.state = base / "state"
        self.state.mkdir()
        self.security = base / "bin" / "security"
        self.security.parent.mkdir()
        self.security.write_text(FAKE_SECURITY)
        self.security.chmod(0o755)
        self.set_default(self.login)
        self.set_list([self.login])

    def close(self):
        self.tmp.cleanup()

    def set_default(self, path):
        (self.state / "default").write_text(f"{path}\n")

    def set_list(self, paths):
        (self.state / "list").write_text("".join(f"{p}\n" for p in paths))

    def default(self):
        return (self.state / "default").read_text().strip()

    def list(self):
        return (self.state / "list").read_text().split()

    def calls(self):
        log = self.state / "calls.log"
        return log.read_text().splitlines() if log.exists() else []

    def run(self, command, **extra):
        env = {
            "PATH": os.environ["PATH"],
            "HOME": str(self.home),
            "RUNNER_TEMP": str(self.runner_temp),
            "GITHUB_RUN_ID": "4711",
            "SECURITY": str(self.security),
            "FAKE_KC_STATE": str(self.state),
        }
        env.update(extra)
        return subprocess.run(["bash", str(SCRIPT), command], env=env, capture_output=True, text=True)


def is_job(path):
    return Path(path).name.startswith("le-job-") and str(path).endswith(".keychain-db")


class JobKeychainScriptTests(unittest.TestCase):
    def setUp(self):
        self.box = Box()
        self.addCleanup(self.box.close)

    def test_script_exists(self):
        self.assertTrue(SCRIPT.is_file(), f"{SCRIPT} fehlt")

    def test_heal_resets_job_default_and_drops_job_entries(self):
        stale = self.box.runner_temp / "le-job-1.keychain-db"
        stale.write_text("x")
        foreign = self.box.home / "Library" / "Keychains" / "other.keychain-db"
        self.box.set_default(stale)
        self.box.set_list([stale, self.box.login, foreign])
        result = self.box.run("heal")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.box.default(), str(self.box.login))
        self.assertEqual(self.box.list(), [str(self.box.login), str(foreign)])

    def test_heal_does_nothing_when_default_is_login(self):
        result = self.box.run("heal")
        self.assertEqual(result.returncode, 0, result.stderr)
        writes = [c for c in self.box.calls() if " -s " in f" {c} " or c.startswith(("delete", "create", "unlock"))]
        self.assertEqual(writes, [])

    def test_prepare_sets_job_keychain_first_and_default(self):
        result = self.box.run("prepare")
        self.assertEqual(result.returncode, 0, result.stderr)
        job = self.box.default()
        self.assertTrue(Path(job).name.startswith("le-job-") and job.endswith(".keychain-db"), job)
        self.assertTrue(job.startswith(str(self.box.runner_temp)), job)
        self.assertTrue(Path(job).exists())
        # #1037: im Fenster Archiv bis Export fehlt der Anmelde-Schlüsselbund in der Suchliste.
        self.assertEqual(self.box.list(), [job])
        calls = self.box.calls()
        self.assertTrue(any(c.startswith("unlock-keychain") and c.endswith(job) for c in calls), calls)
        settings = [c for c in calls if c.startswith("set-keychain-settings")]
        self.assertTrue(settings, "set-keychain-settings fehlt")
        for c in settings:
            self.assertNotIn("-t", c.split(), "kein Sperr-Zeitlimit: der Bau dauert länger als jedes Limit")

    def test_prepare_never_touches_login_keychain(self):
        self.box.run("prepare")
        self.box.run("restore")
        for c in self.box.calls():
            if c.startswith(("unlock-keychain", "set-keychain-settings", "delete-keychain", "create-keychain")):
                self.assertFalse(c.endswith(str(self.box.login)), c)
        self.assertEqual(self.box.login.read_text(), "login")

    def test_restore_brings_back_exact_default_and_list(self):
        other = self.box.home / "Library" / "Keychains" / "other.keychain-db"
        self.box.set_list([self.box.login, other])
        self.box.run("prepare")
        job = self.box.default()
        result = self.box.run("restore")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.box.default(), str(self.box.login))
        self.assertEqual(self.box.list(), [str(self.box.login), str(other)])
        self.assertFalse(Path(job).exists(), "Job-Schlüsselbund nicht gelöscht")
        self.assertEqual(list(self.box.runner_temp.glob("le-job-*")), [])

    def test_restore_without_backup_falls_back_to_heal(self):
        stale = self.box.runner_temp / "le-job-9.keychain-db"
        stale.write_text("x")
        self.box.set_default(stale)
        self.box.set_list([stale, self.box.login])
        result = self.box.run("restore")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.box.default(), str(self.box.login))
        self.assertEqual(self.box.list(), [str(self.box.login)])

    def test_restore_fails_only_if_default_is_not_login(self):
        self.box.run("prepare")
        result = self.box.run("restore", FAKE_KC_STUCK_DEFAULT="1")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("::error::", result.stdout + result.stderr)

    def test_no_secret_on_stdout(self):
        result = self.box.run("prepare")
        self.assertEqual(result.returncode, 0, result.stderr)
        create = next(c for c in self.box.calls() if c.startswith("create-keychain"))
        parts = create.split()
        password = parts[parts.index("-p") + 1]
        self.assertGreaterEqual(len(password), 16)
        for line in (result.stdout + result.stderr).splitlines():
            if password in line:
                self.assertTrue(line.startswith("::add-mask::"), line)
        self.assertIn(f"::add-mask::{password}", result.stdout)

    def test_script_ignores_foreign_keychains(self):
        foreign = self.box.runner_temp / "build.keychain-db"
        foreign.write_text("x")
        self.box.set_list([self.box.login, foreign])
        self.box.run("prepare")
        self.box.run("restore")
        self.box.run("heal")
        self.assertTrue(foreign.exists())
        self.assertIn(str(foreign), self.box.list())
        for c in self.box.calls():
            if c.startswith(("delete-keychain", "unlock-keychain", "set-keychain-settings")):
                self.assertFalse(c.endswith(str(foreign)), c)

    # --- #1037: Anmelde-Schlüsselbund im Fenster nicht in der Suchliste ---

    def foreign(self):
        path = self.box.home / "Library" / "Keychains" / "other.keychain-db"
        path.write_text("other")
        return path

    def writes(self):
        return [c for c in self.box.calls() if " -s " in f" {c} " or c.startswith(("delete", "create", "unlock"))]

    def test_prepare_list_excludes_login(self):
        other = self.foreign()
        self.box.set_list([self.box.login, other])
        result = self.box.run("prepare")
        self.assertEqual(result.returncode, 0, result.stderr)
        job = self.box.default()
        self.assertTrue(is_job(job), job)
        self.assertEqual(self.box.list(), [job, str(other)])
        self.assertNotIn(str(self.box.login), self.box.list())

    def test_prepare_backup_keeps_login(self):
        other = self.foreign()
        self.box.set_list([self.box.login, other])
        result = self.box.run("prepare")
        self.assertEqual(result.returncode, 0, result.stderr)
        backup = self.box.runner_temp / "le-keychain-backup-list.txt"
        self.assertEqual(backup.read_text().split(), [str(self.box.login), str(other)])

    def test_heal_restores_login_when_missing(self):
        other = self.foreign()
        self.box.set_list([other])
        result = self.box.run("heal")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.box.list(), [str(other), str(self.box.login)])
        self.assertEqual(self.box.default(), str(self.box.login))

    def test_heal_does_nothing_when_state_is_right(self):
        other = self.foreign()
        self.box.set_list([other, self.box.login])
        result = self.box.run("heal")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.writes(), [])
        self.assertEqual(self.box.list(), [str(other), str(self.box.login)])

    def test_restore_with_backup_brings_back_exact_list(self):
        other = self.foreign()
        self.box.set_list([self.box.login, other])
        self.box.run("prepare")
        job = self.box.default()
        self.assertNotIn(str(self.box.login), self.box.list())
        result = self.box.run("restore")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.box.list(), [str(self.box.login), str(other)])
        self.assertEqual(self.box.default(), str(self.box.login))
        self.assertFalse(Path(job).exists(), "Job-Schlüsselbund nicht gelöscht")

    def test_restore_without_backup_heals(self):
        other = self.foreign()
        stale = self.box.runner_temp / "le-job-9.keychain-db"
        stale.write_text("x")
        self.box.set_default(stale)
        self.box.set_list([stale, other])
        result = self.box.run("restore")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(str(self.box.login), self.box.list())
        self.assertIn(str(other), self.box.list())
        self.assertFalse(any(is_job(p) for p in self.box.list()), self.box.list())
        self.assertEqual(self.box.default(), str(self.box.login))

    def test_unknown_command_fails(self):
        result = self.box.run("bogus")
        self.assertNotEqual(result.returncode, 0)


def load():
    return yaml.safe_load(TESTFLIGHT.read_text())


def names(job):
    return [s.get("name", s.get("uses", "")) for s in job["steps"]]


def step(job, name):
    return next(s for s in job["steps"] if s.get("name") == name)


class WorkflowTests(unittest.TestCase):
    def setUp(self):
        self.jobs = load()["jobs"]

    def test_schema_check_uses_token_option_not_keychain(self):
        text = yaml.safe_dump(self.jobs["schema-check"])
        self.assertNotIn("save-token", text)
        export = step(self.jobs["schema-check"], "Export Production")["run"]
        self.assertIn('--token "$CLOUDKIT_MANAGEMENT_TOKEN"', export)
        self.assertIn("--environment production", export)
        self.assertIn("CLOUDKIT_MANAGEMENT_TOKEN", yaml.safe_dump(step(self.jobs["schema-check"], "Export Production").get("env", {})))
        self.assertNotIn("set -x", text)

    def test_asc_key_lives_under_runner_temp(self):
        raw = TESTFLIGHT.read_text()
        self.assertNotIn("private" + "_keys", raw)
        self.assertNotIn("$HOME/", raw)
        for key in ("upload", "upload-mac"):
            run = step(self.jobs[key], KEY_STEP)["run"]
            self.assertIn("umask 077", run)
            self.assertIn("$RUNNER_TEMP/AuthKey_${ASC_KEY_ID}.p8", run)
            self.assertIn('ASC_KEY_FILE=', run)
            self.assertIn("$GITHUB_ENV", run)
            remove = step(self.jobs[key], "Remove the key")["run"]
            self.assertIn('"$ASC_KEY_FILE"', remove)

    def test_keychain_steps_order_in_upload_jobs(self):
        for key, archive in (("upload", "Archive"), ("upload-mac", "Archive (macOS)")):
            n = names(self.jobs[key])
            order = ["Clear leftover development certificates", PREPARE, archive,
                     "Clear the development certificates of this run", RESTORE, "Remove the key",
                     "Remove the build folder of this run"]
            for name in order:
                self.assertIn(name, n, f"{key}: {name} fehlt")
            positions = [n.index(name) for name in order]
            self.assertEqual(positions, sorted(positions), f"{key}: Reihenfolge {order}")
            self.assertEqual(n.index(PREPARE) + 1, n.index(archive), f"{key}: {PREPARE} direkt vor {archive}")
            self.assertEqual(n[-1], "Remove the build folder of this run")

    def test_keychain_steps_carry_self_hosted_condition(self):
        for key in ("upload", "upload-mac"):
            prepare = step(self.jobs[key], PREPARE)
            restore = step(self.jobs[key], RESTORE)
            self.assertIn(SELF_HOSTED, prepare.get("if", ""))
            self.assertNotIn("always()", prepare.get("if", ""))
            self.assertIn(SELF_HOSTED, restore.get("if", ""))
            self.assertIn("always()", restore.get("if", ""))
            self.assertIn("scripts/ci_job_keychain.sh prepare", prepare["run"])
            self.assertIn("scripts/ci_job_keychain.sh restore", restore["run"])
        self.assertNotIn("ci_job_keychain", yaml.safe_dump(self.jobs["schema-check"]))

    def test_run_blocks_are_valid_bash(self):
        for key in ("schema-check", "upload", "upload-mac"):
            for s in self.jobs[key]["steps"]:
                if "run" in s:
                    r = subprocess.run(["bash", "-n"], input=s["run"], capture_output=True, text=True)
                    self.assertEqual(r.returncode, 0, f"{key}/{s.get('name')}: {r.stderr}")
        r = subprocess.run(["bash", "-n", str(SCRIPT)], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)


class DocTests(unittest.TestCase):
    def test_doc_describes_window_without_login_keychain(self):
        doc = (ROOT / "docs" / "reference" / "testflight.md").read_text()
        self.assertNotIn("Lesen geht weiter", doc)
        self.assertIn("#1037", doc)


if __name__ == "__main__":
    unittest.main()
