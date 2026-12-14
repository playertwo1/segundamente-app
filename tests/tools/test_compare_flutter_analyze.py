from contextlib import redirect_stdout
import io
import json
from pathlib import Path
import tempfile
import unittest

from scripts.compare_flutter_analyze import (
    main,
    newly_introduced_issues,
    parse_report,
)


BASE_REPORT = """
   info • Use 'const' with the constructor to improve performance • lib/a.dart:10:3 • prefer_const_constructors
warning • Unused import: 'dart:async' • test/a_test.dart:1:8 • unused_import
"""


class CompareFlutterAnalyzeTest(unittest.TestCase):
    def test_parse_report_extracts_analyzer_issues(self):
        issues = parse_report(BASE_REPORT)

        self.assertEqual(len(issues), 2)
        self.assertEqual(issues[0].severity, "info")
        self.assertEqual(issues[0].path, "lib/a.dart")
        self.assertEqual(issues[0].line, 10)
        self.assertEqual(issues[0].code, "prefer_const_constructors")

    def test_moved_existing_issue_is_not_new(self):
        head_report = """
   info • Use 'const' with the constructor to improve performance • lib/a.dart:99:3 • prefer_const_constructors
warning • Unused import: 'dart:async' • test/a_test.dart:1:8 • unused_import
"""

        new_issues = newly_introduced_issues(
            parse_report(BASE_REPORT),
            parse_report(head_report),
        )

        self.assertEqual(new_issues, [])

    def test_additional_copy_of_existing_issue_is_new(self):
        head_report = BASE_REPORT + (
            "   info • Use 'const' with the constructor to improve performance • "
            "lib/a.dart:20:3 • prefer_const_constructors\n"
        )

        new_issues = newly_introduced_issues(
            parse_report(BASE_REPORT),
            parse_report(head_report),
        )

        self.assertEqual(len(new_issues), 1)
        self.assertEqual(new_issues[0].line, 20)

    def test_main_fails_closed_on_head_crash_with_unparsed_output(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            base = root / "base.txt"
            head = root / "head.txt"
            md_out = root / "analyze.md"
            json_out = root / "analyze.json"
            base.write_text("", encoding="utf-8")
            head.write_text("Unhandled exception:\nBad state: analyzer crashed\n", encoding="utf-8")

            stdout = io.StringIO()
            with redirect_stdout(stdout):
                exit_code = main(
                    [
                        "--base",
                        str(base),
                        "--head",
                        str(head),
                        "--base-exit-code",
                        "0",
                        "--head-exit-code",
                        "255",
                        "--markdown-output",
                        str(md_out),
                        "--json-output",
                        str(json_out),
                    ]
                )

            self.assertEqual(exit_code, 1)
            self.assertIn("::error title=Flutter analyzer baseline failure::", stdout.getvalue())
            data = json.loads(json_out.read_text(encoding="utf-8"))
            self.assertEqual(data["base_exit_code"], 0)
            self.assertEqual(data["head_exit_code"], 255)
            self.assertEqual(len(data["failure_reasons"]), 1)
            md = md_out.read_text(encoding="utf-8")
            self.assertIn("Unexplained Analyzer Failure", md)
            self.assertIn("PR exit code: `255`", md)

    def test_main_fails_closed_on_base_crash_with_no_parsed_issues(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            base = root / "base.txt"
            head = root / "head.txt"
            base.write_text("Fatal analyzer error\n", encoding="utf-8")
            head.write_text("", encoding="utf-8")

            stdout = io.StringIO()
            with redirect_stdout(stdout):
                exit_code = main(
                    [
                        "--base",
                        str(base),
                        "--head",
                        str(head),
                        "--base-exit-code",
                        "2",
                        "--head-exit-code",
                        "0",
                    ]
                )

            self.assertEqual(exit_code, 1)
            self.assertIn("Base flutter analyze exited with code 2", stdout.getvalue())

    def test_main_fails_closed_when_head_exits_nonzero_while_base_exits_zero(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            base = root / "base.txt"
            head = root / "head.txt"
            base.write_text(BASE_REPORT, encoding="utf-8")
            head.write_text(BASE_REPORT, encoding="utf-8")

            stdout = io.StringIO()
            with redirect_stdout(stdout):
                exit_code = main(
                    [
                        "--base",
                        str(base),
                        "--head",
                        str(head),
                        "--base-exit-code",
                        "0",
                        "--head-exit-code",
                        "1",
                    ]
                )

            self.assertEqual(exit_code, 1)
            self.assertIn("while base exited 0", stdout.getvalue())

    def test_main_passes_when_matching_baseline_issues_explain_nonzero_exits(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            base = root / "base.txt"
            head = root / "head.txt"
            json_out = root / "analyze.json"
            base.write_text(BASE_REPORT, encoding="utf-8")
            head.write_text(BASE_REPORT, encoding="utf-8")

            stdout = io.StringIO()
            with redirect_stdout(stdout):
                exit_code = main(
                    [
                        "--base",
                        str(base),
                        "--head",
                        str(head),
                        "--base-exit-code",
                        "1",
                        "--head-exit-code",
                        "1",
                        "--json-output",
                        str(json_out),
                    ]
                )

            self.assertEqual(exit_code, 0)
            data = json.loads(json_out.read_text(encoding="utf-8"))
            self.assertEqual(data["failure_reasons"], [])
            self.assertEqual(data["new_count"], 0)


if __name__ == "__main__":
    unittest.main()
