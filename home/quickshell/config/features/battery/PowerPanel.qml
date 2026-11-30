import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../shared" as Shared

PopupWindow {
  id: panel
  required property var featureState
  required property var hostWindow
  implicitWidth: hostWindow ? Math.min(440, hostWindow.width - 16) : 440
  implicitHeight: content.implicitHeight + 32
  color: "transparent"
  anchor.edges: Edges.Top | Edges.Left
  anchor.gravity: Edges.Bottom | Edges.Right
  anchor.adjustment: PopupAdjustment.SlideX | PopupAdjustment.FlipY

  onVisibleChanged: {
    if (visible) {
      featureState.refresh()
      featureState.refreshProfile()
      focusTimer.start()
    } else {
      focusTimer.stop()
      focusGrab.active = false
    }
  }

  HyprlandFocusGrab {
    id: focusGrab
    windows: panel.hostWindow ? [panel, panel.hostWindow] : []
    onCleared: panel.visible = false
  }
  Timer {
    id: focusTimer
    interval: 150
    onTriggered: if (panel.visible) {
      focusGrab.active = true
      closeButton.forceActiveFocus()
    }
  }

  component ControlButton: Button {
    id: control
    property bool selected: false
    property bool outlined: false
    implicitHeight: 36
    hoverEnabled: true
    contentItem: Shared.Label {
      text: control.text
      font.pixelSize: control.outlined ? Shared.Theme.headingFontSize : Shared.Theme.fontSize
      color: control.selected ? Shared.Theme.block : control.enabled ? Shared.Theme.foreground : Shared.Theme.placeholder
      horizontalAlignment: Text.AlignHCenter
    }
    background: Rectangle {
      radius: 6
      color: control.selected ? Shared.Theme.launcher : control.down ? Shared.Theme.pressed : control.hovered ? Shared.Theme.hover : control.outlined ? Shared.Theme.surface : "transparent"
      border.color: control.visualFocus ? Shared.Theme.foreground : control.outlined ? Shared.Theme.hover : "transparent"
    }
  }

  component Card: Rectangle {
    color: Shared.Theme.surface
    border.color: Shared.Theme.hover
    radius: 10
    Layout.fillWidth: true
  }

  Rectangle {
    anchors.fill: parent
    color: Shared.Theme.block
    border.color: Shared.Theme.hover
    radius: 12
    Keys.onEscapePressed: panel.visible = false

    ColumnLayout {
      id: content
      anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
      spacing: 12

      RowLayout {
        Layout.fillWidth: true
        Shared.Label {
          Layout.fillWidth: true
          text: "Power"
          color: Shared.Theme.launcher
          font.pixelSize: Shared.Theme.headingFontSize + 2
          font.bold: true
        }
        ControlButton {
          id: closeButton
          Layout.preferredWidth: 36
          outlined: true
          text: "×"
          Accessible.name: "Close Power panel"
          onClicked: panel.visible = false
        }
      }

      Card {
        implicitHeight: batteryDetails.implicitHeight + 28
        ColumnLayout {
          id: batteryDetails
          anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
          spacing: 8
          Shared.Label { text: "Battery"; font.bold: true; font.pixelSize: Shared.Theme.iconFontSize }
          RowLayout {
            spacing: 10
            Shared.Label { text: "\uf240"; color: Shared.Theme.placeholder }
            Shared.Label {
              text: panel.featureState.capacity + "%"
              font.pixelSize: 22
              font.bold: true
            }
            Shared.Label { text: panel.featureState.status; color: Shared.Theme.placeholder }
          }
          Rectangle {
            Layout.fillWidth: true
            implicitHeight: 7
            radius: height / 2
            color: Shared.Theme.inputBackground
            Rectangle {
              width: parent.width * Math.max(0, panel.featureState.capacity) / 100
              height: parent.height
              radius: parent.radius
              color: Shared.Theme.launcher
            }
          }
          Shared.Label {
            visible: panel.featureState.remainingTime !== ""
            text: "\uf017  About " + panel.featureState.remainingTime + (panel.featureState.charging ? " until full" : " remaining")
            color: Shared.Theme.placeholder
          }
          Shared.Label {
            visible: Number.isFinite(panel.featureState.watts)
            text: "\uf0e7  " + panel.featureState.watts.toFixed(1) + " W"
            color: Shared.Theme.placeholder
          }
        }
      }

      Card {
        implicitHeight: profileDetails.implicitHeight + 28
        ColumnLayout {
          id: profileDetails
          anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
          spacing: 8
          Shared.Label { text: "Power profile"; font.bold: true; font.pixelSize: Shared.Theme.iconFontSize }
          Rectangle {
            Layout.fillWidth: true
            visible: profiles.count > 0
            implicitHeight: 40
            radius: 8
            color: Shared.Theme.inputBackground
            RowLayout {
              anchors.fill: parent
              anchors.margins: 2
              spacing: 2
              uniformCellSizes: true
              Repeater {
                id: profiles
                model: panel.featureState.profileChoices
                ControlButton {
                  required property string modelData
                  readonly property var names: ({ "low-power": "\uf06c  Power Saver", balanced: "\uf24e  Balanced", performance: "\uf0e4  Performance" })
                  Layout.fillWidth: true
                  Layout.fillHeight: true
                  text: names[modelData] || modelData
                  selected: modelData === panel.featureState.profile
                  enabled: !panel.featureState.profileBusy
                  onClicked: panel.featureState.selectProfile(modelData)
                }
              }
            }
          }
          Shared.Label {
            Layout.fillWidth: true
            color: panel.featureState.profileError ? Shared.Theme.pink : Shared.Theme.placeholder
            wrapMode: Text.WordWrap
            text: panel.featureState.profileError || (profiles.count ? "Firmware setting · may reset when power changes" : "Firmware profiles unavailable")
          }
        }
      }
    }
  }
}
