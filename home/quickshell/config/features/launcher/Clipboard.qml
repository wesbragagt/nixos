import Quickshell
import QtQuick
import "../../shared" as Shared

QtObject {
  id: clipboard

  property string helper: Quickshell.env("QUICKSHELL_CLIPBOARD_HELPER") ?? ""
  property var listRunner: Shared.CommandRunner {}
  property var copyRunner: Shared.CommandRunner {}
  property var cleanupRunner: Shared.CommandRunner {}

  readonly property var rows: state.rows
  readonly property bool busy: state.listToken !== -1 || state.copyToken !== -1
  readonly property string error: state.error
  signal accepted(int token)

  function open(token): void {
    state.token = token
    state.error = ""
    refresh()
  }

  function close(): void {
    state.token = -1
    state.rows = []
    state.error = ""
    cleanup(state.previewKey)
    state.previewKey = ""
  }

  function queryChanged(text): void {}

  function activate(id): void {
    if (state.token === -1 || busy || !rows.some(row => row.id === id)) return
    state.error = ""
    state.copyToken = state.token
    if (!copyRunner.start([helper, "restore", id])) {
      state.copyToken = -1
      state.error = "Could not restore the clipboard entry."
    }
  }

  function refresh(): void {
    if (state.token === -1 || state.listToken !== -1 || listRunner.busy) return
    if (helper === "") {
      state.error = "Clipboard history helper is unavailable."
      return
    }
    state.listToken = state.token
    state.listKey = [Date.now(), Math.random().toString(36).slice(2), state.token].join("-")
    if (!listRunner.start([helper, "list", state.listKey]))
      finishList({ failedToStart: true })
  }

  function cleanup(key): void {
    if (key !== "") cleanupRunner.launchDetached([helper, "cleanup", key])
  }

  function finishList(result): void {
    const token = state.listToken
    const key = state.listKey
    state.listToken = -1
    state.listKey = ""
    if (token === -1) return
    if (state.token !== token) {
      cleanup(key)
      refresh()
      return
    }
    try {
      if (!result.failedToStart && result.exitCode === 0 && result.exitStatus === 0) {
        const entries = JSON.parse(result.stdout)
        if (Array.isArray(entries)) {
          state.previewKey = key
          state.rows = entries
          return
        }
      }
    } catch (_) {
      // Parser exceptions can include clipboard text.
    }
    cleanup(key)
    state.error = "Could not read clipboard history."
  }

  property QtObject state: QtObject {
    property int token: -1
    property int listToken: -1
    property int copyToken: -1
    property string previewKey: ""
    property string listKey: ""
    property var rows: []
    property string error: ""
  }

  property Connections listSignals: Connections {
    target: clipboard.listRunner
    function onCompleted(result) { clipboard.finishList(result) }
  }

  property Connections copySignals: Connections {
    target: clipboard.copyRunner
    function onCompleted(result) {
      const token = state.copyToken
      state.copyToken = -1
      if (token === -1 || token !== state.token) return
      if (!result.failedToStart && result.exitCode === 0 && result.exitStatus === 0)
        clipboard.accepted(token)
      else
        state.error = result.exitCode === 3
          ? "Clipboard entry is unavailable. Reopen clipboard history to refresh."
          : "Could not restore the clipboard entry."
    }
  }

  Component.onDestruction: {
    cleanup(state.previewKey)
    cleanup(state.listKey)
  }
}
