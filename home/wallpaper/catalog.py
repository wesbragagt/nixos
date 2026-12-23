import base64
import hashlib
import json
import os
from pathlib import Path
import re
import sys

IMAGES = {".avif", ".bmp", ".gif", ".jpeg", ".jpg",
              ".png", ".pnm", ".svg", ".tga", ".tiff", ".webp"}
HTML = {".htm", ".html"}


def cache_path(path, suffix):
    info = path.stat()
    identity = f"{path.resolve()}:{info.st_mtime_ns}:{info.st_size}:v1"
    digest = hashlib.sha256(identity.encode()).hexdigest()
    directory = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "wallpaper-picker"
    directory.mkdir(parents=True, exist_ok=True)
    return directory / f"{digest}.{suffix}"


def thumbnail(path):
    target = cache_path(path, "png")
    if target.exists():
        return target.as_uri()
    match = re.search(rb"data:image/(?:png|jpeg|webp);base64,([A-Za-z0-9+/=]+)", path.read_bytes())
    if not match:
        return ""
    try:
        import io
        from PIL import Image

        image = Image.open(io.BytesIO(base64.b64decode(match.group(1))))
        image.thumbnail((480, 300))
        image.convert("RGB").save(target)
    except (ValueError, OSError):
        return ""
    return target.as_uri()


def catalog(animated_enabled=False):
    folder = Path.home() / "Wallpapers"
    if not folder.is_dir():
        return []
    items = []
    extensions = IMAGES | HTML if animated_enabled else IMAGES
    for path in folder.rglob("*"):
        if not path.is_file() or path.suffix.lower() not in extensions:
            continue
        try:
            animated = path.suffix.lower() in HTML
            preview = cache_path(path, "gif") if animated else None
            items.append({
                "path": str(path.absolute()),
                "name": path.stem.replace("-", " ").replace("_", " "),
                "animated": animated,
                "thumbnail": thumbnail(path) if animated else path.absolute().as_uri(),
                "preview": preview.as_uri() if preview and preview.exists() else "",
            })
        except OSError as error:
            print(f"Skipping {path}: {error}", file=sys.stderr)
    return sorted(items, key=lambda item: (not item["animated"], item["name"].casefold(), item["path"]))


if __name__ == "__main__":
    if len(sys.argv) == 1:
        print(json.dumps(catalog()))
    elif sys.argv[1:] == ["--animated"]:
        print(json.dumps(catalog(animated_enabled=True)))
    elif len(sys.argv) == 3 and sys.argv[1] == "cache":
        path = Path(sys.argv[2]).resolve(strict=True)
        if path.suffix.lower() not in HTML or not path.is_file():
            raise SystemExit("Expected an HTML wallpaper")
        print(cache_path(path, "gif"))
    elif len(sys.argv) > 3 and sys.argv[1] == "encode":
        from PIL import Image

        target = Path(sys.argv[2])
        frames = [Image.open(path).convert("RGB") for path in sys.argv[3:]]
        # Reverse the sequence so the preview returns smoothly to its first frame.
        frames += frames[-2:0:-1]
        frames[0].save(target, format="GIF", save_all=True, append_images=frames[1:],
                       duration=180, loop=0, optimize=True)
    else:
        raise SystemExit("Invalid arguments")
