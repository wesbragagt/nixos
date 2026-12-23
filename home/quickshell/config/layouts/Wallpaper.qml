import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "../features/wallpaper" as Wallpaper

PanelWindow {
  id: panel
  required property var featureState
  property var selectedScreen: null

  visible: false
  screen: selectedScreen
  color: "transparent"
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "wallpaper-picker"
  WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  function toggle(): void {
    if (visible) {
      visible = false
      return
    }
    const screens = Quickshell.screens
    if (screens.length === 0) return
    const monitor = Hyprland.focusedMonitor
    selectedScreen = (monitor && screens.find(item => item.name === monitor.name)) || screens[0]
    widget.prepare()
    visible = true
    Qt.callLater(() => { if (panel.visible) widget.focusGrid() })
  }

  onVisibleChanged: if (!visible) featureState.hover("")
  onSelectedScreenChanged: if (!selectedScreen) visible = false

  IpcHandler {
    target: "wallpaper"
    function toggle(): void { panel.toggle() }
  }

  Rectangle {
    anchors.fill: parent
    color: "#a0101827"
    MouseArea {
      anchors.fill: parent
      onClicked: panel.visible = false
    }
  }

  Wallpaper.Widget {
    id: widget
    anchors.centerIn: parent
    width: Math.min(904, parent.width - 32)
    height: Math.min(536, parent.height - 32)
    featureState: panel.featureState
    onCloseRequested: panel.visible = false
  }
}
