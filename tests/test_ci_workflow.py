import pathlib
import re
import unittest

REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent
CI_WORKFLOW = REPO_ROOT / ".github" / "workflows" / "ci.yml"


def _extract_job_block(workflow_text: str, job_id: str) -> str:
    lines = workflow_text.splitlines()
    start_idx = None
    header = f"  {job_id}:"
    for idx, line in enumerate(lines):
        if line == header:
            start_idx = idx
            break
    if start_idx is None:
        raise AssertionError(f"Job '{job_id}' not found in {CI_WORKFLOW}")

    end_idx = len(lines)
    for idx in range(start_idx + 1, len(lines)):
        line = lines[idx]
        if re.match(r"^  [a-zA-Z0-9_-]+:\s*$", line):
            end_idx = idx
            break
    return "\n".join(lines[start_idx:end_idx])


class TestCiWorkflow(unittest.TestCase):
    def setUp(self) -> None:
        self.workflow_text = CI_WORKFLOW.read_text(encoding="utf-8")

    def test_godot_export_check_is_gated_on_verify_and_python_tools(self) -> None:
        job = _extract_job_block(self.workflow_text, "godot-export-check")
        self.assertRegex(
            job,
            r"(?m)^\s{4}needs:\s*\[\s*godot-verify\s*,\s*python-tools\s*\]\s*$",
        )

    def test_godot_export_check_keeps_read_only_contents_permission(self) -> None:
        job = _extract_job_block(self.workflow_text, "godot-export-check")
        self.assertRegex(job, r"(?m)^\s{4}permissions:\n\s{6}contents:\s*read\s*$")
        self.assertNotRegex(job, r"(?m)^\s{6}[a-z-]+:\s*write\s*$")

    def test_godot_export_check_packages_and_uploads_pinned_artifact(self) -> None:
        job = _extract_job_block(self.workflow_text, "godot-export-check")
        self.assertIn("TheSlaughterOut.exe", job)
        self.assertIn("TheSlaughterOut.pck", job)
        self.assertIn("SHA256SUMS.txt", job)
        self.assertIn("sha256sum -c SHA256SUMS.txt", job)
        self.assertIn(
            "uses: actions/upload-artifact@ea165f8d65b6e75b540449e92b4886f43607fa02",
            job,
        )
        self.assertIn("if-no-files-found: error", job)
        self.assertRegex(job, r"(?m)^\s{10}retention-days:\s*.+$")

    def test_update_changelog_and_notify_still_requires_all_ci_jobs(self) -> None:
        job = _extract_job_block(self.workflow_text, "update-changelog-and-notify")
        for required_job in ("godot-verify", "godot-export-check", "python-tools"):
            self.assertIn(f"- {required_job}", job)

    def test_ci_workflow_does_not_create_tags_or_releases(self) -> None:
        self.assertNotIn("gh release", self.workflow_text)
        self.assertNotIn("git tag", self.workflow_text)


if __name__ == "__main__":
    unittest.main()
