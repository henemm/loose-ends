"""#1022 AC-5: the UI smoke parts collect the app's `Calendar` log and upload it with the test results,
so the next failed calendar sync names EventKit's domain and code."""
import unittest
from pathlib import Path

import yaml

CI = Path(__file__).resolve().parent.parent / ".github" / "workflows" / "ci.yml"


def steps(job: str) -> dict:
    jobs = yaml.safe_load(CI.read_text())["jobs"]
    return {step.get("name"): step for step in jobs[job]["steps"]}


class CalendarLog(unittest.TestCase):
    def test_diagnosis_collects_the_calendar_category(self):
        run = steps("ui-smoke-shard")["Diagnose UI query timeouts (#228)"]["run"]
        self.assertIn('category == "Calendar"', run)
        self.assertIn("calendar.log", run)

    def test_upload_carries_calendar_log(self):
        upload = steps("ui-smoke-shard")["Upload UI test results"]
        self.assertIn("calendar.log", upload["with"]["path"].split())


if __name__ == "__main__":
    unittest.main()
