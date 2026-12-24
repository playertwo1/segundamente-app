#!/usr/bin/env python3
"""Build a Discord webhook payload for a pull request merged into main.

Triggered from `push` events on `main` (avoiding `pull_request_target`). Looks
up merged pull requests associated with the pushed commit via the GitHub REST
API, enriches the selected PR to retrieve `merged_by`, and writes
`discord-payload.json` plus step outputs and summary. Direct pushes without an
associated merged PR are skipped cleanly.
"""

from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import sys
from typing import Any
import urllib.error
import urllib.request


API_VERSION = "2022-11-28"


class GitHubApiError(RuntimeError):
    def __init__(self, *, method: str, path: str, status: int, body: str) -> None:
        self.method = method
        self.path = path
        self.status = status
        self.body = body.strip()
        super().__init__(self.__str__())

    def __str__(self) -> str:
        details = f": {self.body}" if self.body else ""
        return f"GitHub API {self.method} {self.path} failed with HTTP {self.status}{details}"


class GitHubClient:
    def __init__(self, *, repo: str, token: str) -> None:
        self.repo = repo
        self.token = token

    def _headers(self) -> dict[str, str]:
        return {
            "Accept": "application/vnd.github+json",
            "Authorization": f"Bearer {self.token}",
            "X-GitHub-Api-Version": API_VERSION,
            "User-Agent": "segundamente-discord-pr-merged",
        }

    def request_json(self, method: str, path: str) -> Any:
        url = path if path.startswith("https://") else f"https://api.github.com/repos/{self.repo}{path}"
        request = urllib.request.Request(url, headers=self._headers(), method=method)
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                raw = response.read()
        except urllib.error.HTTPError as exc:
            error_body = exc.read().decode("utf-8", errors="replace")
            raise GitHubApiError(
                method=method,
                path=path,
                status=exc.code,
                body=error_body,
            ) from exc
        if not raw:
            return None
        return json.loads(raw.decode("utf-8"))

    def commit_pulls(self, sha: str) -> list[dict[str, Any]]:
        data = self.request_json("GET", f"/commits/{sha}/pulls")
        return data if isinstance(data, list) else []

    def pull_request(self, pr_number: int) -> dict[str, Any]:
        data = self.request_json("GET", f"/pulls/{pr_number}")
        return data if isinstance(data, dict) else {}


def trim(value: str, limit: int) -> str:
    value = value.strip()
    if len(value) <= limit:
        return value
    return value[: limit - 3].rstrip() + "..."


def branch_from_ref(ref: str | None) -> str | None:
    if not ref:
        return None
    prefix = "refs/heads/"
    if ref.startswith(prefix):
        return ref[len(prefix) :]
    return ref


def select_merged_pr(
    pulls: list[dict[str, Any]],
    *,
    sha: str,
    target_branch: str | None = None,
) -> dict[str, Any] | None:
    merged = [pr for pr in pulls if isinstance(pr, dict) and pr.get("merged_at")]
    if not merged:
        return None

    if target_branch:
        same_base = [pr for pr in merged if (pr.get("base") or {}).get("ref") == target_branch]
        if same_base:
            merged = same_base

    exact_merge = [pr for pr in merged if pr.get("merge_commit_sha") == sha]
    if exact_merge:
        merged = exact_merge

    return sorted(merged, key=lambda pr: str(pr.get("merged_at") or ""), reverse=True)[0]


def build_discord_payload(
    *,
    repo: str,
    pr: dict[str, Any],
    fallback_sha: str,
    fallback_merged_by: str = "unknown",
) -> tuple[dict[str, Any], dict[str, str]]:
    author = (pr.get("user") or {}).get("login") or "unknown"
    merged_by = (pr.get("merged_by") or {}).get("login") or fallback_merged_by or "unknown"
    merge_sha = pr.get("merge_commit_sha") or fallback_sha or "unknown"
    base_ref = (pr.get("base") or {}).get("ref") or "unknown"
    head_ref = (pr.get("head") or {}).get("ref") or "unknown"
    raw_body = pr.get("body") or ""
    body = trim(raw_body, 1000)

    embed: dict[str, Any] = {
        "title": trim(f"#{pr['number']} {pr.get('title') or 'Pull request merged'}", 256),
        "url": pr.get("html_url"),
        "color": 5763719,
        "description": body or "No PR description.",
        "fields": [
            {"name": "Repository", "value": repo, "inline": True},
            {"name": "Author", "value": author, "inline": True},
            {"name": "Merged by", "value": merged_by, "inline": True},
            {"name": "Base", "value": base_ref, "inline": True},
            {"name": "Head", "value": head_ref, "inline": True},
            {"name": "Merge commit", "value": merge_sha[:12], "inline": True},
        ],
        "footer": {"text": "GitHub pull request merged"},
    }
    if pr.get("merged_at"):
        embed["timestamp"] = pr["merged_at"]

    payload = {
        "username": "GitHub PR Bot",
        "content": f"Pull request merged in {repo}",
        "embeds": [embed],
    }
    meta = {
        "repo": repo,
        "pr_number": str(pr["number"]),
        "title": pr.get("title") or "",
        "html_url": pr.get("html_url") or "",
        "author": author,
        "merged_by": merged_by,
        "base_ref": base_ref,
        "head_ref": head_ref,
        "merge_sha": merge_sha,
        "merged_at": pr.get("merged_at") or "unknown",
        "raw_body_len": str(len(raw_body)),
        "description_len": str(len(body or "No PR description.")),
    }
    return payload, meta


def write_github_output(path: str | None, values: dict[str, str]) -> None:
    if not path:
        return
    with Path(path).open("a", encoding="utf-8") as out:
        for key, value in values.items():
            out.write(f"{key}={value}\n")


def append_step_summary(path: str | None, content: str) -> None:
    if not path:
        return
    with Path(path).open("a", encoding="utf-8") as out:
        out.write(content)


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Build Discord payload for merged PR on push.")
    parser.add_argument("--repo", default=os.environ.get("GITHUB_REPOSITORY", ""))
    parser.add_argument("--sha", default=os.environ.get("GITHUB_SHA", ""))
    parser.add_argument("--ref", default=os.environ.get("GITHUB_REF", ""))
    parser.add_argument("--event-path", default=os.environ.get("GITHUB_EVENT_PATH", ""))
    parser.add_argument("--output", default="discord-payload.json")
    parser.add_argument("--github-output", default=os.environ.get("GITHUB_OUTPUT", ""))
    parser.add_argument("--step-summary", default=os.environ.get("GITHUB_STEP_SUMMARY", ""))
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    token = os.environ.get("GITHUB_TOKEN")
    if not token:
        print("GITHUB_TOKEN is required.", file=sys.stderr)
        return 1

    event: dict[str, Any] = {}
    if args.event_path and Path(args.event_path).is_file():
        event = json.loads(Path(args.event_path).read_text(encoding="utf-8"))

    repo = args.repo or (event.get("repository") or {}).get("full_name") or ""
    sha = args.sha or event.get("after") or ""
    ref = args.ref or event.get("ref") or ""
    target_branch = branch_from_ref(ref)
    pusher_name = (event.get("pusher") or {}).get("name") or "unknown"

    if not repo or not sha:
        print("Repository and commit SHA are required.", file=sys.stderr)
        return 1

    client = GitHubClient(repo=repo, token=token)
    pulls = client.commit_pulls(sha)
    pr = select_merged_pr(pulls, sha=sha, target_branch=target_branch)
    if pr is None:
        write_github_output(args.github_output, {"should_notify": "false"})
        print(f"No merged pull request associated with commit {sha} on {ref or 'unknown'}; skipping Discord notification.")
        append_step_summary(
            args.step_summary,
            "# Discord PR Merge Notification\n\n"
            f"- Repository: `{repo}`\n"
            f"- Commit: `{sha}`\n"
            "- Result: skipped (no merged pull request associated with this push).\n",
        )
        return 0

    pr_number = pr.get("number")
    if pr_number is not None and not (pr.get("merged_by") or {}).get("login"):
        try:
            full_pr = client.pull_request(int(pr_number))
            if full_pr:
                pr = full_pr
        except (GitHubApiError, urllib.error.URLError) as exc:
            print(f"::warning::Could not fetch full details for PR #{pr_number}: {exc}")

    payload, meta = build_discord_payload(
        repo=repo,
        pr=pr,
        fallback_sha=sha,
        fallback_merged_by=pusher_name,
    )
    payload_json = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
    Path(args.output).write_text(payload_json, encoding="utf-8")
    payload_bytes = len(payload_json.encode("utf-8"))

    write_github_output(args.github_output, {"should_notify": "true"})

    print("::group::Discord notification context")
    print(f"Event name: {os.environ.get('GITHUB_EVENT_NAME', 'unknown')}")
    print(f"Repository: {meta['repo']}")
    print(f"PR number: {meta['pr_number']}")
    print(f"PR title: {meta['title']}")
    print(f"PR URL: {meta['html_url']}")
    print(f"Author: {meta['author']}")
    print(f"Merged by: {meta['merged_by']}")
    print(f"Base ref: {meta['base_ref']}")
    print(f"Head ref: {meta['head_ref']}")
    print(f"Merge commit: {meta['merge_sha']}")
    print(f"Merged at: {meta['merged_at']}")
    print(f"Original PR body length: {meta['raw_body_len']}")
    print(f"Discord embed description length: {meta['description_len']}")
    print(f"Discord payload bytes: {payload_bytes}")
    print("::endgroup::")

    append_step_summary(
        args.step_summary,
        "# Discord PR Merge Notification\n\n"
        f"- Repository: `{meta['repo']}`\n"
        f"- Pull request: [#{meta['pr_number']} {meta['title']}]({meta['html_url']})\n"
        f"- Author: `{meta['author']}`\n"
        f"- Merged by: `{meta['merged_by']}`\n"
        f"- Base ref: `{meta['base_ref']}`\n"
        f"- Head ref: `{meta['head_ref']}`\n"
        f"- Merge commit: `{meta['merge_sha']}`\n"
        f"- Payload bytes: `{payload_bytes}`\n",
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
