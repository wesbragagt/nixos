import QtQuick
import Quickshell
import "../../shared" as Shared

QtObject {
  id: bookmarks

  property string path: (Quickshell.env("HOME") || "") + "/notes-live-sync/areas/bookmarks/bookmarks.md"
  property string reader: "cat"
  property string browser: "xdg-open"
  property var readRunner: Shared.CommandRunner {}
  property var launchRunner: Shared.CommandRunner {}
  property var rows: []
  property string error: ""
  readonly property bool busy: internal.session !== null && (internal.pending || readRunner.busy)
  signal accepted(int token)

  function open(token): void {
    internal.session = token
    rows = []
    error = ""
    internal.pending = true
    refresh()
  }

  function close(): void {
    internal.session = null
    internal.pending = false
    rows = []
    error = ""
  }

  function queryChanged(text): void {}

  function refresh(): void {
    if (!internal.pending || readRunner.busy) return
    internal.pending = false
    internal.readSession = internal.session
    if (!readRunner.start([reader, path])) {
      internal.readSession = null
      error = "Unable to read bookmarks: " + path
    }
  }

  function activate(id): void {
    if (internal.session === null || busy || launchRunner.busy) return
    const row = rows.find(item => item.id === id)
    if (!row) return
    const request = internal.session
    accepted(request)
    launchRunner.launchDetached([browser, row.detail])
  }

  property QtObject internal: QtObject {
    property var session: null
    property var readSession: null
    property bool pending: false
  }

  property Connections readSignals: Connections {
    target: bookmarks.readRunner
    function onCompleted(result) {
      const request = internal.readSession
      internal.readSession = null
      if (request !== null && request === internal.session) {
        if (result.failedToStart || result.exitCode !== 0 || result.exitStatus !== 0) {
          bookmarks.error = "Unable to read bookmarks: " + bookmarks.path
        } else {
          const entries = []
          result.stdout.split("\n").forEach((line, index) => {
            const fields = line.split("|")
            const url = (fields[0] || "").trim()
            const label = (fields[1] || "").trim()
            if (/^https?:\/\//.test(url) && label)
              entries.push({ id: String(index), label: label, detail: url, icon: "bookmarks-organize" })
          })
          bookmarks.rows = entries
          bookmarks.error = entries.length ? "" : "No bookmarks found."
        }
      }
      bookmarks.refresh()
    }
  }
}
