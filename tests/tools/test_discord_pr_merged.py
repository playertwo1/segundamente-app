from io import StringIO
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock

from scripts.discord_pr_merged import (
    GitHubApiError,
    GitHubClient,
    build_discord_payload,
    main,
    select_merged_pr,
)


class DiscordPrMergedTest(unittest.TestCase):
    def test_select_merged_pr_prefers_target_branch_and_merge_commit_sha(self):
        pulls = [
            {
                "number": 10,
                "merged_at": None,
                "merge_commit_sha": "abc1234567890",
                "base": {"ref": "main"},
            },
            {
                "number": 11,
                "merged_at": "2026-12-22T09:00:00Z",
                "merge_commit_sha": "other0000000",
                "base": {"ref": "develop"},
            },
            {
                "number": 12,
                "merged_at": "2026-12-22T10:00:00Z",
                "merge_commit_sha": "abc1234567890",
                "base": {"ref": "main"},
            },
        ]

        selected = select_merged_pr(pulls, sha="abc1234567890", target_branch="main")
        self.assertIsNotNone(selected)
        self.assertEqual(selected["number"], 12)

    def test_select_merged_pr_returns_none_for_unmerged_or_empty(self):
        self.assertIsNone(select_merged_pr([], sha="abc123", target_branch="main"))
        self.assertIsNone(
            select_merged_pr(
                [{"number": 10, "merged_at": None, "base": {"ref": "main"}}],
                sha="abc123",
                target_branch="main",
            )
        )

    def test_build_discord_payload_formats_embed_and_trims_long_body(self):
        pr = {
            "number": 42,
            "title": "Fix workflows",
            "html_url": "https://github.com/playertwo1/segundamente-app/pull/42",
            "body": "x" * 1200,
            "user": {"login": "alice"},
            "merged_by": {"login": "bob"},
            "base": {"ref": "main"},
            "head": {"ref": "fix/workflows"},
            "merge_commit_sha": "abcdef1234567890",
            "merged_at": "2026-12-22T12:00:00Z",
        }

        payload, meta = build_discord_payload(
            repo="playertwo1/segundamente-app",
            pr=pr,
            fallback_sha="abcdef1234567890",
        )

        embed = payload["embeds"][0]
        self.assertEqual(embed["title"], "#42 Fix workflows")
        self.assertEqual(len(embed["description"]), 1000)
        self.assertTrue(embed["description"].endswith("..."))
        self.assertEqual(embed["timestamp"], "2026-12-22T12:00:00Z")
        fields = {field["name"]: field["value"] for field in embed["fields"]}
        self.assertEqual(fields["Repository"], "playertwo1/segundamente-app")
        self.assertEqual(fields["Author"], "alice")
        self.assertEqual(fields["Merged by"], "bob")
        self.assertEqual(fields["Base"], "main")
        self.assertEqual(fields["Head"], "fix/workflows")
        self.assertEqual(fields["Merge commit"], "abcdef123456")
        self.assertEqual(meta["pr_number"], "42")

    def test_main_builds_payload_and_enriches_merged_by(self):
        with tempfile.TemporaryDirectory() as tmpdir:
            tmp = Path(tmpdir)
            event_path = tmp / "event.json"
            output_path = tmp / "discord-payload.json"
            github_output = tmp / "github_output.txt"
            step_summary = tmp / "step_summary.md"

            event_path.write_text(
                json.dumps(
                    {
                        "ref": "refs/heads/main",
                        "after": "abcdef1234567890",
                        "repository": {"full_name": "playertwo1/segundamente-app"},
                        "pusher": {"name": "pusher-user"},
                    }
                ),
                encoding="utf-8",
            )

            commit_pr = {
                "number": 77,
                "title": "Move workflows off pull_request_target",
                "html_url": "https://github.com/playertwo1/segundamente-app/pull/77",
                "body": "Switches triggers.",
                "user": {"login": "alice"},
                "base": {"ref": "main"},
                "head": {"ref": "fix/triggers"},
                "merge_commit_sha": "abcdef1234567890",
                "merged_at": "2026-12-22T12:34:56Z",
            }
            full_pr = dict(commit_pr, merged_by={"login": "maintainer"})

            with (
                mock.patch.dict("os.environ", {"GITHUB_TOKEN": "token", "GITHUB_EVENT_NAME": "push"}, clear=False),
                mock.patch.object(GitHubClient, "commit_pulls", return_value=[commit_pr]),
                mock.patch.object(GitHubClient, "pull_request", return_value=full_pr),
                mock.patch("sys.stdout", new_callable=StringIO),
            ):
                code = main(
                    [
                        "--event-path",
                        str(event_path),
                        "--output",
                        str(output_path),
                        "--github-output",
                        str(github_output),
                        "--step-summary",
                        str(step_summary),
                    ]
                )

            self.assertEqual(code, 0)
            self.assertEqual(github_output.read_text(encoding="utf-8").strip(), "should_notify=true")
            payload = json.loads(output_path.read_text(encoding="utf-8"))
            fields = {f["name"]: f["value"] for f in payload["embeds"][0]["fields"]}
            self.assertEqual(fields["Merged by"], "maintainer")
            self.assertIn("#77 Move workflows off pull_request_target", step_summary.read_text(encoding="utf-8"))

    def test_main_skips_cleanly_when_no_merged_pr_associated(self):
        with tempfile.TemporaryDirectory() as tmpdir:
            tmp = Path(tmpdir)
            event_path = tmp / "event.json"
            output_path = tmp / "discord-payload.json"
            github_output = tmp / "github_output.txt"
            step_summary = tmp / "step_summary.md"

            event_path.write_text(
                json.dumps(
                    {
                        "ref": "refs/heads/main",
                        "after": "1111111111111111",
                        "repository": {"full_name": "playertwo1/segundamente-app"},
                    }
                ),
                encoding="utf-8",
            )

            with (
                mock.patch.dict("os.environ", {"GITHUB_TOKEN": "token"}, clear=False),
                mock.patch.object(GitHubClient, "commit_pulls", return_value=[]),
                mock.patch("sys.stdout", new_callable=StringIO) as stdout,
            ):
                code = main(
                    [
                        "--event-path",
                        str(event_path),
                        "--output",
                        str(output_path),
                        "--github-output",
                        str(github_output),
                        "--step-summary",
                        str(step_summary),
                    ]
                )

            self.assertEqual(code, 0)
            self.assertFalse(output_path.exists())
            self.assertEqual(github_output.read_text(encoding="utf-8").strip(), "should_notify=false")
            self.assertIn("skipping Discord notification", stdout.getvalue())
            self.assertIn("skipped", step_summary.read_text(encoding="utf-8"))

    def test_main_falls_back_to_pusher_when_full_pr_fetch_fails(self):
        with tempfile.TemporaryDirectory() as tmpdir:
            tmp = Path(tmpdir)
            event_path = tmp / "event.json"
            output_path = tmp / "discord-payload.json"
            github_output = tmp / "github_output.txt"

            event_path.write_text(
                json.dumps(
                    {
                        "ref": "refs/heads/main",
                        "after": "abcdef1234567890",
                        "repository": {"full_name": "playertwo1/segundamente-app"},
                        "pusher": {"name": "pusher-user"},
                    }
                ),
                encoding="utf-8",
            )

            commit_pr = {
                "number": 78,
                "title": "Fallback test",
                "html_url": "https://github.com/playertwo1/segundamente-app/pull/78",
                "body": "",
                "user": {"login": "alice"},
                "base": {"ref": "main"},
                "head": {"ref": "fix/fallback"},
                "merge_commit_sha": "abcdef1234567890",
                "merged_at": "2026-12-22T12:34:56Z",
            }

            with (
                mock.patch.dict("os.environ", {"GITHUB_TOKEN": "token"}, clear=False),
                mock.patch.object(GitHubClient, "commit_pulls", return_value=[commit_pr]),
                mock.patch.object(
                    GitHubClient,
                    "pull_request",
                    side_effect=GitHubApiError(method="GET", path="/pulls/78", status=502, body="bad gateway"),
                ),
                mock.patch("sys.stdout", new_callable=StringIO) as stdout,
            ):
                code = main(
                    [
                        "--event-path",
                        str(event_path),
                        "--output",
                        str(output_path),
                        "--github-output",
                        str(github_output),
                    ]
                )

            self.assertEqual(code, 0)
            payload = json.loads(output_path.read_text(encoding="utf-8"))
            fields = {f["name"]: f["value"] for f in payload["embeds"][0]["fields"]}
            self.assertEqual(fields["Merged by"], "pusher-user")
            self.assertEqual(payload["embeds"][0]["description"], "No PR description.")
            self.assertIn("::warning::", stdout.getvalue())

    def test_main_requires_github_token(self):
        with (
            mock.patch.dict("os.environ", {}, clear=True),
            mock.patch("sys.stderr", new_callable=StringIO) as stderr,
        ):
            code = main(["--repo", "playertwo1/segundamente-app", "--sha", "abc123"])
        self.assertEqual(code, 1)
        self.assertIn("GITHUB_TOKEN is required", stderr.getvalue())


if __name__ == "__main__":
    unittest.main()
