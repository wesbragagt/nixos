import QtQuick
import "../../shared" as Shared

Item {
  id: state

  property var listRunner: Shared.CommandRunner {}
  property var applyRunner: Shared.CommandRunner {}
  property var rotationRunner: Shared.CommandRunner {}
  property var previewRunner: Shared.CommandRunner {}

  property var entries: []
  property var previews: ({})
  property string listError: ""
  property string applyError: ""
  property string rotationError: ""
  property string applyingPath: ""
  property bool rotationKnown: false
  property bool rotationEnabled: false
  property string rotationAction: ""
  property string hoveredPath: ""
  property string renderingPath: ""
  property int listRevision: 0
  property int renderingRevision: 0

  readonly property bool loading: listRunner.busy
  readonly property bool applying: applyRunner.busy
  readonly property bool rotationBusy: rotationRunner.busy
  signal applied(string path)

  function refresh() {
    listError = ""
    applyError = ""
    rotationError = ""
    listRunner.start(["wallpaper-list"])
    if (!rotationBusy) readRotation()
  }

  function apply(path) {
    if (applying || !entries.some(entry => entry.path === path)) return false
    applyError = ""
    applyingPath = path
    return applyRunner.start(["wallpaper-set", path])
  }

  function readRotation() {
    rotationAction = "status"
    rotationRunner.start(["systemctl", "--user", "is-active", "wallpaper-random.timer"])
  }

  function toggleRotation() {
    if (rotationBusy || !rotationKnown) return
    rotationError = ""
    rotationAction = rotationEnabled ? "stop" : "start"
    rotationRunner.start(["systemctl", "--user", rotationAction, "wallpaper-random.timer"])
  }

  function hover(path) {
    hoveredPath = path
    loadHoveredPreview()
  }

  function leave(path) {
    if (hoveredPath === path) hoveredPath = ""
  }

  function loadHoveredPreview() {
    if (previewRunner.busy || !hoveredPath || previews[hoveredPath]) return
    const entry = entries.find(item => item.path === hoveredPath)
    if (!entry || !entry.animated || entry.preview) return
    renderingPath = entry.path
    renderingRevision = listRevision
    previewRunner.start(["wallpaper-preview", renderingPath])
  }

  Connections {
    target: state.listRunner
    function onCompleted(result) {
      state.listRevision++
      state.previews = ({})
      try {
        if (result.exitCode !== 0) throw new Error("Could not list wallpapers.")
        const items = JSON.parse(result.stdout)
        if (!Array.isArray(items)) throw new Error("Invalid wallpaper list.")
        state.entries = items.filter(item => item && typeof item.path === "string"
          && item.path.startsWith("/") && typeof item.name === "string")
      } catch (error) {
        state.entries = []
        state.listError = error.message
      }
    }
  }

  Connections {
    target: state.applyRunner
    function onCompleted(result) {
      const path = state.applyingPath
      state.applyingPath = ""
      if (result.exitCode === 0) state.applied(path)
      else state.applyError = "Could not apply wallpaper."
    }
  }

  Connections {
    target: state.rotationRunner
    function onCompleted(result) {
      if (state.rotationAction !== "status") {
        if (result.exitCode !== 0) state.rotationError = "Could not change automatic rotation."
        state.readRotation()
        return
      }
      const status = result.stdout.trim()
      state.rotationKnown = status === "active" || status === "inactive"
      state.rotationEnabled = status === "active"
      if (!state.rotationKnown) state.rotationError = "Could not read automatic rotation status."
    }
  }

  Connections {
    target: state.previewRunner
    function onCompleted(result) {
      const path = state.renderingPath
      state.renderingPath = ""
      const url = result.stdout.trim()
      const current = state.renderingRevision === state.listRevision
      if (current && result.exitCode === 0 && url.startsWith("file://"))
        state.previews = Object.assign({}, state.previews, { [path]: url })
      if (!current || state.hoveredPath !== path) state.loadHoveredPreview()
    }
  }
}
