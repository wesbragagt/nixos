import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../shared" as Shared

PanelWindow {
  id: panel
  visible: false
  color: "transparent"
  implicitWidth: 440
  implicitHeight: 390
  anchors { top: false; bottom: false; left: false; right: false }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "color-picker"
  WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  readonly property string rawHex: input.text.trim().replace(/^#/, "")
  readonly property bool validHex: /^(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.test(rawHex)
  readonly property string hex: !validHex ? "" : "#" + (rawHex.length === 3
    ? rawHex.split("").map(function(c) { return c + c }).join("") : rawHex).toUpperCase()
  readonly property color selectedColor: validHex ? hex : "#131c30"
  readonly property string rgb: validHex ? Math.round(selectedColor.r * 255) + ", " + Math.round(selectedColor.g * 255) + ", " + Math.round(selectedColor.b * 255) : "—"
  readonly property string hsl: validHex ? Math.round(selectedColor.hslHue < 0 ? 0 : selectedColor.hslHue * 360) + "°, " + Math.round(selectedColor.hslSaturation * 100) + "%, " + Math.round(selectedColor.hslLightness * 100) + "%" : "—"

  function pick(): void {
    if (picker.busy) return
    visible = false
    picker.start([Quickshell.env("COLORPICKER_BIN"), "--format=hex"])
  }

  Shared.CommandRunner {
    id: picker
    onCompleted: result => {
      const value = result.stdout.trim()
      if (!result.failedToStart && result.exitCode === 0 && /^#[0-9a-fA-F]{6}$/.test(value)) {
        input.text = value
        panel.open()
      }
    }
  }
  function open(): void {
    const screens = Quickshell.screens
    if (!screens.length) return
    let target = screens[0]
    const monitor = Hyprland.focusedMonitor
    for (let i = 0; monitor && i < screens.length; i++) {
      if (screens[i].name === monitor.name) target = screens[i]
    }
    screen = target
    visible = true
    Qt.callLater(function() { input.forceActiveFocus(); input.selectAll() })
  }

  IpcHandler {
    target: "colorpicker"
    function open(): void { panel.open() }
    function pick(): void { panel.pick() }
  }

  Rectangle {
    anchors.fill: parent
    radius: 16
    color: Shared.Theme.block
    border.color: Shared.Theme.hover
    border.width: 1

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: 24
      spacing: 14

      RowLayout {
        Layout.fillWidth: true
        ColumnLayout {
          spacing: 2
          Shared.Label { text: "COLORPICKER"; color: Shared.Theme.launcher; font.bold: true; font.letterSpacing: 2 }
          Shared.Label { text: "Hex value inspector"; font.pixelSize: 20; font.bold: true }
        }
        Item { Layout.fillWidth: true }
        Button {
          text: "×"
          onClicked: panel.visible = false
          contentItem: Text { text: parent.text; color: Shared.Theme.foreground; font.pixelSize: 20; horizontalAlignment: Text.AlignHCenter }
          background: Rectangle { radius: 6; color: parent.hovered ? Shared.Theme.hover : "transparent" }
        }
      }

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 100
        radius: 9
        color: panel.selectedColor
        border.color: Shared.Theme.hover
        Shared.Label {
          anchors.centerIn: parent
          visible: !panel.validHex
          text: "Enter a hex color"
          color: Shared.Theme.placeholder
        }
      }

      TextField {
        id: input
        Layout.fillWidth: true
        text: "#89BFD4"
        placeholderText: "#RRGGBB or #RGB"
        selectByMouse: true
        color: Shared.Theme.foreground
        font.family: Shared.Theme.fontFamily
        font.pixelSize: 17
        background: Rectangle { radius: 7; color: Shared.Theme.inputBackground; border.color: input.activeFocus ? Shared.Theme.launcher : Shared.Theme.hover }
        Keys.onEscapePressed: panel.visible = false
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: 24
        ColumnLayout {
          Layout.fillWidth: true
          spacing: 3
          Shared.Label { text: "RGB"; color: Shared.Theme.muted; font.bold: true }
          Shared.Label { text: panel.rgb }
        }
        ColumnLayout {
          Layout.fillWidth: true
          spacing: 3
          Shared.Label { text: "HSL"; color: Shared.Theme.muted; font.bold: true }
          Shared.Label { text: panel.hsl }
        }
      }
      Button {
        Layout.fillWidth: true
        text: "Pick screen color"
        onClicked: panel.pick()
        contentItem: Text { text: parent.text; color: Shared.Theme.foreground; font.family: Shared.Theme.fontFamily; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
        background: Rectangle { radius: 7; color: parent.hovered ? Shared.Theme.hover : Shared.Theme.surface }
      }
      Shared.Label { text: panel.validHex ? "3 or 6 hex digits · Esc to close" : "Use 3 or 6 hexadecimal digits"; color: panel.validHex ? Shared.Theme.muted : Shared.Theme.pink }
    }
  }
}
