import QtQuick
import Quickshell
import Quickshell.Hyprland
QtObject {
  readonly property string switcher: Quickshell.env("PAIRED_WORKSPACE_BIN") ?? ""
  readonly property string lgDescription: Quickshell.env("PAIRED_WORKSPACE_LG") ?? ""
  readonly property bool paired: switcher !== "" && isDockPair(Hyprland.monitors.values)
  readonly property var desktops: Array.from({length: 9}, (_, index) => ({ name: String(index + 1) }))
  readonly property var workspaces: paired ? desktops : Hyprland.workspaces
  readonly property var focusedWorkspace: {
    const workspace = Hyprland.focusedWorkspace
    if (!paired || !workspace) return workspace
    const number = workspace.id >= 101 && workspace.id <= 109 ? workspace.id - 100 : workspace.id
    return desktops[number - 1] ?? null
  }

  function isDockPair(monitors) {
    const outputs = monitors.filter(monitor => (monitor.lastIpcObject?.mirrorOf ?? "none") === "none")
    return outputs.length === 2 && outputs.some(monitor => monitor.name === "eDP-1")
      && outputs.some(monitor => monitor.description === lgDescription)
  }

  function activate(workspace) {
    if (paired)
      Hyprland.dispatch("exec " + switcher + " switch " + workspace.name)
    else
      workspace.activate()
  }
}
