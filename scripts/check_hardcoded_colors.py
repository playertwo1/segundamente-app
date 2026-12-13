#!/usr/bin/env python3
"""Fail when new hardcoded colors appear in lib/ui/ outside lib/ui/core/themes/.

Enforces a ratcheting allowlist covering legacy non-settings UI files.
All files under lib/ui/settings/ must have zero hardcoded non-transparent
color literals.
"""

from __future__ import annotations

import re
import sys
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
UI_ROOT = ROOT / "lib" / "ui"
THEMES_PREFIX = "lib/ui/core/themes/"

COMMENT_RE = re.compile(r"//[^\n]*|/\*.*?\*/", re.DOTALL)
COLOR_LITERAL_RE = re.compile(
    r"\bColors\.(?!transparent\b)[a-zA-Z0-9_]+|\bColor\s*\(\s*0x[0-9a-fA-F]+\s*\)"
)

# Ratcheting allowlist of legacy non-settings UI files and their maximum
# permitted count of hardcoded non-transparent color literals.
# Never add lib/ui/settings/ files here; lower counts as files are migrated.
LEGACY_COLOR_ALLOWLIST: dict[str, int] = {
    "lib/ui/app_lock/widgets/app_lock_settings_page.dart": 1,
    "lib/ui/card_attachments/widgets/card_detail_notification_widget.dart": 4,
    "lib/ui/card_attachments/widgets/clarification_request_card.dart": 1,
    "lib/ui/card_attachments/widgets/system_action_card.dart": 1,
    "lib/ui/character/widgets/character_config_screen.dart": 6,
    "lib/ui/character/widgets/persona_avatar_button.dart": 3,
    "lib/ui/character/widgets/persona_chat_screen.dart": 3,
    "lib/ui/character/widgets/persona_daily_message_settings_card.dart": 1,
    "lib/ui/character/widgets/tavern_import_screen.dart": 9,
    "lib/ui/chat/widgets/agent_chat_dialog.dart": 18,
    "lib/ui/chat/widgets/chat_history_screen.dart": 2,
    "lib/ui/chat/widgets/selected_photo_attachment.dart": 5,
    "lib/ui/core/cards/style/timeline_theme.dart": 1,
    "lib/ui/core/cards/templates/classic_card.dart": 5,
    "lib/ui/core/cards/templates/entities/person_card.dart": 1,
    "lib/ui/core/cards/templates/entities/spec_sheet_card.dart": 1,
    "lib/ui/core/cards/templates/quantifiable/metric_card.dart": 5,
    "lib/ui/core/cards/templates/quantifiable/progress_card.dart": 1,
    "lib/ui/core/cards/templates/temporal/duration_card.dart": 3,
    "lib/ui/core/cards/templates/temporal/procedure_card.dart": 2,
    "lib/ui/core/cards/templates/temporal/task_card.dart": 2,
    "lib/ui/core/cards/templates/textual/compact_card.dart": 1,
    "lib/ui/core/cards/templates/textual/insight_summary_card.dart": 1,
    "lib/ui/core/cards/templates/visual/snapshot_card.dart": 3,
    "lib/ui/core/cards/templates/visual/video_card.dart": 5,
    "lib/ui/core/widgets/adaptive_icon.dart": 1,
    "lib/ui/core/widgets/demo_overlay.dart": 8,
    "lib/ui/core/widgets/html_webview_card.dart": 5,
    "lib/ui/core/widgets/local_image.dart": 2,
    "lib/ui/core/widgets/reliable_asset_picker.dart": 4,
    "lib/ui/corrections/widgets/corrections_screen.dart": 1,
    "lib/ui/insight/widgets/insight_cards/gallery_card.dart": 1,
    "lib/ui/insight/widgets/insight_screen.dart": 1,
    "lib/ui/insight/widgets/insight_template_gallery_page.dart": 1,
    "lib/ui/knowledge/widgets/knowledge_directory_page.dart": 1,
    "lib/ui/main_screen/widgets/action_center_sheet.dart": 1,
    "lib/ui/main_screen/widgets/clipboard_preview_card.dart": 3,
    "lib/ui/main_screen/widgets/radial_menu.dart": 4,
    "lib/ui/saved_views/widgets/saved_views_screen.dart": 2,
    "lib/ui/timeline/widgets/comment_chat_bubble.dart": 2,
    "lib/ui/timeline/widgets/location_picker_page.dart": 6,
    "lib/ui/timeline/widgets/timeline/asset_header_gallery.dart": 12,
    "lib/ui/timeline/widgets/timeline_card_detail_screen.dart": 13,
    "lib/ui/timeline/widgets/timeline_model_config_banner.dart": 2,
    "lib/ui/timeline/widgets/timeline_screen.dart": 5,
    "lib/ui/timeline/widgets/timeline_template_gallery_page.dart": 1,
    "lib/ui/todo/widgets/todo_editor_page.dart": 3,
    "lib/ui/todo/widgets/todo_priority_style.dart": 3,
    "lib/ui/topics/widgets/topics_screen.dart": 2,
    "lib/ui/user_setup/widgets/user_setup_screen.dart": 1,
}


@dataclass(frozen=True)
class ColorHit:
    line: int
    literal: str


def strip_dart_comments(source: str) -> str:
    """Replace comments while preserving newline counts for accurate line numbers."""
    return COMMENT_RE.sub(lambda match: "\n" * match.group(0).count("\n"), source)


def find_hardcoded_colors(source: str) -> list[ColorHit]:
    """Return all non-transparent hardcoded color literals in a Dart source string."""
    cleaned = strip_dart_comments(source)
    hits: list[ColorHit] = []
    for line_no, line in enumerate(cleaned.splitlines(), start=1):
        for match in COLOR_LITERAL_RE.finditer(line):
            hits.append(ColorHit(line=line_no, literal=match.group(0)))
    return hits


def scan_ui_directory(
    repo_root: Path,
    allowlist: dict[str, int],
) -> tuple[dict[str, list[ColorHit]], list[str]]:
    """Scan lib/ui/ outside lib/ui/core/themes/ and return hits + violation messages."""
    ui_root = repo_root / "lib" / "ui"
    all_hits: dict[str, list[ColorHit]] = {}
    violations: list[str] = []

    for path in sorted(ui_root.rglob("*.dart")):
        rel = path.relative_to(repo_root).as_posix()
        if rel.startswith(THEMES_PREFIX):
            continue
        hits = find_hardcoded_colors(path.read_text(encoding="utf-8"))
        if hits:
            all_hits[rel] = hits

        max_allowed = allowlist.get(rel, 0)
        if len(hits) > max_allowed:
            preview = ", ".join(f"L{h.line}:{h.literal}" for h in hits[:5])
            suffix = "..." if len(hits) > 5 else ""
            if max_allowed == 0:
                violations.append(
                    f"{rel}: found {len(hits)} hardcoded color(s) "
                    f"(allowed: 0) [{preview}{suffix}]"
                )
            else:
                violations.append(
                    f"{rel}: found {len(hits)} hardcoded color(s), "
                    f"exceeding ratcheting allowlist cap of {max_allowed} "
                    f"[{preview}{suffix}]"
                )

    return all_hits, violations


def main() -> int:
    if not UI_ROOT.exists():
        print(f"missing UI directory: {UI_ROOT}", file=sys.stderr)
        return 1

    all_hits, violations = scan_ui_directory(ROOT, LEGACY_COLOR_ALLOWLIST)
    if violations:
        print(
            "Hardcoded color check failed. Use AppColors / AppTheme tokens from "
            "lib/ui/core/themes/ instead:",
            file=sys.stderr,
        )
        for violation in violations:
            print(f"  - {violation}", file=sys.stderr)
        return 1

    total_legacy = sum(len(hits) for hits in all_hits.values())
    print(
        f"Hardcoded color check OK (0 violations; {len(all_hits)} allowlisted "
        f"legacy non-settings files with {total_legacy} tracked literals)."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
