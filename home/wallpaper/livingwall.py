import json
import os
from pathlib import Path
import socket
import sys

import cairo
import gi

gi.require_foreign("cairo")
gi.require_version("Gtk", "3.0")
gi.require_version("GtkLayerShell", "0.1")
gi.require_version("WebKit2", "4.1")
from gi.repository import GLib, Gtk, GtkLayerShell, WebKit2


def window_coverage(socket_path, geometry):
    # One request keeps the window rectangles and workspace state in sync.
    with socket.socket(socket.AF_UNIX) as connection:
        connection.settimeout(0.05)
        connection.connect(str(socket_path))
        connection.sendall(b"[[BATCH]]j/monitors;j/clients")
        with connection.makefile(encoding="utf-8") as response:
            snapshot = response.read()

    monitors, end = json.JSONDecoder().raw_decode(snapshot)
    clients = json.loads(snapshot[end:])
    if not any((monitor["x"], monitor["y"]) == (geometry.x, geometry.y)
               for monitor in monitors):
        return 0
    workspaces = {
        monitor[key]["id"]
        for monitor in monitors
        for key in ("activeWorkspace", "specialWorkspace")
        if monitor[key]["id"] != 0
    }

    covered = cairo.Region()
    for client in clients:
        if not client["mapped"] or client["hidden"]:
            continue
        if not client["pinned"] and client["workspace"]["id"] not in workspaces:
            continue
        x, y = client["at"]
        width, height = client["size"]
        covered.union(cairo.RectangleInt(x, y, width, height))

    covered.intersect(cairo.RectangleInt(geometry.x, geometry.y,
                                         geometry.width, geometry.height))
    rectangles = (covered.get_rectangle(i) for i in range(covered.num_rectangles()))
    area = sum(rect.width * rect.height for rect in rectangles)
    return area / max(1, geometry.width * geometry.height)


def main(selection):
    wallpaper = Path(os.fsdecode(selection.read_bytes()))
    if not wallpaper.is_file():
        raise SystemExit(f"Wallpaper does not exist: {wallpaper}")
    if not GtkLayerShell.is_supported():
        raise SystemExit("The current compositor does not support Wayland layer shell")

    window = Gtk.Window()
    GtkLayerShell.init_for_window(window)
    GtkLayerShell.set_namespace(window, "livingwall")
    GtkLayerShell.set_layer(window, GtkLayerShell.Layer.BACKGROUND)
    GtkLayerShell.set_exclusive_zone(window, -1)
    GtkLayerShell.set_keyboard_mode(window, GtkLayerShell.KeyboardMode.NONE)
    for edge in (
        GtkLayerShell.Edge.TOP,
        GtkLayerShell.Edge.RIGHT,
        GtkLayerShell.Edge.BOTTOM,
        GtkLayerShell.Edge.LEFT,
    ):
        GtkLayerShell.set_anchor(window, edge, True)
    window.connect(
        "realize", lambda widget: widget.input_shape_combine_region(cairo.Region())
    )
    window.connect("destroy", lambda _: Gtk.main_quit())

    view = WebKit2.WebView.new_with_context(WebKit2.WebContext.new_ephemeral())
    view.get_settings().set_enable_javascript(False)
    stack = Gtk.Stack()
    window.add(stack)
    stack.add(view)
    still = Gtk.DrawingArea()
    stack.add(still)

    snapshot = None
    capture_pending = False
    covered = False
    runtime_dir = os.environ.get("XDG_RUNTIME_DIR")
    instance = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
    socket_path = (Path(runtime_dir) / "hypr" / instance / ".socket.sock"
                   if runtime_dir and instance else None)
    coverage_source = None

    def draw_still(widget, context):
        if snapshot is not None:
            width, height = snapshot.get_width(), snapshot.get_height()
            scale_x, scale_y = snapshot.get_device_scale()
            context.scale(widget.get_allocated_width() * scale_x / width,
                          widget.get_allocated_height() * scale_y / height)
            context.set_source_surface(snapshot)
            context.paint()
        return False

    still.connect("draw", draw_still)

    def finish_capture(web_view, result, _data=None):
        nonlocal capture_pending, snapshot
        capture_pending = False
        try:
            frame = web_view.get_snapshot_finish(result)
        except GLib.Error:
            return
        if covered and frame is not None:
            # Unmapping the WebView suspends rendering while keeping the page loaded.
            snapshot = frame
            stack.set_visible_child(still)

    def update_coverage():
        nonlocal covered, capture_pending, snapshot
        monitor = window.get_display().get_monitor_at_window(window.get_window())
        covered = False
        if monitor is not None:
            try:
                covered = window_coverage(socket_path, monitor.get_geometry()) >= 0.90
            except (OSError, ValueError, KeyError, TypeError):
                # Keep rendering if Hyprland's state cannot be determined.
                pass
        if covered and snapshot is None and not capture_pending:
            capture_pending = True
            view.get_snapshot(WebKit2.SnapshotRegion.VISIBLE,
                              WebKit2.SnapshotOptions.NONE, None, finish_capture)
        elif not covered and snapshot is not None:
            stack.set_visible_child(view)
            snapshot = None
        return GLib.SOURCE_CONTINUE

    failed = False

    def load_failed(_view, _event, uri, error):
        nonlocal failed
        failed = True
        print(f"Could not load {uri}: {error.message}", file=sys.stderr)
        Gtk.main_quit()
        return True

    def load_changed(_view, event):
        nonlocal coverage_source
        if event != WebKit2.LoadEvent.FINISHED or failed:
            return
        window.show_all()
        if socket_path is not None and coverage_source is None:
            coverage_source = GLib.timeout_add(750, update_coverage)
        address = os.environ.pop("NOTIFY_SOCKET", None)
        if address:
            if address.startswith("@"):
                address = "\0" + address[1:]
            with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as notify:
                notify.sendto(b"READY=1", address)

    def web_process_terminated(_view, reason):
        nonlocal failed
        failed = True
        print(f"WebKit stopped: {reason.value_nick}", file=sys.stderr)
        Gtk.main_quit()

    view.connect("web-process-terminated", web_process_terminated)
    view.connect("load-changed", load_changed)
    view.connect("load-failed", load_failed)
    view.load_uri(wallpaper.as_uri())
    Gtk.main()
    if coverage_source is not None:
        GLib.source_remove(coverage_source)
    return int(failed)


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1])))
