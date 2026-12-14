from contextlib import redirect_stdout
import io
import json
from pathlib import Path
import tempfile
import unittest

from scripts.compare_flutter_test_failures import (
    main,
    newly_introduced_failures,
    parse_failures,
    parse_json_failures,
)


BASE_OUTPUT = """
✅ /repo/test/a_test.dart: suite passing test
##[group]❌ /repo/test/live_agent_eval_test.dart: Live Agent Evaluation companion + comment agent live run with env config (failed)
OPENAI_BASE_URL / OPENAI_API_KEY not set in test process env
##[endgroup]
"""


class CompareFlutterTestFailuresTest(unittest.TestCase):
    def test_parse_failures_extracts_failed_test_label(self):
        failures = parse_failures(BASE_OUTPUT)

        self.assertEqual(len(failures), 1)
        self.assertEqual(
            failures[0].normalized_label,
            "test/live_agent_eval_test.dart: Live Agent Evaluation companion + comment agent live run with env config",
        )

    def test_same_failure_under_different_workspace_path_is_not_new(self):
        head_output = BASE_OUTPUT.replace("/repo/test/", "/home/runner/work/memex/memex/test/")

        new_failures = newly_introduced_failures(
            parse_failures(BASE_OUTPUT),
            parse_failures(head_output),
        )

        self.assertEqual(new_failures, [])

    def test_additional_failure_is_new(self):
        head_output = BASE_OUTPUT + (
            "##[group]❌ /repo/test/new_test.dart: new failing test (failed)\n"
            "##[endgroup]\n"
        )

        new_failures = newly_introduced_failures(
            parse_failures(BASE_OUTPUT),
            parse_failures(head_output),
        )

        self.assertEqual(len(new_failures), 1)
        self.assertEqual(
            new_failures[0].normalized_label,
            "test/new_test.dart: new failing test",
        )

    def test_parse_json_failures_handles_test_and_load_compile_errors(self):
        events = "\n".join(
            [
                json.dumps({"type": "suite", "suite": {"id": 0, "path": "/repo/test/broken_test.dart"}}),
                json.dumps(
                    {
                        "type": "testStart",
                        "test": {"id": 1, "name": "loading /repo/test/broken_test.dart", "suiteID": 0},
                    }
                ),
                json.dumps(
                    {
                        "type": "error",
                        "testID": 1,
                        "error": "Failed to load: compilation error",
                        "isFailure": False,
                    }
                ),
                json.dumps({"type": "testDone", "testID": 1, "result": "error", "hidden": True, "skipped": False}),
                json.dumps({"type": "suite", "suite": {"id": 2, "path": "/repo/test/widget_test.dart"}}),
                json.dumps({"type": "testStart", "test": {"id": 3, "name": "renders home", "suiteID": 2}}),
                json.dumps({"type": "testDone", "testID": 3, "result": "failure", "hidden": False, "skipped": False}),
                json.dumps({"type": "testStart", "test": {"id": 4, "name": "skipped test", "suiteID": 2}}),
                json.dumps({"type": "testDone", "testID": 4, "result": "failure", "hidden": False, "skipped": True}),
            ]
        )

        failures = parse_json_failures(events)

        self.assertEqual(len(failures), 2)
        self.assertEqual(failures[0].normalized_label, "loading test/broken_test.dart")
        self.assertEqual(failures[0].path, "test/broken_test.dart")
        self.assertEqual(failures[1].normalized_label, "test/widget_test.dart: renders home")
        self.assertEqual(failures[1].path, "test/widget_test.dart")

    def test_parse_json_failures_captures_error_without_test_done(self):
        events = "\n".join(
            [
                json.dumps({"type": "suite", "suite": {"id": 0, "path": "/repo/test/crash_test.dart"}}),
                json.dumps({"type": "testStart", "test": {"id": 5, "name": "crashes mid-test", "suiteID": 0}}),
                json.dumps({"type": "error", "testID": 5, "error": "Fatal isolate crash"}),
            ]
        )

        failures = parse_json_failures(events)

        self.assertEqual(len(failures), 1)
        self.assertEqual(failures[0].normalized_label, "test/crash_test.dart: crashes mid-test")

    def test_main_fails_closed_on_head_crash_with_empty_output(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            base_txt = root / "base.txt"
            head_txt = root / "head.txt"
            base_json = root / "base.json"
            head_json = root / "head.json"
            md_out = root / "flutter-test.md"
            json_out = root / "flutter-test.json"
            base_txt.write_text("", encoding="utf-8")
            head_txt.write_text("Compiler crashed before tests started\n", encoding="utf-8")
            base_json.write_text("", encoding="utf-8")
            head_json.write_text("", encoding="utf-8")

            stdout = io.StringIO()
            with redirect_stdout(stdout):
                exit_code = main(
                    [
                        "--base",
                        str(base_txt),
                        "--head",
                        str(head_txt),
                        "--base-json",
                        str(base_json),
                        "--head-json",
                        str(head_json),
                        "--base-exit-code",
                        "0",
                        "--head-exit-code",
                        "1",
                        "--markdown-output",
                        str(md_out),
                        "--json-output",
                        str(json_out),
                    ]
                )

            self.assertEqual(exit_code, 1)
            self.assertIn("::error title=Flutter test baseline failure::", stdout.getvalue())
            data = json.loads(json_out.read_text(encoding="utf-8"))
            self.assertEqual(data["base_exit_code"], 0)
            self.assertEqual(data["head_exit_code"], 1)
            self.assertEqual(len(data["failure_reasons"]), 1)
            md = md_out.read_text(encoding="utf-8")
            self.assertIn("Unexplained Test Failure", md)
            self.assertIn("PR exit code: `1`", md)

    def test_main_fails_closed_on_base_crash_with_empty_output(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            base_txt = root / "base.txt"
            head_txt = root / "head.txt"
            base_txt.write_text("Runner crashed\n", encoding="utf-8")
            head_txt.write_text("", encoding="utf-8")

            stdout = io.StringIO()
            with redirect_stdout(stdout):
                exit_code = main(
                    [
                        "--base",
                        str(base_txt),
                        "--head",
                        str(head_txt),
                        "--base-exit-code",
                        "1",
                        "--head-exit-code",
                        "0",
                    ]
                )

            self.assertEqual(exit_code, 1)
            self.assertIn("Base flutter test exited with code 1", stdout.getvalue())

    def test_main_fails_on_new_json_load_error_with_annotation(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            base_txt = root / "base.txt"
            head_txt = root / "head.txt"
            base_json = root / "base.json"
            head_json = root / "head.json"
            base_txt.write_text("", encoding="utf-8")
            head_txt.write_text("", encoding="utf-8")
            base_json.write_text(json.dumps({"type": "done", "success": True}) + "\n", encoding="utf-8")
            head_json.write_text(
                "\n".join(
                    [
                        json.dumps({"type": "suite", "suite": {"id": 0, "path": "/work/memex/test/compile_test.dart"}}),
                        json.dumps(
                            {
                                "type": "testStart",
                                "test": {"id": 1, "name": "loading /work/memex/test/compile_test.dart", "suiteID": 0},
                            }
                        ),
                        json.dumps({"type": "testDone", "testID": 1, "result": "error", "hidden": True}),
                    ]
                )
                + "\n",
                encoding="utf-8",
            )

            stdout = io.StringIO()
            with redirect_stdout(stdout):
                exit_code = main(
                    [
                        "--base",
                        str(base_txt),
                        "--head",
                        str(head_txt),
                        "--base-json",
                        str(base_json),
                        "--head-json",
                        str(head_json),
                        "--base-exit-code",
                        "0",
                        "--head-exit-code",
                        "1",
                    ]
                )

            self.assertEqual(exit_code, 1)
            self.assertIn(
                "::error file=test/compile_test.dart,title=New Flutter test failure::loading test/compile_test.dart",
                stdout.getvalue(),
            )

    def test_main_passes_when_matching_baseline_failures_explain_nonzero_exits(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            base_txt = root / "base.txt"
            head_txt = root / "head.txt"
            json_out = root / "flutter-test.json"
            base_txt.write_text(BASE_OUTPUT, encoding="utf-8")
            head_txt.write_text(
                BASE_OUTPUT.replace("/repo/test/", "/home/runner/work/memex/memex/test/"),
                encoding="utf-8",
            )

            stdout = io.StringIO()
            with redirect_stdout(stdout):
                exit_code = main(
                    [
                        "--base",
                        str(base_txt),
                        "--head",
                        str(head_txt),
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
