"""List desktop apps and keep the launcher frequency cache compatible with Rofi."""

import fcntl
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile


PROFILE_PREFIX = "chromium-profile:"
DESKTOP_ESCAPES = {"s": " ", "n": "\n", "t": "\t", "r": "\r", "\\": "\\"}


def desktop_fields(path):
    fields = {}
    in_entry = False
    for line in path.read_text(encoding="utf-8").split("\n"):
        if line.strip().startswith("["):
            if in_entry:
                break
            in_entry = line.strip() == "[Desktop Entry]"
        elif in_entry:
            key, sep, value = line.partition("=")
            if sep:
                fields.setdefault(key, value)
    return fields


def unescape(value):
    return re.sub(r"\\([sntr\\])", lambda match: DESKTOP_ESCAPES[match[1]], value)


def valid_id(value):
    return bool(value) and all(char not in value for char in "\t\r\n\0")


def desktop_apps():
    user_data = os.environ.get("XDG_DATA_HOME") or str(Path.home() / ".local/share")
    data_dirs = os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"
    seen = set()
    for directory in [user_data, *filter(None, data_dirs.split(":"))]:
        for path in (Path(directory) / "applications").glob("*.desktop"):
            app_id = path.name
            if app_id in seen or app_id == ".desktop" or not valid_id(app_id):
                continue
            # The profile prefix is reserved in the shared frequency cache.
            if app_id.startswith(PROFILE_PREFIX):
                continue
            if not (path.is_symlink() or path.is_file()):
                continue
            seen.add(app_id)
            try:
                fields = desktop_fields(path)
            except (OSError, UnicodeError):
                continue
            label = unescape(fields.get("Name", ""))
            if fields.get("Type") != "Application" or not label.strip():
                continue
            if fields.get("NoDisplay") == "true" or fields.get("Hidden") == "true":
                continue
            icon = unescape(fields.get("Icon", "")) or "applications-other"
            yield {"id": app_id, "label": label, "icon": icon}


def profiles(program):
    try:
        result = subprocess.run(
            [program, "--list"], capture_output=True, encoding="utf-8",
            errors="replace", timeout=5, check=True,
        )
    except (OSError, subprocess.SubprocessError):
        return
    seen = set()
    for line in result.stdout.split("\n"):
        key, sep, name = line.partition("\t")
        if sep and valid_id(key) and key not in seen:
            seen.add(key)
            label = "Chromium - " + (name.replace("\t", " ").strip() or key)
            yield {"id": PROFILE_PREFIX + key, "label": label, "icon": "chromium"}


def cache_path():
    directory = os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache"
    return Path(directory) / "rofi-freq.tsv"


def read_counts(path, *, allow_unreadable=False):
    try:
        lines = path.read_text(encoding="utf-8", errors="replace").split("\n")
    except FileNotFoundError:
        return {}
    except OSError:
        if allow_unreadable:
            return {}
        raise
    counts = {}
    for line in lines:
        number, sep, app_id = line.partition("\t")
        if sep and valid_id(app_id):
            try:
                counts[app_id] = max(0, int(number))
            except ValueError:
                counts[app_id] = 0
    return counts


def bump(path, app_id):
    path.parent.mkdir(parents=True, exist_ok=True)
    # Lock a separate file so replacing the cache does not replace the lock.
    with path.with_suffix(".lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        counts = read_counts(path)
        counts[app_id] = counts.get(app_id, 0) + 1
        with tempfile.NamedTemporaryFile(
            mode="w", encoding="utf-8", dir=path.parent, delete=False,
        ) as output:
            temporary = Path(output.name)
            try:
                for key, count in counts.items():
                    output.write(f"{count}\t{key}\n")
                output.close()
                temporary.replace(path)
            finally:
                temporary.unlink(missing_ok=True)


def main(argv):
    match argv:
        case ["list", program]:
            counts = read_counts(cache_path(), allow_unreadable=True)
            rows = [*desktop_apps(), *profiles(program)]
            rows.sort(key=lambda row: (-counts.get(row["id"], 0), row["label"], row["id"]))
            print(json.dumps(rows))
        case ["bump", app_id] if valid_id(app_id):
            try:
                bump(cache_path(), app_id)
            except OSError:
                sys.exit("Could not save launcher frequency")
        case _:
            sys.exit("Usage: launcher-apps list PROFILE_PROGRAM | bump APP_ID")


if __name__ == "__main__":
    main(sys.argv[1:])
