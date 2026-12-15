from contextlib import redirect_stdout
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock

from scripts.pr_policy_check import (
    ChangedFile,
    DECISION_HIGH_RISK,
    DECISION_LOW_RISK,
    DECISION_REJECT,
    build_parser,
    evaluate_policy,
    main,
    result_to_dict,
    result_to_markdown,
)


def run_policy(changed_files, diff=""):
    return evaluate_policy(
        base_ref="origin/main",
        head_ref="HEAD",
        head_sha="abc123",
        merge_base="base123",
        changed_files=changed_files,
        diff=diff,
        diff_truncated=False,
        diff_bytes=len(diff.encode()),
    )


class PolicyPreflightTest(unittest.TestCase):
    def test_default_diff_budget_is_near_one_megabyte(self):
        args = build_parser().parse_args([])

        self.assertEqual(args.max_diff_bytes, 1_000_000)

    def test_secret_file_rejects(self):
        result = run_policy([ChangedFile(status="A", path="android/key.properties")])

        self.assertEqual(result.decision, DECISION_REJECT)
        self.assertFalse(result.compliant)
        self.assertTrue(result.findings[0].message_zh)

    def test_generated_file_without_source_rejects(self):
        result = run_policy([ChangedFile(status="M", path="lib/db/app_database.g.dart")])

        self.assertEqual(result.decision, DECISION_REJECT)

    def test_generated_file_with_source_is_low_risk(self):
        result = run_policy(
            [
                ChangedFile(status="M", path="lib/db/app_database.dart"),
                ChangedFile(status="M", path="lib/db/app_database.g.dart"),
            ]
        )

        self.assertEqual(result.decision, DECISION_LOW_RISK)
        self.assertTrue(result.compliant)
        self.assertEqual(result.findings, [])

    def test_docs_only_is_low_risk(self):
        result = run_policy([ChangedFile(status="M", path="docs/readme.md", additions=10)])

        self.assertEqual(result.decision, DECISION_LOW_RISK)

    def test_workflow_change_is_high_risk(self):
        result = run_policy([ChangedFile(status="M", path=".github/workflows/build.yml")])

        self.assertEqual(result.decision, DECISION_HIGH_RISK)

    def test_diff_truncation_remains_high_risk(self):
        result = evaluate_policy(
            base_ref="origin/main",
            head_ref="HEAD",
            head_sha="abc123",
            merge_base="base123",
            changed_files=[ChangedFile(status="M", path="lib/main.dart", additions=1)],
            diff="+x",
            diff_truncated=True,
            diff_bytes=1_000_001,
        )

        self.assertEqual(result.decision, DECISION_HIGH_RISK)
        self.assertTrue(any(finding.rule_id == "diff-truncated" for finding in result.findings))

    def test_unsafe_workflow_pattern_rejects(self):
        diff = (
            "diff --git a/.github/workflows/build.yml b/.github/workflows/build.yml\n"
            "+++ b/.github/workflows/build.yml\n"
            "+permissions: write-all\n"
            "+run: curl https://example.com/install.sh | bash\n"
        )
        result = run_policy([ChangedFile(status="M", path=".github/workflows/build.yml")], diff=diff)

        self.assertEqual(result.decision, DECISION_REJECT)

    def test_single_l10n_file_is_left_to_ai_review(self):
        result = run_policy([ChangedFile(status="M", path="lib/l10n/app_en.arb")])

        self.assertEqual(result.decision, DECISION_LOW_RISK)
        self.assertEqual(result.findings, [])

    def test_app_code_path_is_not_high_risk_by_directory(self):
        result = run_policy([ChangedFile(status="M", path="lib/main.dart", additions=4)])

        self.assertEqual(result.decision, DECISION_LOW_RISK)
        self.assertEqual(result.findings, [])

    def test_production_change_without_test_signal_is_left_to_ai_review(self):
        result = run_policy([ChangedFile(status="M", path="lib/ui/example_widget.dart", additions=8)])

        self.assertEqual(result.decision, DECISION_LOW_RISK)
        self.assertEqual(result.findings, [])

    def test_sensitive_keyword_is_left_to_ai_review(self):
        diff = (
            "diff --git a/lib/example.dart b/lib/example.dart\n"
            "+++ b/lib/example.dart\n"
            "+final value = UserStorage.currentUserId;\n"
        )
        result = run_policy([ChangedFile(status="M", path="lib/example.dart", additions=1)], diff=diff)

        self.assertEqual(result.decision, DECISION_LOW_RISK)
        self.assertEqual(result.findings, [])

    def test_outputs_include_bilingual_labels(self):
        result = run_policy([ChangedFile(status="M", path=".github/workflows/build.yml")])
        data = result_to_dict(result)
        markdown = result_to_markdown(result)

        self.assertEqual(data["decision_zh"], "高风险")
        self.assertTrue(data["findings"][0]["message_zh"])
        self.assertIn("## 中文", markdown)
        self.assertIn("### 规则命中", markdown)
        self.assertIn("## English", markdown)
        self.assertIn("### Findings", markdown)
        self.assertNotIn("Risk score", markdown)
        self.assertNotIn("风险分", markdown)

    def test_main_fail_on_reject_allows_low_risk(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            out_json = root / "preflight.json"
            out_md = root / "preflight.md"
            with (
                mock.patch(
                    "scripts.pr_policy_check.collect_changed_files",
                    return_value=("base123", "head456", [ChangedFile(status="M", path="docs/readme.md", additions=2)]),
                ),
                mock.patch("scripts.pr_policy_check.collect_diff", return_value=("", False, 0)),
            ):
                stdout = io.StringIO()
                with redirect_stdout(stdout):
                    exit_code = main(
                        [
                            "--output",
                            str(out_json),
                            "--markdown-output",
                            str(out_md),
                            "--fail-on",
                            "reject",
                        ]
                    )

            self.assertEqual(exit_code, 0)
            self.assertEqual(stdout.getvalue(), "")
            self.assertEqual(json.loads(out_json.read_text(encoding="utf-8"))["decision"], DECISION_LOW_RISK)

    def test_main_fail_on_reject_warns_and_passes_on_high_risk(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            out_json = root / "preflight.json"
            out_md = root / "preflight.md"
            with (
                mock.patch(
                    "scripts.pr_policy_check.collect_changed_files",
                    return_value=(
                        "base123",
                        "head456",
                        [ChangedFile(status="M", path=".github/workflows/ci-main.yml", additions=10)],
                    ),
                ),
                mock.patch("scripts.pr_policy_check.collect_diff", return_value=("", False, 0)),
            ):
                stdout = io.StringIO()
                with redirect_stdout(stdout):
                    exit_code = main(
                        [
                            "--output",
                            str(out_json),
                            "--markdown-output",
                            str(out_md),
                            "--fail-on",
                            "reject",
                        ]
                    )

            self.assertEqual(exit_code, 0)
            self.assertIn("::warning title=PR Policy Preflight::", stdout.getvalue())
            self.assertEqual(json.loads(out_json.read_text(encoding="utf-8"))["decision"], DECISION_HIGH_RISK)

    def test_main_fail_on_reject_blocks_on_reject(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            out_json = root / "preflight.json"
            out_md = root / "preflight.md"
            with (
                mock.patch(
                    "scripts.pr_policy_check.collect_changed_files",
                    return_value=(
                        "base123",
                        "head456",
                        [ChangedFile(status="A", path="android/key.properties", additions=4)],
                    ),
                ),
                mock.patch("scripts.pr_policy_check.collect_diff", return_value=("", False, 0)),
            ):
                stdout = io.StringIO()
                with redirect_stdout(stdout):
                    exit_code = main(
                        [
                            "--output",
                            str(out_json),
                            "--markdown-output",
                            str(out_md),
                            "--fail-on",
                            "reject",
                        ]
                    )

            self.assertEqual(exit_code, 1)
            self.assertIn("::error title=PR Policy Preflight::", stdout.getvalue())
            self.assertEqual(json.loads(out_json.read_text(encoding="utf-8"))["decision"], DECISION_REJECT)
            self.assertIn("Decision: `REJECT`", out_md.read_text(encoding="utf-8"))

    def test_main_fail_on_reject_blocks_and_writes_fallback_on_exception(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            out_json = root / "preflight.json"
            out_md = root / "preflight.md"
            with mock.patch(
                "scripts.pr_policy_check.collect_changed_files",
                side_effect=RuntimeError("fatal: bad revision"),
            ):
                stdout = io.StringIO()
                with redirect_stdout(stdout):
                    exit_code = main(
                        [
                            "--output",
                            str(out_json),
                            "--markdown-output",
                            str(out_md),
                            "--fail-on",
                            "reject",
                        ]
                    )

            self.assertEqual(exit_code, 1)
            self.assertIn("::error title=PR Policy Preflight::", stdout.getvalue())
            data = json.loads(out_json.read_text(encoding="utf-8"))
            self.assertEqual(data["decision"], DECISION_REJECT)
            self.assertEqual(data["findings"][0]["rule_id"], "preflight-error")
            self.assertIn("fatal: bad revision", out_md.read_text(encoding="utf-8"))

    def test_main_default_fail_on_high_risk_exits_two(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            out_json = root / "preflight.json"
            with (
                mock.patch(
                    "scripts.pr_policy_check.collect_changed_files",
                    return_value=(
                        "base123",
                        "head456",
                        [ChangedFile(status="M", path="analysis_options.yaml", additions=1)],
                    ),
                ),
                mock.patch("scripts.pr_policy_check.collect_diff", return_value=("", False, 0)),
            ):
                exit_code = main(["--output", str(out_json)])

            self.assertEqual(exit_code, 2)


if __name__ == "__main__":
    unittest.main()
