import QtQuick
import Quickshell
import "../../shared" as Shared

QtObject {
  id: emoji

  property string dataPath: Quickshell.env("QUICKSHELL_EMOJI_DATA") || ""
  property string copyProgram: Quickshell.env("QUICKSHELL_WL_COPY") || "wl-copy"
  property var dataRunner: Shared.CommandRunner {}
  property var copyRunner: Shared.CommandRunner {}
  property var rows: []
  property string error: ""
  readonly property bool busy: internal.session !== null && (internal.pending || dataRunner.busy || copyRunner.busy)
  signal accepted(int token)

  function open(token): void {
    internal.session = token
    rows = []
    error = ""
    internal.pending = true
    load()
  }

  function close(): void {
    internal.session = null
    internal.pending = false
    rows = []
    error = ""
  }

  function queryChanged(text): void {}

  function load(): void {
    if (!internal.pending || dataRunner.busy) return
    internal.pending = false
    internal.loading = internal.session
    if (!dataPath || !dataRunner.start(["cat", dataPath])) {
      internal.loading = null
      error = "Could not load emoji data. Reopen the launcher to retry."
    }
  }

  function activate(id): void {
    if (internal.session === null || busy) return
    const row = rows.find(item => item.id === id)
    if (!row) return
    internal.copying = internal.session
    error = ""
    if (!copyRunner.start([copyProgram], row.glyph)) {
      internal.copying = null
      error = "Could not copy emoji. Try again."
    }
  }

  property QtObject internal: QtObject {
    property var session: null
    property var loading: null
    property var copying: null
    property bool pending: false
  }

  property Connections dataSignals: Connections {
    target: emoji.dataRunner
    function onCompleted(result) {
      const token = internal.loading
      internal.loading = null
      if (token !== null && token === internal.session) {
        if (result.failedToStart || result.exitCode !== 0 || result.exitStatus !== 0) {
          emoji.error = "Could not load emoji data. Reopen the launcher to retry."
        } else {
          const parsed = []
          const lines = result.stdout.split("\n")
          for (let index = 0; index < lines.length; index++) {
            const fields = lines[index].split("\t")
            if (fields.length < 5 || !fields[0] || !fields[3]) continue
            parsed.push({ id: String(index), glyph: fields[0], label: fields[0] + "  " + fields[3], searchText: fields[4] })
          }
          emoji.rows = parsed
          if (!parsed.length) emoji.error = "Could not load emoji data. Reopen the launcher to retry."
        }
      }
      emoji.load()
    }
  }

  property Connections copySignals: Connections {
    target: emoji.copyRunner
    function onCompleted(result) {
      const token = internal.copying
      internal.copying = null
      if (token === null || token !== internal.session) return
      if (result.failedToStart || result.exitCode !== 0 || result.exitStatus !== 0)
        emoji.error = "Could not copy emoji. Try again."
      else
        emoji.accepted(token)
    }
  }
}
