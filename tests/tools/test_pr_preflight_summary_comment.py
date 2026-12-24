from io import BytesIO, StringIO
import unittest
from unittest import mock
import urllib.error

from scripts.pr_preflight_summary_comment import (
    GitHubApiError,
    GitHubClient,
    TARGETS,
    TargetResult,
    build_comment,
    find_matching_result,
    main,
    trigger_context,
)


class PreflightSummaryCommentTest(unittest.TestCase):
    def test_request_json_preserves_github_error_body(self):
        response = BytesIO(b'{"message":"Resource not accessible by integration"}')
        error = urllib.error.HTTPError(
            "https://api.github.com/repos/memex-lab/memex/issues/120/comments",
            403,
            "Forbidden",
            {},
            response,
        )
        client = GitHubClient(repo="memex-lab/memex", token="token")

        with mock.patch("urllib.request.urlopen", side_effect=error):
            with self.assertRaises(GitHubApiError) as context:
                client.request_json("POST", "/issues/120/comments", data={"body": "x"})

        self.assertEqual(context.exception.status, 403)
        self.assertIn("Resource not accessible by integration", str(context.exception))
        self.assertIn("POST /issues/120/comments", str(context.exception))

    def test_build_comment_includes_one_sentence_details(self):
        context = {
            "pr_number": 120,
            "head_sha": "abc123",
        }
        policy = TargetResult(
            target=TARGETS[0],
            run={"id": 1, "html_url": "https://example.com/policy", "conclusion": "success"},
            context=context,
            files={
                "preflight.json": """
                {
                  "decision": "low_risk",
                  "findings": []
                }
                """,
                "preflight.md": "policy details",
            },
        )
        flutter = TargetResult(
            target=TARGETS[1],
            run={"id": 2, "html_url": "https://example.com/flutter", "conclusion": "success"},
            context=context,
            files={
                "flutter-quality.json": """
                {
                  "overall": "passed",
                  "analyzer": {"status": "passed"},
                  "tests": {"status": "passed"}
                }
                """,
                "flutter-analyze.json": '{"new_count": 0}',
                "flutter-test.json": '{"new_count": 0}',
                "flutter-quality.md": "flutter details",
            },
        )

        comment = build_comment(policy=policy, flutter=flutter)

        self.assertIn("Policy preflight：`低风险`。未命中打回或高风险规则。", comment)
        self.assertIn("Flutter quality：`通过`。Analyzer 和 test baseline 均未发现新增问题。", comment)
        self.assertIn("Policy preflight: `LOW RISK`. No blocking or high-risk policy signal was found.", comment)
        self.assertIn("Flutter quality: `PASS`. Analyzer and test baselines found no newly introduced issue.", comment)

    def test_trigger_context_skips_transient_artifact_download_error(self):
        class Client:
            def artifact_files(self, *, run_id, artifact_name):  # noqa: ANN001
                raise GitHubApiError(
                    method="GET",
                    path=f"/actions/runs/{run_id}/artifacts",
                    status=502,
                    body="bad gateway",
                )

        with mock.patch("sys.stdout", new_callable=StringIO) as stdout:
            context = trigger_context(Client(), trigger_run_id=123)

        self.assertIsNone(context)
        self.assertIn("::warning::", stdout.getvalue())

    def test_trigger_context_continues_after_one_artifact_download_error(self):
        class Client:
            def artifact_files(self, *, run_id, artifact_name):  # noqa: ANN001
                if artifact_name == TARGETS[0].artifact_name:
                    raise GitHubApiError(
                        method="GET",
                        path=f"/actions/runs/{run_id}/artifacts",
                        status=502,
                        body="bad gateway",
                    )
                return {
                    "preflight-context.json": """
                    {
                      "pr_number": 120,
                      "head_sha": "abc123"
                    }
                    """
                }

        with mock.patch("sys.stdout", new_callable=StringIO) as stdout:
            context = trigger_context(Client(), trigger_run_id=123)

        self.assertEqual(context["pr_number"], 120)
        self.assertEqual(context["head_sha"], "abc123")
        self.assertIn("::warning::", stdout.getvalue())

    def test_find_matching_result_skips_github_api_error_and_continues(self):
        class Client:
            def workflow_runs(self, target):  # noqa: ANN001
                return [
                    {"id": 10, "status": "completed", "html_url": "https://example.com/10"},
                    {"id": 11, "status": "completed", "html_url": "https://example.com/11"},
                ]

            def artifact_files(self, *, run_id, artifact_name):  # noqa: ANN001
                if run_id == 10:
                    raise GitHubApiError(
                        method="GET",
                        path=f"/actions/runs/{run_id}/artifacts",
                        status=502,
                        body="bad gateway",
                    )
                return {
                    "preflight-context.json": '{"pr_number": 120, "head_sha": "abc123"}'
                }

        with mock.patch("sys.stdout", new_callable=StringIO) as stdout:
            result = find_matching_result(
                Client(),
                target=TARGETS[0],
                pr_number=120,
                head_sha="abc123",
            )

        self.assertIsNotNone(result)
        self.assertEqual(result.run["id"], 11)
        self.assertIn("::warning::", stdout.getvalue())

    def test_artifact_files_raises_github_api_error_on_http_502(self):
        client = GitHubClient(repo="memex-lab/memex", token="token")

        def fail_urlopen(*args, **kwargs):  # noqa: ANN002, ANN003
            raise urllib.error.HTTPError(
                "https://api.github.com/repos/memex-lab/memex/actions/runs/123/artifacts?per_page=100",
                502,
                "Bad Gateway",
                {},
                BytesIO(b"bad gateway"),
            )

        with mock.patch("urllib.request.urlopen", side_effect=fail_urlopen):
            with self.assertRaises(GitHubApiError) as context:
                client.artifact_files(run_id=123, artifact_name=TARGETS[0].artifact_name)

        self.assertEqual(context.exception.status, 502)

    def test_trigger_context_and_find_matching_result_handle_http_502_from_github_client(self):
        client = GitHubClient(repo="memex-lab/memex", token="token")

        def fail_urlopen(*args, **kwargs):  # noqa: ANN002, ANN003
            raise urllib.error.HTTPError(
                "https://api.github.com/repos/memex-lab/memex/actions/runs/123/artifacts?per_page=100",
                502,
                "Bad Gateway",
                {},
                BytesIO(b"bad gateway"),
            )

        with mock.patch("urllib.request.urlopen", side_effect=fail_urlopen):
            with mock.patch("sys.stdout", new_callable=StringIO) as stdout:
                context = trigger_context(client, trigger_run_id=123)
        self.assertIsNone(context)
        self.assertIn("::warning::", stdout.getvalue())

        with mock.patch.object(
            client,
            "workflow_runs",
            return_value=[{"id": 123, "status": "completed", "html_url": "https://example.com/123"}],
        ):
            with mock.patch("urllib.request.urlopen", side_effect=fail_urlopen):
                with mock.patch("sys.stdout", new_callable=StringIO) as stdout:
                    result = find_matching_result(
                        client,
                        target=TARGETS[0],
                        pr_number=120,
                        head_sha="abc123",
                    )
        self.assertIsNone(result)
        self.assertIn("::warning::", stdout.getvalue())

    def test_main_returns_one_and_emits_error_on_upsert_comment_github_api_error(self):
        context = {"pr_number": 120, "head_sha": "abc123"}
        policy = TargetResult(
            target=TARGETS[0],
            run={"id": 1, "html_url": "https://example.com/policy", "conclusion": "success"},
            context=context,
            files={"preflight.json": '{"decision": "low_risk", "findings": []}', "preflight.md": "ok"},
        )
        flutter = TargetResult(
            target=TARGETS[1],
            run={"id": 2, "html_url": "https://example.com/flutter", "conclusion": "success"},
            context=context,
            files={
                "flutter-quality.json": '{"overall": "passed"}',
                "flutter-analyze.json": '{"new_count": 0}',
                "flutter-test.json": '{"new_count": 0}',
                "flutter-quality.md": "ok",
            },
        )

        with (
            mock.patch.dict("os.environ", {"GITHUB_TOKEN": "token"}, clear=False),
            mock.patch("scripts.pr_preflight_summary_comment.trigger_context", return_value=context),
            mock.patch("scripts.pr_preflight_summary_comment.current_pr_head", return_value="abc123"),
            mock.patch(
                "scripts.pr_preflight_summary_comment.find_matching_result",
                side_effect=[policy, flutter],
            ),
            mock.patch.object(
                GitHubClient,
                "upsert_comment",
                side_effect=GitHubApiError(
                    method="POST",
                    path="/issues/120/comments",
                    status=403,
                    body="Resource not accessible by integration",
                ),
            ),
            mock.patch("sys.stdout", new_callable=StringIO) as stdout,
        ):
            exit_code = main(["--repo", "memex-lab/memex", "--trigger-run-id", "123"])

        self.assertEqual(exit_code, 1)
        self.assertIn("::error::Could not update combined preflight comment for PR #120.", stdout.getvalue())

    def test_main_returns_one_and_emits_error_on_upsert_comment_url_error(self):
        context = {"pr_number": 120, "head_sha": "abc123"}
        policy = TargetResult(
            target=TARGETS[0],
            run={"id": 1, "html_url": "https://example.com/policy", "conclusion": "success"},
            context=context,
            files={"preflight.json": '{"decision": "low_risk", "findings": []}', "preflight.md": "ok"},
        )
        flutter = TargetResult(
            target=TARGETS[1],
            run={"id": 2, "html_url": "https://example.com/flutter", "conclusion": "success"},
            context=context,
            files={
                "flutter-quality.json": '{"overall": "passed"}',
                "flutter-analyze.json": '{"new_count": 0}',
                "flutter-test.json": '{"new_count": 0}',
                "flutter-quality.md": "ok",
            },
        )

        with (
            mock.patch.dict("os.environ", {"GITHUB_TOKEN": "token"}, clear=False),
            mock.patch("scripts.pr_preflight_summary_comment.trigger_context", return_value=context),
            mock.patch("scripts.pr_preflight_summary_comment.current_pr_head", return_value="abc123"),
            mock.patch(
                "scripts.pr_preflight_summary_comment.find_matching_result",
                side_effect=[policy, flutter],
            ),
            mock.patch.object(
                GitHubClient,
                "upsert_comment",
                side_effect=urllib.error.URLError("connection timed out"),
            ),
            mock.patch("sys.stdout", new_callable=StringIO) as stdout,
        ):
            exit_code = main(["--repo", "memex-lab/memex", "--trigger-run-id", "123"])

        self.assertEqual(exit_code, 1)
        self.assertIn("::error::Could not update combined preflight comment for PR #120.", stdout.getvalue())


    def test_policy_target_queries_pull_request_runs(self):
        policy_target = TARGETS[0]
        self.assertEqual(policy_target.workflow_file, "pr-policy-preflight.yml")
        self.assertEqual(policy_target.workflow_name, "PR Policy Preflight")
        self.assertEqual(policy_target.artifact_name, "pr-policy-preflight")
        self.assertEqual(policy_target.event, "pull_request")

        client = GitHubClient(repo="playertwo1/segundamente-app", token="token")
        with mock.patch.object(
            client,
            "request_json",
            return_value={"workflow_runs": [{"id": 99, "status": "completed"}]},
        ) as request_json:
            runs = client.workflow_runs(policy_target)

        self.assertEqual(len(runs), 1)
        request_json.assert_called_once_with(
            "GET",
            "/actions/workflows/pr-policy-preflight.yml/runs",
            query={"event": "pull_request", "per_page": 30, "page": 1},
        )


if __name__ == "__main__":
    unittest.main()
