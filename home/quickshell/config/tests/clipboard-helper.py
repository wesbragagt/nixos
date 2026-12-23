import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
HELPER = ROOT / "clipboard-helper.py"
PNG = (Path(__file__).with_name("fixtures") / "launcher logo.png").read_bytes()
SVG = (Path(__file__).with_name("fixtures") / "launcher logo.svg").read_bytes()
TEXT = b"  fixture private text\twith tabs\nsecond line\x00\n"
FORMATS = [
    ("png", PNG, "png"),
    ("jpg", b"\xff\xd8\xff\x00XYZ", "jpeg"),
    ("jpeg", b"\xff\xd8\xff\x00XYZ", "jpeg"),
    ("gif", b"GIF89a\x00XYZ", "gif"),
    ("webp", b"RIFF\x04\x00\x00\x00WEBP\x00XYZ", "webp"),
    ("bmp", b"BM\x04\x00\x00\x00XYZ", "bmp"),
    ("tiff", b"II*\x00XYZ", "tiff"),
    ("svg", SVG, "svg+xml"),
]


class ClipboardHelperTest(unittest.TestCase):
    def setUp(self):
        tmp = self.enterContext(tempfile.TemporaryDirectory())
        self.root = Path(tmp)
        self.env = {
            "PATH": tmp,
            "XDG_RUNTIME_DIR": tmp,
            "CLIPBOARD_FIXTURE_DIR": tmp,
        }
        self.write_executable("cliphist", """
import os
from pathlib import Path
import sys
data = Path(os.environ["CLIPBOARD_FIXTURE_DIR"])
if sys.argv[1:] == ["list"]:
    if (data / "list-failure").exists():
        sys.stderr.write("fixture private text")
        sys.exit(1)
    sys.stdout.buffer.write((data / "list").read_bytes())
elif len(sys.argv) == 3 and sys.argv[1] == "decode":
    path = data / sys.argv[2]
    if not path.exists():
        sys.stdout.buffer.write(b"partial fixture private text")
        sys.stderr.write("fixture private text")
        sys.exit(1)
    sys.stdout.buffer.write(path.read_bytes())
else:
    sys.exit(1)
""")
        self.write_executable("wl-copy", """
import json
import os
from pathlib import Path
import sys
data = Path(os.environ["CLIPBOARD_FIXTURE_DIR"])
if (data / "copy-failure").exists():
    sys.stderr.write("fixture private text")
    sys.exit(1)
(data / "copied").write_bytes(sys.stdin.buffer.read())
(data / "copy-args").write_text(json.dumps(sys.argv[1:]))
""")
        (self.root / "list").write_bytes(
            b"bad-id\tignored\n3\tfixture private text\twith tabs\n"
            b"3\tduplicate\n2\t[[ binary data 4 B png 4x4 ]]\n"
            b"1\t[[ binary data 4 B png 4x4 ]]\n"
            b"8\tRIFF\x04\x00\x00\x00WEBP\n"
            b"9\t<svg xmlns=\"http://www.w3.org/2000/svg\">\n"
        )
        (self.root / "3").write_bytes(TEXT)
        (self.root / "2").write_bytes(PNG)
        (self.root / "1").write_bytes(b"corrupt fixture private preview")
        (self.root / "8").write_bytes(FORMATS[4][1])
        (self.root / "9").write_bytes(SVG)

    def write_executable(self, name, body):
        path = self.root / name
        path.write_text(f"#!{sys.executable}\n{body}")
        path.chmod(0o700)

    def helper(self, *args, status=0):
        result = subprocess.run(
            [sys.executable, HELPER, *args], env=self.env,
            capture_output=True, check=False,
        )
        self.assertEqual(result.returncode, status)
        self.assertEqual(result.stderr, b"")
        return result.stdout

    def test_list_and_cleanup(self):
        rows = json.loads(self.helper("list", "first"))
        self.assertEqual([row["id"] for row in rows], ["3", "2", "1", "8", "9"])
        self.assertEqual(rows[0]["label"], "fixture private text\twith tabs")
        self.assertEqual(rows[1]["detail"], "4 B png 4x4")
        self.assertEqual(Path(rows[1]["icon"]).read_bytes(), PNG)
        self.assertTrue(rows[1]["preview"])
        self.assertNotIn("icon", rows[2])
        self.assertEqual(rows[2]["label"], "PNG image")
        self.assertEqual(Path(rows[3]["icon"]).suffix, ".webp")
        self.assertEqual(Path(rows[4]["icon"]).suffix, ".svg")
        first = self.root / "quickshell-clipboard-first"
        self.assertEqual(first.stat().st_mode & 0o777, 0o700)
        self.assertEqual(Path(rows[1]["icon"]).stat().st_mode & 0o777, 0o600)
        self.helper("cleanup", "first")
        self.assertFalse(first.exists())
        (self.root / "2").write_bytes(PNG + b"new")
        new_rows = json.loads(self.helper("list", "second"))
        self.assertEqual(Path(new_rows[1]["icon"]).read_bytes(), PNG + b"new")
        self.assertNotEqual(new_rows[1]["icon"], rows[1]["icon"])
        self.helper("cleanup", "second")
        self.assertFalse((self.root / "copied").exists())

    def test_restore_text_byte_for_byte(self):
        self.assertEqual(self.helper("restore", "3"), b"")
        self.assertEqual((self.root / "copy-args").read_text(), "[]")
        self.assertEqual((self.root / "copied").read_bytes(), TEXT)

    def test_xml_text_keeps_its_searchable_label(self):
        text = b'<?xml version="1.0"?><note>synthetic example</note>'
        (self.root / "list").write_bytes(b"10\t" + text + b"\n")
        (self.root / "10").write_bytes(text)
        self.assertEqual(json.loads(self.helper("list", "xml")), [
            {"id": "10", "label": text.decode()},
        ])

    def test_restore_image_mime_and_bytes(self):
        for kind, payload, mime in FORMATS:
            with self.subTest(kind=kind):
                (self.root / "4").write_bytes(payload)
                self.assertEqual(self.helper("restore", "4"), b"")
                self.assertEqual(json.loads((self.root / "copy-args").read_text()), ["--type", f"image/{mime}"])
                self.assertEqual((self.root / "copied").read_bytes(), payload)

    def test_failures_keep_existing_clipboard_and_keep_logs_private(self):
        copied = self.root / "copied"
        copied.write_bytes(b"existing clipboard fixture")
        self.assertEqual(self.helper("restore", "99", status=3), b"")
        (self.root / "5").touch()
        self.assertEqual(self.helper("restore", "5", status=3), b"")
        (self.root / "copy-failure").touch()
        self.assertEqual(self.helper("restore", "3", status=4), b"")
        self.assertEqual(self.helper("restore", "bad-id", status=2), b"")
        self.assertEqual(copied.read_bytes(), b"existing clipboard fixture")
        (self.root / "list-failure").touch()
        self.assertEqual(self.helper("list", "failed", status=1), b"")
        self.assertFalse((self.root / "quickshell-clipboard-failed").exists())


if __name__ == "__main__":
    unittest.main()
