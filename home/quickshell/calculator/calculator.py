#!/usr/bin/env python3
"""Calculator subprocess and history operations for the launcher."""
import fcntl
import json
import os
import re
from pathlib import Path
import subprocess
import sys

data = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
history = data / "rofi" / "rofi_calc_history"
action = sys.argv[1]

if action == "list":
    print(json.dumps(history.read_text().splitlines() if history.exists() else []))
elif action == "save":
    entry = sys.stdin.read().replace("\n", ";")
    if entry:
        history.parent.mkdir(parents=True, exist_ok=True)
        with history.open("a+b") as output:
            fcntl.flock(output, fcntl.LOCK_EX)
            output.seek(0, os.SEEK_END)
            if output.tell():
                output.seek(output.tell() - 1)
                if output.read(1) != b"\n":
                    output.write(b"\n")
            output.write((entry + "\n").encode("utf-8"))
elif action == "evaluate":
    expression = sys.stdin.read().strip()
    if (not expression or expression.startswith("--")
            or re.search(r"[+*/^=]\s*$", expression)
            or expression.count("(") != expression.count(")")):
        print(json.dumps({"error": "Invalid expression"}))
        sys.exit()
    try:
        result = subprocess.run(
            [os.environ["LAUNCHER_QALC"], "-t", "-m", "1000", "--", expression],
            capture_output=True, text=True, timeout=3, check=False,
        )
        value = result.stdout.strip()
        if result.returncode or result.stderr.strip() or not value:
            print(json.dumps({"error": "Invalid expression"}))
        else:
            print(json.dumps({"value": value}))
    except subprocess.TimeoutExpired:
        print(json.dumps({"error": "Calculation timed out"}))
    except (OSError, KeyError):
        print(json.dumps({"error": "Calculator unavailable"}))
