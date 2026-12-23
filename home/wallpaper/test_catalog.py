import json
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
from unittest import TestCase, main


class CatalogTest(TestCase):
    def setUp(self):
        directory = TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.home = Path(directory.name)
        folder = self.home / "Wallpapers"
        folder.mkdir()
        self.image = folder / "Peak.JPG"
        self.image.touch()
        self.animation = folder / "Camp fire.HTML"
        self.animation.write_text("<svg></svg>")
        (folder / "Desert.htm").write_text("<svg></svg>")
        (folder / "notes.txt").touch()

    def listed(self, *args):
        return json.loads(subprocess.check_output(
            [sys.executable, "-S", str(Path(__file__).with_name("catalog.py")), *args],
            env={**os.environ, "HOME": str(self.home), "XDG_CACHE_HOME": str(self.home / ".cache")},
        ))

    def test_default_lists_static_without_preview_dependencies(self):
        self.assertEqual(self.listed(), [{
            "path": str(self.image),
            "name": "Peak",
            "animated": False,
            "thumbnail": self.image.as_uri(),
            "preview": "",
        }])
        self.assertFalse((self.home / ".cache").exists())

    def test_opt_in_lists_html_alongside_static(self):
        entries = self.listed("--animated")
        self.assertEqual([entry["name"] for entry in entries], ["Camp fire", "Desert", "Peak"])
        self.assertEqual([entry["animated"] for entry in entries], [True, True, False])
        self.assertEqual(entries[0]["path"], str(self.animation))


if __name__ == "__main__":
    main()
