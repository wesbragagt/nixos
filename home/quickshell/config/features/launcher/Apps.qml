import QtQuick
import Quickshell
import "../../shared" as Shared

QtObject {
  id: apps

  property string catalogProgram: Quickshell.env("QUICKSHELL_APPS_BIN") || "launcher-apps"
  property string profileProgram: "chromium-profile"
  property string desktopProgram: "gtk-launch"
  property var catalogRunner: Shared.CommandRunner {}
  property var launchRunner: Shared.CommandRunner {}

  property var rows: []
  property string error: ""
  readonly property bool busy: internal.session !== null && (internal.refreshPending || catalogRunner.busy)
  signal accepted(int token)

  function open(token): void {
    internal.session = token
    rows = []
    error = ""
    internal.refreshPending = true
    refresh()
  }

  function close(): void {
    internal.session = null
    internal.refreshPending = false
    rows = []
    error = ""
  }

  function queryChanged(text): void {}

  function activate(id): void {
    if (internal.session === null || busy || launchRunner.busy || !rows.some(row => row.id === id)) return
    const request = internal.session
    const prefix = "chromium-profile:"
    const profile = id.startsWith(prefix)
    const value = profile ? id.slice(prefix.length) : id.slice(0, -".desktop".length)
    const args = [profile ? profileProgram : desktopProgram]
    if (value.startsWith("-")) args.push("--")
    args.push(value)

    // Use the catalog runner to serialize a frequency update with the next scan.
    catalogRunner.start([catalogProgram, "bump", id])
    accepted(request)
    launchRunner.launchDetached(args)
  }

  function refresh(): void {
    if (!internal.refreshPending || catalogRunner.busy) return
    internal.refreshPending = false
    internal.listing = internal.session
    if (!catalogRunner.start([catalogProgram, "list", profileProgram])) {
      internal.listing = null
      error = "Could not read applications. Reopen the launcher to retry."
    }
  }

  property QtObject internal: QtObject {
    property var session: null
    property var listing: null
    property bool refreshPending: false
  }

  property Connections catalogSignals: Connections {
    target: apps.catalogRunner
    function onCompleted(result) {
      const request = internal.listing
      internal.listing = null
      if (request !== null && request === internal.session) {
        try {
          if (result.failedToStart || result.exitCode !== 0 || result.exitStatus !== 0)
            throw new Error()
          const decoded = JSON.parse(result.stdout)
          if (!Array.isArray(decoded)) throw new Error()
          apps.rows = decoded
        } catch (_) {
          apps.error = "Could not read applications. Reopen the launcher to retry."
        }
      }
      apps.refresh()
    }
  }
}
