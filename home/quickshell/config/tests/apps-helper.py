import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


HELPER = Path(__file__).resolve().parents[2] / "launcher-apps.py"


class CatalogTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.user = self.root / "user/applications"
        self.system = self.root / "system/applications"
        self.cache = self.root / "cache/rofi-freq.tsv"
        for path in [self.user, self.system, self.cache.parent]:
            path.mkdir(parents=True)
        self.profile = self.root / "profiles list"
        self.profile.write_text("work\tWork\n")
        self.program = self.root / "profile program"
        self.program.write_text('#!/bin/sh\n[ "$1" = --list ] && cat "$FIXTURE_PROFILE_LIST"\n')
        self.program.chmod(0o700)
        self.env = {
            **os.environ,
            "XDG_DATA_HOME": str(self.user.parent),
            "XDG_DATA_DIRS": str(self.system.parent),
            "XDG_CACHE_HOME": str(self.cache.parent),
            "FIXTURE_PROFILE_LIST": str(self.profile),
        }

    def desktop(self, directory, name, label, extension=""):
        path = directory / name
        path.write_text(
            "[Desktop Entry]\nType=Application\n"
            f"Name={label}\nExec=ignored\n{extension}"
        )
        return path

    def helper(self, *args, check=True):
        return subprocess.run(
            [sys.executable, str(HELPER), *args], env=self.env,
            capture_output=True, text=True, check=check,
        )

    def rows(self, program=None):
        return json.loads(self.helper("list", str(program or self.program)).stdout)

    def test_visibility_override_and_ranking(self):
        self.desktop(self.system, "hidden.desktop", "Visible System")
        self.desktop(self.user, "hidden.desktop", "Hidden User", "Hidden=true\n")
        self.desktop(self.system, "internal.desktop", "Internal", "NoDisplay=true\n")
        self.desktop(self.system, "b.desktop", "Duplicate")
        self.desktop(self.system, "d.desktop", "Duplicate")
        self.desktop(self.system, "notes.desktop", "System Notes")
        notes = self.desktop(
            self.user, "notes.desktop", "My Notes",
            "Icon=accessories-text-editor\n"
            "[Desktop Action Wrong]\nName=Wrong\nIcon=wrong\n",
        )
        source = self.desktop(self.root, "symlink-target", "Duplicate")
        (self.user / "c.desktop").symlink_to(source)
        (self.system / "no-app.desktop").write_text("[Desktop Entry]\nType=Link\nName=No App\n")
        self.cache.write_text("4\tnotes.desktop\ninvalid\tb.desktop\n2\tchromium-profile:work\n9\tother.desktop\n")
        original = self.cache.read_text()
        rows = self.rows()
        self.assertEqual([row["id"] for row in rows], [
            "notes.desktop", "chromium-profile:work", "b.desktop", "c.desktop", "d.desktop",
        ])
        self.assertEqual(rows[0], {
            "id": "notes.desktop", "label": "My Notes", "icon": "accessories-text-editor",
        })
        self.assertEqual(rows[2]["icon"], "applications-other")
        self.assertEqual(self.cache.read_text(), original)
        self.desktop(self.user, "notes.desktop", "Renamed Notes", "Icon=/tmp/notes Logo.svg\n")
        self.profile.write_text("work\tRenamed Profile\nside\tSide\n")
        rows = self.rows()
        self.assertEqual(rows[0]["label"], "Renamed Notes")
        self.assertEqual(rows[0]["icon"], "/tmp/notes Logo.svg")
        self.assertEqual(rows[1]["label"], "Chromium - Renamed Profile")
        self.assertIn("chromium-profile:side", [row["id"] for row in rows])
        self.assertEqual(self.cache.read_text(), original)
        notes.unlink()
        self.assertEqual(self.rows()[0]["label"], "System Notes")
        (self.system / "notes.desktop").unlink()
        self.assertNotIn("notes.desktop", [row["id"] for row in self.rows()])
        self.assertIn("b.desktop", [row["id"] for row in self.rows(self.root / "missing")])

    def test_profiles_only_and_order_after_bump(self):
        self.profile.write_text("work\tWork\nside\tSide\n")
        self.assertEqual(self.rows()[0]["id"], "chromium-profile:side")
        self.assertFalse(self.cache.exists())
        self.helper("bump", "chromium-profile:work")
        self.assertEqual(self.rows()[0]["id"], "chromium-profile:work")
        self.assertEqual(self.cache.read_text(), "1\tchromium-profile:work\n")

    def test_atomic_updates_preserve_other_counts(self):
        self.cache.write_text("5\tother.desktop\n")
        updates = [
            subprocess.Popen(
                [sys.executable, str(HELPER), "bump", "app.desktop"], env=self.env,
            )
            for _ in range(8)
        ]
        self.assertEqual([update.wait() for update in updates], [0] * len(updates))
        self.assertEqual(self.cache.read_text(), "5\tother.desktop\n8\tapp.desktop\n")
        self.assertEqual({path.name for path in self.cache.parent.iterdir()}, {
            "rofi-freq.tsv", "rofi-freq.lock",
        })

    def test_desktop_cannot_shadow_a_profile_id(self):
        self.desktop(self.user, "chromium-profile:work.desktop", "Conflicting Desktop")
        self.profile.write_text("work.desktop\tWork\n")
        self.assertEqual(self.rows(), [
            {"id": "chromium-profile:work.desktop", "label": "Chromium - Work", "icon": "chromium"},
        ])

    def test_cache_write_error_leaves_catalog_available(self):
        self.cache.mkdir()
        self.desktop(self.user, "notes.desktop", "Notes")
        self.assertNotEqual(self.helper("bump", "notes.desktop", check=False).returncode, 0)
        self.assertIn("notes.desktop", [row["id"] for row in self.rows()])


if __name__ == "__main__":
    unittest.main()
