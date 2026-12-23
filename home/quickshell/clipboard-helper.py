import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
from xml.etree import ElementTree

IMAGE_FORMATS = {
    "png": "image/png",
    "jpg": "image/jpeg",
    "jpeg": "image/jpeg",
    "gif": "image/gif",
    "webp": "image/webp",
    "bmp": "image/bmp",
    "tiff": "image/tiff",
    "svg": "image/svg+xml",
}
SUMMARY = re.compile(rb"\[\[ binary data (\d+ (?:B|KiB|MiB) (\w+) \d+x\d+) \]\]")


def run(argv, **kwargs):
    return subprocess.run(argv, stderr=subprocess.DEVNULL, check=True, **kwargs)


def decode(entry_id):
    return run(["cliphist", "decode", entry_id], stdout=subprocess.PIPE).stdout


def image_format(data, *, preview=False):
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "png"
    if data.startswith(b"\xff\xd8\xff"):
        return "jpeg"
    if data.startswith((b"GIF87a", b"GIF89a")):
        return "gif"
    if data.startswith(b"RIFF") and (
        data[8:12] == b"WEBP" or (preview and b"WEBP" in data[4:24])
    ):
        return "webp"
    if data.startswith(b"BM") and b"\0" in data[:14]:
        return "bmp"
    if data.startswith((b"II*\x00", b"MM\x00*")):
        return "tiff"
    # cliphist 0.7 emits text previews for SVG and WebP.
    stripped = data.lstrip(b"\xef\xbb\xbf \t\r\n")
    if stripped.startswith((b"<svg", b"<?xml")):
        if preview:
            return "svg"
        try:
            if ElementTree.fromstring(data).tag in ("svg", "{http://www.w3.org/2000/svg}svg"):
                return "svg"
        except (ElementTree.ParseError, LookupError):
            pass
    return None


def preview_dir(key):
    if not re.fullmatch(r"[a-z0-9-]+", key):
        raise ValueError("Invalid session key")
    runtime = os.environ.get("XDG_RUNTIME_DIR")
    return Path(runtime) / f"quickshell-clipboard-{key}" if runtime else None


def list_rows(directory):
    result = subprocess.run(["cliphist", "list"], capture_output=True)
    if result.returncode:
        if b"please store something first" in result.stderr:
            return []
        raise OSError("Cannot list clipboard history")

    rows = []
    ids = set()
    for line in result.stdout.split(b"\n"):
        entry_id, sep, label = line.partition(b"\t")
        if not sep or not entry_id.isdigit() or entry_id in ids:
            continue
        ids.add(entry_id)
        entry_id = entry_id.decode("ascii")
        summary = SUMMARY.fullmatch(label)
        kind = summary[2].decode().lower() if summary else image_format(label, preview=True)
        row = {"id": entry_id, "label": label.decode("utf-8", errors="replace")}
        if kind in IMAGE_FORMATS:
            if summary:
                row.update(label=f"{kind.upper()} image", detail=summary[1].decode())
            try:
                payload = decode(entry_id)
                actual_kind = image_format(payload)
                if IMAGE_FORMATS.get(actual_kind) == IMAGE_FORMATS[kind]:
                    row["label"] = f"{kind.upper()} image"
                    if directory is not None:
                        icon = directory / f"{entry_id}.{actual_kind}"
                        icon.write_bytes(payload)
                        row.update(icon=str(icon), preview=True)
            except (OSError, subprocess.CalledProcessError):
                pass
        rows.append(row)
    return rows


def emit_rows(directory):
    if directory is not None:
        try:
            directory.mkdir(mode=0o700)
        except (PermissionError, FileNotFoundError):
            directory = None
    try:
        print(json.dumps(list_rows(directory)), flush=True)
    except BaseException:
        if directory is not None:
            shutil.rmtree(directory)
        raise


def restore(entry_id):
    if not re.fullmatch(r"[0-9]+", entry_id):
        return 2
    try:
        payload = decode(entry_id)
    except (OSError, subprocess.CalledProcessError):
        return 3
    if not payload:
        return 3
    mime = IMAGE_FORMATS.get(image_format(payload))
    argv = ["wl-copy", "--type", mime] if mime else ["wl-copy"]
    try:
        run(argv, input=payload, stdout=subprocess.DEVNULL)
    except (OSError, subprocess.CalledProcessError):
        return 4
    return 0


def main(operation, argument):
    if operation == "restore":
        return restore(argument)
    directory = preview_dir(argument)
    if operation == "list":
        emit_rows(directory)
    elif operation == "cleanup" and directory is not None and directory.exists():
        shutil.rmtree(directory)
    return 0


def terminate(_signal, _frame):
    sys.exit(1)


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, terminate)
    os.umask(0o077)
    try:
        status = main(*sys.argv[1:])
    except (OSError, ValueError, TypeError):
        status = 1
    sys.exit(status)
