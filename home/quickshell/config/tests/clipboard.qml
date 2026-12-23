import Quickshell
import QtQuick
import "../features/launcher" as Launcher

ShellRoot {
  FakeRunner { id: listings }
  FakeRunner { id: copies }
  FakeRunner { id: cleanup }

  Launcher.Clipboard {
    id: clipboard
    helper: "fake-clipboard"
    listRunner: listings
    copyRunner: copies
    cleanupRunner: cleanup
  }
  QtObject {
    id: otherMode
    readonly property var rows: [{ id: "other", label: "Other launcher mode" }]
    readonly property bool busy: false
    readonly property string error: ""
    signal accepted(int token)
    function open(token): void {}
    function close(): void {}
    function queryChanged(text): void {}
    function activate(id): void {}
  }
  Launcher.Session { id: session; modes: ({ clipboard: clipboard, apps: otherMode }) }

  TestHarness {
    id: t
    steps: [
      () => {
        t.equal(listings.calls.length, 0, "startup never reads history")
        session.open("clipboard")
        const oldKey = listings.calls[0].argv[2]
        session.open("apps")
        t.equal(session.rows[0].id, "other", "switch replaces clipboard immediately")
        session.open("clipboard")
        t.equal(listings.calls.length, 1, "reopen waits for the earlier listing")
        listings.finish(JSON.stringify([{ id: "1", label: "synthetic stale preview" }]))
        t.equal(session.rows.length, 0, "older preview remains hidden")
        t.equal(cleanup.detachedCalls[0].argv.join(" "), "fake-clipboard cleanup " + oldKey, "old listing gets cleaned")
        t.equal(listings.calls.length, 2, "current session refreshes after old work")
        t.verify(listings.calls[1].argv[2] !== oldKey, "reopened preview path is independent")
        t.equal(copies.calls.length, 0, "cancel never calls copy")
      },
      () => {
        listings.finish(JSON.stringify([
          { id: "4", label: "text\twith a tab" },
          { id: "2", label: "PNG image", detail: "1 KiB png 4x4", icon: "/a/b.png", preview: true }
        ]))
        t.equal(session.rows.map(row => row.id).join(","), "4,2", "source order retained")
        session.setQuery("png")
        t.equal(session.selectedId, "2", "image details are searchable")
        t.verify(session.rows[0].preview, "image row requests the large preview")
        clipboard.activate("999")
        t.equal(copies.calls.length, 0, "unlisted ID cannot be restored")
        session.activate()
        session.activate()
        t.equal(copies.calls.length, 1, "repeat activation does not start another restore")
        t.equal(copies.calls[0].argv.join(" "), "fake-clipboard restore 2", "restore passes just the ID")
        t.equal(copies.receivedInput, "", "clipboard bytes stay outside QML")
        copies.finish("", "synthetic expired entry stderr", 3, 0, false)
        t.verify(session.error.includes("unavailable"), "expired ID gives an actionable error")
        t.verify(!session.error.includes("synthetic"), "helper stderr remains private")
        session.activate()
        copies.finish("", "synthetic copy failure stderr", 4, 0, false)
        t.equal(session.error, "Could not restore the clipboard entry.", "copy error is safe to display")
      },
      () => {
        const key = listings.calls[1].argv[2]
        session.activate()
        copies.finish("")
        t.equal(session.modeName, "", "accepted restore dismisses clipboard")
        t.equal(clipboard.rows.length, 0, "close releases private row text")
        t.equal(cleanup.detachedCalls[1].argv.join(" "), "fake-clipboard cleanup " + key, "accepted restore cleans previews")
        session.open("clipboard")
        listings.finish("invalid synthetic JSON which is private")
        t.equal(session.error, "Could not read clipboard history.", "parse error is safe to display")
        t.equal(cleanup.detachedCalls.length, 3, "invalid result cleans previews")
        session.close()
      }
    ]
  }
}
