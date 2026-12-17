#!/usr/bin/env python3

import tempfile
import unittest
from pathlib import Path

from check_hardcoded_colors import (
    LEGACY_COLOR_ALLOWLIST,
    find_hardcoded_colors,
    scan_ui_directory,
)


class CheckHardcodedColorsTest(unittest.TestCase):
    def test_ignores_transparent_and_comments(self):
        source = """
        // Colors.red and Color(0xFF123456) in line comment
        /*
         * Colors.blue and Color(0xFFFFFFFF) in block comment
         */
        final a = Colors.transparent;
        final b = AppColors.primary;
        """
        self.assertEqual(find_hardcoded_colors(source), [])

    def test_detects_material_and_hex_colors_with_line_numbers(self):
        source = (
            "final ok = AppColors.textPrimary;\n"
            "final bad1 = Colors.red;\n"
            "final bad2 = Colors.blue.shade700;\n"
            "final bad3 = const Color(0xFFF7F8FC);\n"
        )
        hits = find_hardcoded_colors(source)
        self.assertEqual(
            [(h.line, h.literal) for h in hits],
            [
                (2, "Colors.red"),
                (3, "Colors.blue"),
                (4, "Color(0xFFF7F8FC)"),
            ],
        )

    def test_allows_themes_directory_and_blocks_new_regressions(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            theme_file = root / "lib/ui/core/themes/app_colors.dart"
            theme_file.parent.mkdir(parents=True)
            theme_file.write_text(
                "const c = Color(0xFF000000);\n", encoding="utf-8"
            )

            settings_file = root / "lib/ui/settings/widgets/demo_page.dart"
            settings_file.parent.mkdir(parents=True)
            settings_file.write_text(
                "const c = AppColors.primary;\n", encoding="utf-8"
            )

            legacy_file = root / "lib/ui/chat/widgets/legacy.dart"
            legacy_file.parent.mkdir(parents=True)
            legacy_file.write_text(
                "const c = Colors.white;\n", encoding="utf-8"
            )

            allowlist = {"lib/ui/chat/widgets/legacy.dart": 1}
            _, violations = scan_ui_directory(root, allowlist)
            self.assertEqual(violations, [])

            # Adding a new hardcoded color in settings fails.
            settings_file.write_text(
                "const c = Colors.red;\n", encoding="utf-8"
            )
            _, violations = scan_ui_directory(root, allowlist)
            self.assertEqual(len(violations), 1)
            self.assertIn("lib/ui/settings/widgets/demo_page.dart", violations[0])

            # Increasing hardcoded colors in an allowlisted legacy file fails.
            settings_file.write_text(
                "const c = AppColors.primary;\n", encoding="utf-8"
            )
            legacy_file.write_text(
                "const a = Colors.white;\nconst b = Colors.black;\n",
                encoding="utf-8",
            )
            _, violations = scan_ui_directory(root, allowlist)
            self.assertEqual(len(violations), 1)
            self.assertIn("lib/ui/chat/widgets/legacy.dart", violations[0])

    def test_allowlist_contains_no_settings_files(self):
        settings_entries = [
            path
            for path in LEGACY_COLOR_ALLOWLIST
            if path.startswith("lib/ui/settings/")
        ]
        self.assertEqual(settings_entries, [])
        self.assertEqual(len(LEGACY_COLOR_ALLOWLIST), 49)


if __name__ == "__main__":
    unittest.main()
