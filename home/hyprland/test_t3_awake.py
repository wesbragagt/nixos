import importlib.util
import json
import os
from pathlib import Path
import signal
import sqlite3
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("t3_awake", Path(__file__).with_name("t3-awake.py"))
t3 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(t3)


class Detection(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        root = Path(self.directory.name)
        self.db = root / "statev2.sqlite"
        self.runtime = root / "server-runtime.json"
        for name, value in (("DB", self.db), ("RUNTIME", self.runtime)):
            patcher = patch.object(t3, name, value)
            patcher.start()
            self.addCleanup(patcher.stop)
        self.cmdline = root / "cmdline"
        self.cmdline.write_bytes(b"electron\0/x/apps/server/dist/bin.mjs\0")
        self.runtime.write_text(json.dumps({"pid": os.getpid()}))
        patcher = patch.object(t3, "Path", wraps=Path)
        self.path = patcher.start()
        self.addCleanup(patcher.stop)
        self.path.side_effect = lambda *a: self.cmdline if str(a[0]).startswith("/proc/") else Path(*a)
        connection = sqlite3.connect(self.db)
        connection.executescript("""
            CREATE TABLE orchestration_v2_projection_runs (run_id TEXT, thread_id TEXT, status TEXT);
            CREATE TABLE orchestration_v2_projection_threads (thread_id TEXT, archived_at TEXT, deleted_at TEXT);
            INSERT INTO orchestration_v2_projection_threads VALUES ('live', NULL, NULL), ('gone', NULL, 'x');
        """)
        connection.commit()
        connection.close()

    def add_run(self, thread, status):
        connection = sqlite3.connect(self.db)
        connection.execute("INSERT INTO orchestration_v2_projection_runs VALUES ('r', ?, ?)", (thread, status))
        connection.commit()
        connection.close()

    def test_active_statuses(self):
        for status in ("preparing", "starting", "running", "waiting"):
            with self.subTest(status):
                connection = sqlite3.connect(self.db)
                connection.execute("DELETE FROM orchestration_v2_projection_runs")
                connection.commit()
                connection.close()
                self.add_run("live", status)
                self.assertTrue(t3.detect())

    def test_completed_only_is_inactive(self):
        self.add_run("live", "completed")
        self.assertFalse(t3.detect())

    def test_queued_only_is_inactive(self):
        self.add_run("live", "queued")
        self.assertFalse(t3.detect())

    def test_deleted_thread_is_ignored(self):
        self.add_run("gone", "running")
        self.assertFalse(t3.detect())

    def test_dead_server_pid_is_inactive(self):
        self.add_run("live", "running")
        self.cmdline.write_bytes(b"bash\0")
        self.assertFalse(t3.detect())
        self.runtime.write_text(json.dumps({"pid": 2**30}))
        self.cmdline.unlink()
        self.assertFalse(t3.detect())

    def test_missing_db_is_inactive(self):
        self.db.unlink()
        self.assertFalse(t3.detect())

    def test_missing_runtime_file_is_inactive(self):
        self.add_run("live", "running")
        self.runtime.unlink()
        self.assertFalse(t3.detect())

    def test_schema_error_raises(self):
        connection = sqlite3.connect(self.db)
        connection.execute("DROP TABLE orchestration_v2_projection_runs")
        connection.commit()
        connection.close()
        with self.assertRaises(sqlite3.Error):
            t3.detect()


class FakeInhibitor:
    def __init__(self):
        self.is_held = False
        self.child = None
        self.acquired = 0
        self.calls = []

    def held(self):
        return self.is_held

    def acquire(self):
        self.is_held = True
        self.child = object()
        self.acquired = t3.time.monotonic()
        self.calls.append("acquire")

    def wake_screen(self):
        self.calls.append("wake")

    def release(self):
        self.calls.append("release")
        self.is_held = False
        self.child = None


ERROR = sqlite3.OperationalError("locked")


class Polling(unittest.TestCase):
    def run_polls(self, results):
        inhibitor, failures, states = FakeInhibitor(), 0, []
        with patch.object(t3, "log"), patch.object(t3, "detect", side_effect=results):
            for _ in results:
                failures = t3.poll(inhibitor, failures)
                states.append(inhibitor.is_held)
        return states

    def test_acquires_and_releases(self):
        self.assertEqual(self.run_polls([True, True, False]), [True, True, False])

    def test_one_error_keeps_state(self):
        self.assertEqual(self.run_polls([True, ERROR, True]), [True, True, True])

    def test_repeated_errors_release(self):
        self.assertEqual(self.run_polls([True, ERROR, ERROR, True]), [True, True, False, True])

    def test_errors_do_not_acquire(self):
        self.assertEqual(self.run_polls([ERROR, ERROR]), [False, False])

    def test_renews_old_lock_without_waking_screen(self):
        inhibitor = FakeInhibitor()
        with patch.object(t3, "log"), patch.object(t3, "detect", return_value=True), patch.object(t3.time, "sleep"):
            t3.poll(inhibitor, 0)
            t3.poll(inhibitor, 0)
            inhibitor.acquired -= t3.RENEW + 1
            t3.poll(inhibitor, 0)
        self.assertEqual(inhibitor.calls, ["acquire", "wake", "release", "acquire"])

    def test_repeated_errors_log_once(self):
        with patch.object(t3, "log") as log, patch.object(t3, "detect", side_effect=ERROR):
            failures = 0
            for _ in range(4):
                failures = t3.poll(FakeInhibitor(), failures)
        log.assert_called_once()


class InhibitorChild(unittest.TestCase):
    def test_release_kills_whole_child_and_marker(self):
        with tempfile.TemporaryDirectory() as directory, patch.object(t3, "MARKER", Path(directory) / "m"):
            inhibitor = t3.Inhibitor()
            with patch.object(t3.subprocess, "run"), patch.object(t3, "log"):
                real = t3.subprocess.Popen
                # A shell parent with a sleep grandchild stands in for systemd-inhibit.
                with patch.object(t3.subprocess, "Popen", lambda cmd, **kw: real(["sh", "-c", "sleep 300 & wait"], **kw)):
                    inhibitor.acquire()
            pid = inhibitor.child.pid
            self.assertTrue(inhibitor.held())
            self.assertTrue(t3.MARKER.exists())
            inhibitor.release()
            self.assertFalse(inhibitor.held())
            self.assertFalse(t3.MARKER.exists())
            with self.assertRaises(ProcessLookupError):
                os.killpg(pid, 0)

    def test_hung_hyprctl_is_not_fatal(self):
        timeout = t3.subprocess.TimeoutExpired("hyprctl", 5)
        with patch.object(t3.subprocess, "Popen"), patch.object(t3.subprocess, "run", side_effect=timeout) as run, \
                patch.object(t3, "log"), \
                tempfile.TemporaryDirectory() as directory, patch.object(t3, "MARKER", Path(directory) / "m"):
            t3.Inhibitor().wake_screen()
            self.assertEqual(run.call_args.kwargs["timeout"], 5)

    def test_dead_child_is_not_held(self):
        with patch.object(t3.subprocess, "Popen") as popen, patch.object(t3.subprocess, "run"), \
                tempfile.TemporaryDirectory() as directory, patch.object(t3, "MARKER", Path(directory) / "m"):
            popen.return_value.poll.return_value = 1
            inhibitor = t3.Inhibitor()
            inhibitor.acquire()
            self.assertFalse(inhibitor.held())


if __name__ == "__main__":
    unittest.main()
