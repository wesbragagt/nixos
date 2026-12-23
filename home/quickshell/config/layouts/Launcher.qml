import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "../features/launcher" as Launcher
import "LauncherScreen.js" as LauncherScreen

PanelWindow {
  id: window

  required property Launcher.Session session
  property var screens: Quickshell.screens
  property string focusedScreenName: Hyprland.focusedMonitor?.name ?? ""

  property string targetScreenName: ""

  visible: session.modeName !== ""
  color: "transparent"
  implicitWidth: Math.max(1, Math.min(734, screen ? screen.width - 32 : 734))
  implicitHeight: Math.max(1, Math.min(660, screen ? screen.height - 32 : 660))
  anchors { top: false; bottom: false; left: false; right: false }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "launcher"
  WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  function open(name): bool {
    if (!session.hasMode(name)) return false
    const target = LauncherScreen.choose(screens, focusedScreenName)
    if (!target) return false
    targetScreenName = target.name
    screen = target
    session.open(name)
    const token = session.token
    Qt.callLater(() => {
      if (visible && token === session.token) panel.focusInput()
    })
    return true
  }

  onScreensChanged: {
    if (visible && !screens.some(candidate => candidate.name === targetScreenName)) session.close()
  }

  IpcHandler {
    target: "launcher"
    function open(mode: string): bool { return window.open(mode) }
  }

  Connections {
    target: window.session
    function onModeNameChanged() {
      entrance.stop()
      panel.opacity = 0
      panel.scale = 0.97
      lift.y = 8
      if (window.session.modeName !== "") entrance.start()
    }
  }

  ParallelAnimation {
    id: entrance
    NumberAnimation { target: panel; property: "opacity"; to: 1; duration: 220; easing.type: Easing.OutCubic }
    NumberAnimation { target: panel; property: "scale"; to: 1; duration: 220; easing.type: Easing.OutCubic }
    NumberAnimation { target: lift; property: "y"; to: 0; duration: 220; easing.type: Easing.OutCubic }
  }

  Launcher.Panel {
    id: panel
    anchors.fill: parent
    session: window.session
    opacity: 0
    scale: 0.97
    transformOrigin: Item.Center
    transform: Translate { id: lift; y: 8 }
  }
}
