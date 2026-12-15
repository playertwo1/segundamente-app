#!/usr/bin/env python3
"""Compare Flutter test output and fail only on newly introduced failures."""

from __future__ import annotations

import argparse
from collections import Counter
from dataclasses import asdict, dataclass
import json
from pathlib import Path
import re
import sys


FAILURE_RE = re.compile(r"❌\s+(?P<label>.*?)\s+\(failed\)")
DART_TEST_PATH_RE = re.compile(r"(test/[^\s:]+\.dart)")


@dataclass(frozen=True)
class TestFailure:
    label: str

    @property
    def normalized_label(self) -> str:
        label = self.label
        marker = "/test/"
        if marker in label:
            idx = label.index(marker)
            prefix_end = label.rfind(" ", 0, idx)
            if prefix_end == -1:
                return label[idx + 1 :]
            prefix = label[: prefix_end + 1]
            return f"{prefix}{label[idx + 1 :]}"
        if label.startswith("test/"):
            return label
        return label

    @property
    def path(self) -> str | None:
        normalized = self.normalized_label
        match = DART_TEST_PATH_RE.search(normalized)
        if match:
            return match.group(1)
        marker = ".dart:"
        if marker not in normalized:
            return None
        return normalized.split(marker, 1)[0] + ".dart"


def parse_json_failures(text: str) -> list[TestFailure]:
    suites: dict[int, str] = {}
    tests: dict[int, tuple[int | None, str]] = {}
    error_test_ids: list[int] = []
    seen_error_ids: set[int] = set()
    done_test_ids: set[int] = set()
    failed_test_ids: list[int] = []
    seen_failed_ids: set[int] = set()

    for line in text.splitlines():
        stripped = line.strip()
        if not stripped or not stripped.startswith("{"):
            continue
        try:
            event = json.loads(stripped)
        except json.JSONDecodeError:
            continue
        if not isinstance(event, dict):
            continue

        event_type = event.get("type")
        if event_type == "suite":
            suite = event.get("suite")
            if isinstance(suite, dict) and isinstance(suite.get("id"), int):
                path = suite.get("path")
                if isinstance(path, str) and path:
                    suites[suite["id"]] = path
        elif event_type == "testStart":
            test = event.get("test")
            if isinstance(test, dict) and isinstance(test.get("id"), int):
                suite_id = test.get("suiteID")
                name = str(test.get("name") or f"test #{test['id']}")
                tests[test["id"]] = (
                    suite_id if isinstance(suite_id, int) else None,
                    name,
                )
        elif event_type == "error":
            test_id = event.get("testID")
            if isinstance(test_id, int) and test_id not in seen_error_ids:
                seen_error_ids.add(test_id)
                error_test_ids.append(test_id)
        elif event_type == "testDone":
            test_id = event.get("testID")
            if not isinstance(test_id, int):
                continue
            done_test_ids.add(test_id)
            if event.get("skipped"):
                continue
            if event.get("result") in {"failure", "error"} and test_id not in seen_failed_ids:
                seen_failed_ids.add(test_id)
                failed_test_ids.append(test_id)

    for test_id in error_test_ids:
        if test_id not in done_test_ids and test_id not in seen_failed_ids:
            seen_failed_ids.add(test_id)
            failed_test_ids.append(test_id)

    failures: list[TestFailure] = []
    for test_id in failed_test_ids:
        suite_id, test_name = tests.get(test_id, (None, f"test #{test_id}"))
        suite_path = suites.get(suite_id) if suite_id is not None else None
        if suite_path and suite_path not in test_name:
            label = f"{suite_path}: {test_name}"
        else:
            label = test_name
        failures.append(TestFailure(label=label))
    return failures


def parse_failures(text: str) -> list[TestFailure]:
    json_failures = parse_json_failures(text)
    if json_failures:
        return json_failures
    failures: list[TestFailure] = []
    for line in text.splitlines():
        match = FAILURE_RE.search(line)
        if match:
            failures.append(TestFailure(label=match.group("label")))
    return failures


def load_failures(*, text_path: Path, json_path: Path | None) -> list[TestFailure]:
    if json_path is not None and json_path.exists():
        json_text = json_path.read_text(encoding="utf-8", errors="replace")
        json_failures = parse_json_failures(json_text)
        if json_failures:
            return json_failures
    return parse_failures(read_report(text_path))


def newly_introduced_failures(
    base_failures: list[TestFailure],
    head_failures: list[TestFailure],
) -> list[TestFailure]:
    base_counts = Counter(failure.normalized_label for failure in base_failures)
    new_failures: list[TestFailure] = []
    for failure in head_failures:
        key = failure.normalized_label
        if base_counts[key] > 0:
            base_counts[key] -= 1
        else:
            new_failures.append(failure)
    return new_failures


def unexplained_exit_reasons(
    *,
    base_count: int,
    head_count: int,
    new_count: int,
    base_exit_code: int | None,
    head_exit_code: int | None,
) -> list[str]:
    reasons: list[str] = []
    if base_exit_code is not None and base_exit_code != 0 and base_count == 0:
        reasons.append(
            f"Base flutter test exited with code {base_exit_code} "
            "but produced no parseable test failures."
        )
    if head_exit_code is not None and head_exit_code != 0 and head_count == 0:
        reasons.append(
            f"PR flutter test exited with code {head_exit_code} "
            "but produced no parseable test failures."
        )
    elif (
        base_exit_code == 0
        and head_exit_code is not None
        and head_exit_code != 0
        and new_count == 0
    ):
        reasons.append(
            f"PR flutter test exited with code {head_exit_code} while base exited 0, "
            "with no newly parsed test failures."
        )
    return reasons


def github_annotation(failure: TestFailure) -> str:
    path = failure.path
    if path:
        return f"::error file={path},title=New Flutter test failure::{failure.normalized_label}"
    return f"::error title=New Flutter test failure::{failure.normalized_label}"


def github_failure_annotation(reason: str) -> str:
    return f"::error title=Flutter test baseline failure::{reason}"


def markdown_summary(
    *,
    base_count: int,
    head_count: int,
    new_failures: list[TestFailure],
    base_exit_code: int | None = None,
    head_exit_code: int | None = None,
    failure_reasons: list[str] | None = None,
) -> str:
    reasons = failure_reasons or []
    lines = [
        "## Flutter Test Baseline",
        "",
        f"- Base failures: `{base_count}`",
        f"- PR failures: `{head_count}`",
        f"- New failures: `{len(new_failures)}`",
    ]
    if base_exit_code is not None:
        lines.append(f"- Base exit code: `{base_exit_code}`")
    if head_exit_code is not None:
        lines.append(f"- PR exit code: `{head_exit_code}`")
    if reasons:
        lines.extend(["", "### Unexplained Test Failure"])
        for reason in reasons:
            lines.append(f"- {reason}")
    if new_failures:
        lines.extend(["", "### New Test Failures"])
        for failure in new_failures[:50]:
            lines.append(f"- `{failure.normalized_label}`")
        if len(new_failures) > 50:
            lines.append(f"- ...and {len(new_failures) - 50} more.")
    elif not reasons:
        lines.extend(["", "No new Flutter test failures introduced by this PR."])
    return "\n".join(lines) + "\n"


def read_report(path: Path) -> str:
    if not path.exists():
        raise FileNotFoundError(f"Flutter test output not found: {path}")
    return path.read_text(encoding="utf-8", errors="replace")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Compare Flutter test failures.")
    parser.add_argument("--base", required=True, type=Path)
    parser.add_argument("--head", required=True, type=Path)
    parser.add_argument("--base-json", type=Path, default=None)
    parser.add_argument("--head-json", type=Path, default=None)
    parser.add_argument("--base-exit-code", type=int, default=None)
    parser.add_argument("--head-exit-code", type=int, default=None)
    parser.add_argument("--summary", type=Path)
    parser.add_argument("--markdown-output", type=Path)
    parser.add_argument("--json-output", type=Path)
    args = parser.parse_args(argv)

    base_failures = load_failures(text_path=args.base, json_path=args.base_json)
    head_failures = load_failures(text_path=args.head, json_path=args.head_json)
    new_failures = newly_introduced_failures(base_failures, head_failures)
    failure_reasons = unexplained_exit_reasons(
        base_count=len(base_failures),
        head_count=len(head_failures),
        new_count=len(new_failures),
        base_exit_code=args.base_exit_code,
        head_exit_code=args.head_exit_code,
    )

    summary = markdown_summary(
        base_count=len(base_failures),
        head_count=len(head_failures),
        new_failures=new_failures,
        base_exit_code=args.base_exit_code,
        head_exit_code=args.head_exit_code,
        failure_reasons=failure_reasons,
    )
    print(summary)
    if args.summary:
        with args.summary.open("a", encoding="utf-8") as handle:
            handle.write(summary)
    if args.markdown_output:
        args.markdown_output.parent.mkdir(parents=True, exist_ok=True)
        args.markdown_output.write_text(summary, encoding="utf-8")
    if args.json_output:
        args.json_output.parent.mkdir(parents=True, exist_ok=True)
        args.json_output.write_text(
            json.dumps(
                {
                    "schema_version": 1,
                    "base_count": len(base_failures),
                    "head_count": len(head_failures),
                    "new_count": len(new_failures),
                    "base_exit_code": args.base_exit_code,
                    "head_exit_code": args.head_exit_code,
                    "failure_reasons": failure_reasons,
                    "new_failures": [asdict(failure) for failure in new_failures],
                },
                ensure_ascii=False,
                indent=2,
                sort_keys=True,
            )
            + "\n",
            encoding="utf-8",
        )

    if new_failures or failure_reasons:
        for reason in failure_reasons:
            print(github_failure_annotation(reason))
        for failure in new_failures[:50]:
            print(github_annotation(failure))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
