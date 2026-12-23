import io
import json
from pathlib import Path
from types import SimpleNamespace
from unittest import TestCase, main
from unittest.mock import patch

from livingwall import window_coverage


def client(x, width, workspace=1, *, hidden=False, pinned=False, mapped=True):
    return {
        "at": (x, 0), "size": (width, 100), "workspace": {"id": workspace},
        "hidden": hidden, "pinned": pinned, "mapped": mapped,
    }


class CoverageTest(TestCase):
    def coverage(self, clients, *, monitor_x=0, special_workspace=0):
        monitor = {
            "x": monitor_x, "y": 0,
            "activeWorkspace": {"id": 1},
            "specialWorkspace": {"id": special_workspace},
        }
        geometry = SimpleNamespace(x=0, y=0, width=100, height=100)
        reply = json.dumps([monitor]) + "\n\n\n" + json.dumps(clients)
        with patch("livingwall.socket.socket") as socket:
            connection = socket.return_value.__enter__.return_value
            connection.makefile.return_value = io.StringIO(reply)
            coverage = window_coverage(Path("/run/test/.socket.sock"), geometry)
            connection.sendall.assert_called_once_with(b"[[BATCH]]j/monitors;j/clients")
            return coverage

    def test_clips_and_unions_overlapping_rectangles(self):
        self.assertAlmostEqual(self.coverage([client(-20, 70), client(40, 50)]), 0.90)
        self.assertAlmostEqual(self.coverage([client(80, 40), client(82, 30)]), 0.20)

    def test_uses_visible_workspaces_and_pinned_windows(self):
        clients = [client(0, 100, workspace=5), client(0, 100, hidden=True),
                   client(0, 100, mapped=False), client(0, 45, workspace=-2),
                   client(45, 46, workspace=5, pinned=True)]
        self.assertAlmostEqual(self.coverage(clients), 0.46)
        self.assertAlmostEqual(self.coverage(clients, special_workspace=-2), 0.91)

    def test_unknown_monitor_fails_open(self):
        self.assertEqual(self.coverage([client(0, 100)], monitor_x=100), 0)


if __name__ == "__main__":
    main()
