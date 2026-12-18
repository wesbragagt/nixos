import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../shared" as Shared

Shared.Badge {
  id: widget
  required property var featureState
  required property var popupHostWindow
  readonly property bool focusRequired: popup.visible
  icon: "WALK"
  accent: featureState.connected ? Shared.Theme.green : Shared.Theme.muted
  value: featureState.running && featureState.speedFresh ? (featureState.speed / 1.609344).toFixed(1) : ""
  MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: popup.visible = !popup.visible }
  PopupWindow {
    id: popup
    anchor.window: widget.popupHostWindow
    anchor.rect.x: Math.max(0, Math.min(widget.popupHostWindow.width - width - 14, widget.mapToItem(widget.popupHostWindow.contentItem, 0, 0).x))
    anchor.rect.y: widget.popupHostWindow.height + 8
    implicitWidth: 340
    implicitHeight: content.implicitHeight + 36
    color: "transparent"
    onVisibleChanged: { if (visible) focusTimer.start(); else grab.active = false }
    HyprlandFocusGrab { id: grab; windows: [popup, widget.popupHostWindow]; onCleared: popup.visible = false }
    Timer { id: focusTimer; interval: 150; onTriggered: if (popup.visible) grab.active = true }
    component PadButton: Button {
      id: control
      property bool primary: false
      implicitHeight: 38
      contentItem: Text {
        text: control.text; color: !control.enabled ? Shared.Theme.muted : control.primary ? Shared.Theme.block : Shared.Theme.foreground
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        font { family: Shared.Theme.fontFamily; pixelSize: 11; bold: true }
      }
      background: Rectangle {
        radius: 7
        color: !control.enabled ? Shared.Theme.inputBackground : control.primary ? Shared.Theme.green : control.down ? Shared.Theme.pressed : control.hovered ? Shared.Theme.hover : Shared.Theme.surface
        border.color: control.primary && control.enabled ? Shared.Theme.green : Shared.Theme.hover
      }
    }
    Rectangle {
      anchors.fill: parent; radius: 14; color: Shared.Theme.block; border.color: Shared.Theme.hover
      ColumnLayout {
        id: content
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
        spacing: 12
        RowLayout {
          Layout.fillWidth: true
          Text { text: "WALKING PAD"; color: Shared.Theme.muted; font { family: Shared.Theme.fontFamily; pixelSize: 10; bold: true; letterSpacing: 1.5 } Layout.fillWidth: true }
          Text { text: widget.featureState.status.toUpperCase(); color: widget.featureState.connected ? Shared.Theme.green : Shared.Theme.muted; font { family: Shared.Theme.fontFamily; pixelSize: 10; bold: true } }
          PadButton { text: "×"; implicitWidth: 32; implicitHeight: 28; onClicked: popup.visible = false }
        }
        Rectangle {
          Layout.fillWidth: true; implicitHeight: 108; radius: 10; color: Shared.Theme.inputBackground
          Column {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 18 }
            spacing: 2
            Text { text: widget.featureState.speedFresh && widget.featureState.speed !== null ? (widget.featureState.speed / 1.609344).toFixed(1) : "--.-"; color: Shared.Theme.foreground; font { family: Shared.Theme.fontFamily; pixelSize: 40; bold: true } }
            Text { text: "MILES PER HOUR"; color: Shared.Theme.muted; font { family: Shared.Theme.fontFamily; pixelSize: 10; letterSpacing: 1 } }
          }
          Column {
            anchors { right: parent.right; bottom: parent.bottom; margins: 18 }
            spacing: 3
            Text { text: widget.featureState.fresh && widget.featureState.steps !== null ? widget.featureState.steps : "--"; color: Shared.Theme.foreground; font { family: Shared.Theme.fontFamily; pixelSize: 22; bold: true } }
            Text { text: "STEPS"; color: Shared.Theme.muted; font { family: Shared.Theme.fontFamily; pixelSize: 10; letterSpacing: 1 } }
          }
        }
        PadButton { Layout.fillWidth: true; text: widget.featureState.connected ? "Disconnect" : "Connect walking pad"; enabled: !widget.featureState.busy; onClicked: widget.featureState.send(widget.featureState.connected ? "disconnect" : "connect") }
        RowLayout {
          Layout.fillWidth: true; spacing: 6
          PadButton { text: "−"; Layout.preferredWidth: 42; enabled: widget.featureState.canSpeed && !widget.featureState.busy; onClicked: widget.featureState.send("slower") }
          PadButton { text: "Start / resume"; primary: true; Layout.fillWidth: true; enabled: widget.featureState.canStart && !widget.featureState.busy; onClicked: widget.featureState.send("start") }
          PadButton { text: "+"; Layout.preferredWidth: 42; enabled: widget.featureState.canSpeed && !widget.featureState.busy; onClicked: widget.featureState.send("faster") }
        }
        RowLayout {
          Layout.fillWidth: true; spacing: 6
          PadButton { text: "Pause"; Layout.fillWidth: true; enabled: widget.featureState.running && !widget.featureState.busy; onClicked: widget.featureState.send("pause") }
          PadButton { text: "Stop workout"; Layout.fillWidth: true; enabled: widget.featureState.connected && !widget.featureState.busy; onClicked: widget.featureState.send("stop") }
        }
        Text { Layout.fillWidth: true; text: widget.featureState.message; color: Shared.Theme.muted; wrapMode: Text.Wrap; font { family: Shared.Theme.fontFamily; pixelSize: 10 } lineHeight: 1.3 }
      }
    }
  }
}
