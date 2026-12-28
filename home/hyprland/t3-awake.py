import json
import os
import signal
import sqlite3
import subprocess
import sys
import time
from pathlib import Path

DATA = Path.home() / ".t3" / "userdata"
DB = DATA / "statev2.sqlite"
RUNTIME = DATA / "server-runtime.json"
# idle-control reads this file instead of querying logind every 2 seconds.
MARKER = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "t3-awake.lock"
INTERVAL = 10
# Must stay below the shortest hypridle timeout (300 seconds).
RENEW = 240
QUERY = """
SELECT 1 FROM orchestration_v2_projection_runs r
JOIN orchestration_v2_projection_threads t ON t.thread_id = r.thread_id
WHERE r.status IN ('preparing', 'starting', 'running', 'waiting') AND t.deleted_at IS NULL
LIMIT 1
"""


def log(message):
    print(message, flush=True)


def server_alive():
    try:
        pid = int(json.loads(RUNTIME.read_text())["pid"])
        # A reused pid would not be the T3 server.
        return b"bin.mjs" in Path(f"/proc/{pid}/cmdline").read_bytes()
    except (OSError, ValueError, KeyError, TypeError):
        return False


def has_active_run():
    connection = sqlite3.connect(f"file:{DB}?mode=ro", uri=True, timeout=1)
    try:
        return connection.execute(QUERY).fetchone() is not None
    finally:
        connection.close()


def detect():
    return DB.exists() and server_alive() and has_active_run()


class Inhibitor:
    def __init__(self):
        self.child = None

    def held(self):
        return self.child is not None and self.child.poll() is None

    def acquire(self):
        self.child = subprocess.Popen(
            ["systemd-inhibit", "--what=idle", "--mode=block", "--who=t3-awake",
             "--why=T3 Code threads are running", "sleep", "infinity"],
            start_new_session=True,
        )
        self.acquired = time.monotonic()
        MARKER.write_text(str(self.child.pid))

    def wake_screen(self):
        # hypridle skips its resume handler while inhibited, so wake a screen that is already off.
        try:
            subprocess.run(["hyprctl", "dispatch", "dpms", "on"], capture_output=True, timeout=5)
        except subprocess.TimeoutExpired:
            log("hyprctl timed out turning the screen on")

    def release(self):
        if self.child is not None:
            try:
                os.killpg(self.child.pid, signal.SIGTERM)
            except ProcessLookupError:
                pass
            self.child.wait()
            self.child = None
        MARKER.unlink(missing_ok=True)


def poll(inhibitor, failures):
    """Apply one detection result and return the new consecutive failure count."""
    try:
        active = detect()
        failures = 0
    except sqlite3.Error as error:
        failures += 1
        if failures == 1:
            log(f"database error: {error}")
        # One failed read keeps the previous state so a transient lock does not flap the inhibitor.
        active = failures < 2 and inhibitor.held()
    if active and not inhibitor.held():
        log("T3 Code threads running: holding idle inhibitor")
        inhibitor.acquire()
        inhibitor.wake_screen()
    elif active and time.monotonic() - inhibitor.acquired > RENEW:
        # hypridle 0.1.7 drops our lock when another app releases a stale cookie. It only
        # counts us again after seeing the lock disappear, hence the pause.
        inhibitor.release()
        time.sleep(1)
        inhibitor.acquire()
    elif not active and inhibitor.child is not None:
        log("no T3 Code threads running: releasing idle inhibitor")
        inhibitor.release()
    return failures


def main():
    inhibitor = Inhibitor()
    MARKER.unlink(missing_ok=True)
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    failures = 0
    try:
        while True:
            failures = poll(inhibitor, failures)
            time.sleep(INTERVAL)
    finally:
        inhibitor.release()


if __name__ == "__main__":
    main()
