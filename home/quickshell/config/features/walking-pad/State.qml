import QtQuick
import Quickshell.Io

Item {
  id: state
  property bool connected: false
  property bool busy: false
  property bool fresh: false
  property bool speedFresh: false
  property var padState: null
  property var speed: null
  property var steps: null
  property string message: "Connect with the belt clear and remote nearby."
  readonly property bool running: connected && fresh && padState === 3
  readonly property bool canSpeed: running && speedFresh && speed !== null
  readonly property bool canStart: connected && fresh && (padState === 0 || padState === 10)
  readonly property string status: !connected ? "Disconnected" : !fresh ? "Waiting for pad" : ({0: "Ready", 1: "Stopped", 2: "Starting", 3: "Walking", 4: "Pausing", 6: "Standby", 10: "Paused"}[padState] || "Unknown")
  function send(action) {
    if (!process.running || busy) return
    busy = true
    process.write(action + "\n")
  }
  Process {
    id: process
    command: ["walking-pad-backend"]
    running: true
    stdinEnabled: true
    stdout: SplitParser {
      splitMarker: "\n"
      onRead: line => {
        try {
          const data = JSON.parse(line)
          state.connected = data.connected
          state.busy = data.busy
          state.fresh = data.fresh
          state.speedFresh = data.speedFresh
          state.padState = data.state
          state.speed = data.speed
          state.steps = data.steps
          if (data.message) state.message = data.message
        } catch (e) { state.message = "Invalid walking pad response" }
      }
    }
    onExited: (code, status) => {
      state.connected = false
      state.busy = false
      state.message = "Walking pad backend stopped. Rebuild and reload Quickshell."
    }
  }
}
