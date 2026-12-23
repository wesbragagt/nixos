import json
import os
from pathlib import Path
import subprocess
import tempfile

helper = Path(__file__).with_name("calculator.py")
qalc = os.environ.get("LAUNCHER_QALC", "qalc")
with tempfile.TemporaryDirectory() as temp:
    env = dict(os.environ, XDG_DATA_HOME=temp, LAUNCHER_QALC=qalc)
    def run(action, input=""):
        return subprocess.run(["python3", str(helper), action], input=input,
                              text=True, capture_output=True, env=env, check=True).stdout
    path = Path(temp) / "rofi" / "rofi_calc_history"
    path.parent.mkdir()
    path.write_text("old result\nπ")
    assert json.loads(run("list")) == ["old result", "π"]
    run("save", "14")
    assert json.loads(run("list")) == ["old result", "π", "14"]
    assert json.loads(run("evaluate", "2+3*4"))["value"] == "14"
    assert json.loads(run("evaluate", "-5+2"))["value"] in ("−3", "-3")
    assert "200 cm" == json.loads(run("evaluate", "2 m to cm"))["value"]
    assert json.loads(run("evaluate", "--help"))["error"] == "Invalid expression"
    assert json.loads(run("evaluate", ""))["error"] == "Invalid expression"
    assert json.loads(run("evaluate", "2+*"))["error"] == "Invalid expression"
    slow = Path(temp) / "slow"
    slow.write_text("#!/bin/sh\nsleep 10\n")
    slow.chmod(0o755)
    env["LAUNCHER_QALC"] = str(slow)
    assert json.loads(run("evaluate", "1"))["error"] == "Calculation timed out"
    env["LAUNCHER_QALC"] = str(Path(temp) / "missing")
    assert json.loads(run("evaluate", "1"))["error"] == "Calculator unavailable"
print("calculator helper passed")
