"""The shared Flutter engine must exist before a restored Activity attaches to it.

After Android kills the process, super.onCreate restores the Flutter fragment,
which looks the engine up in an empty cache and crashes the app. The real
restore needs a device (`am kill`, then reopen), so CI guards the call order.
"""

import unittest
from pathlib import Path

KOTLIN = Path(__file__).resolve().parents[1] / "android/app/src/main/kotlin/com"
HOSTS = (
    KOTLIN / "weshop/memex/MainActivity.kt",
    KOTLIN / "memexlab/memex/FloatingChatActivity.kt",
)


class SharedFlutterEngineOrderTest(unittest.TestCase):
    def test_engine_is_created_before_super_on_create(self):
        for host in HOSTS:
            with self.subTest(host=host.name):
                source = host.read_text(encoding="utf-8")
                on_create = source[source.index("override fun onCreate(") :]
                restore = on_create.index("super.onCreate(savedInstanceState)")
                self.assertIn("SharedFlutterEngine.ensure(this)", on_create[:restore])


if __name__ == "__main__":
    unittest.main()
