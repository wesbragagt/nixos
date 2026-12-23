import Quickshell
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../shared" as Shared

Rectangle {
  id: panel

  required property Session session
  readonly property color panelColor: "#0e131c"
  readonly property color inputColor: "#1b222e"
  readonly property color tileColor: "#1c2634"
  readonly property color selectionColor: "#223047"
  readonly property color textColor: "#e6eaf3"
  readonly property color secondaryColor: "#91a1b9"
  readonly property color accentColor: "#77b7ff"
  readonly property string textFamily: "sans-serif"
  readonly property string modeLabel: ({
    apps: "Applications", bookmarks: "Bookmarks", clipboard: "Clipboard",
    calculator: "Calculator", emoji: "Emoji"
  })[session.modeName] || "Results"
  readonly property string actionLabel: ({
    apps: "Launch", bookmarks: "Open", clipboard: "Copy",
    calculator: "Select", emoji: "Copy"
  })[session.modeName] || "Select"

  color: panelColor
  radius: 16

  component LauncherLabel: Shared.Label {
    font.family: "sans-serif"
  }

  function focusInput(): void { input.forceActiveFocus() }

  function iconSource(icon): string {
    if (!icon) return ""
    if (icon.startsWith("/"))
      return "file://" + icon.split("/").map(part => encodeURIComponent(part)).join("/")
    return Quickshell.iconPath(icon, true)
  }

  ColumnLayout {
    anchors.fill: parent
    anchors.margins: 16
    spacing: 8

    TextField {
      id: input
      objectName: "launcher-input"
      Layout.fillWidth: true
      Layout.preferredHeight: 52
      text: panel.session.query
      placeholderText: panel.session.modeName === "calculator" ? "Enter an expression" : "Search " + panel.modeLabel.toLowerCase() + "…"
      placeholderTextColor: "#aab6c8"
      color: panel.textColor
      font.family: panel.textFamily
      font.pixelSize: 16
      leftPadding: 38
      rightPadding: 58
      topPadding: 8
      bottomPadding: 8
      selectByMouse: true
      background: Rectangle { radius: 11; color: panel.inputColor }

      Text {
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        text: "\uf002"
        color: panel.secondaryColor
        font.family: Shared.Theme.fontFamily
        font.pixelSize: 15
      }
      Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 36
        height: 27
        radius: 5
        color: "transparent"
        border.color: "#394656"
        Text {
          anchors.centerIn: parent
          text: "ESC"
          color: panel.textColor
          font.family: panel.textFamily
          font.pixelSize: 12
        }
      }

      onTextEdited: panel.session.setQuery(text)
      onAccepted: panel.session.activate()
      Keys.onUpPressed: panel.session.move(-1)
      Keys.onDownPressed: panel.session.move(1)
      Keys.onEscapePressed: panel.session.close()
    }

    LauncherLabel {
      objectName: "launcher-section"
      Layout.fillWidth: true
      Layout.topMargin: 3
      Layout.bottomMargin: 3
      text: panel.modeLabel.toUpperCase()
      color: panel.secondaryColor
      font.pixelSize: 12
      textFormat: Text.PlainText
    }

    LauncherLabel {
      Layout.fillWidth: true
      visible: text !== ""
      text: panel.session.error || (panel.session.busy ? "Working…" : panel.session.rows.length ? "" : "No results")
      textFormat: Text.PlainText
      wrapMode: Text.Wrap
      color: panel.session.error ? Shared.Theme.pink : panel.secondaryColor
    }

    ListView {
      id: results
      objectName: "launcher-results"
      Layout.fillWidth: true
      Layout.fillHeight: true
      Layout.minimumHeight: 0
      clip: true
      spacing: 12
      model: panel.session.rows
      currentIndex: panel.session.selectedIndex
      onCurrentIndexChanged: {
        if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
      }

      delegate: Rectangle {
        id: entry
        required property var modelData
        readonly property bool selected: modelData.id === panel.session.selectedId
        width: ListView.view.width
        height: modelData.preview ? 112 : 58
        radius: 8
        color: selected ? panel.selectionColor : pointer.containsMouse ? panel.inputColor : "transparent"

        Rectangle {
          anchors.left: parent.left
          anchors.leftMargin: 8
          anchors.verticalCenter: parent.verticalCenter
          width: 3
          height: parent.height - 24
          radius: 2
          color: panel.accentColor
          visible: entry.selected
        }

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: 23
          anchors.rightMargin: 12
          spacing: 12

          Rectangle {
            visible: !!entry.modelData.icon || panel.session.modeName === "apps"
            Layout.preferredWidth: entry.modelData.preview ? 96 : 34
            Layout.preferredHeight: Layout.preferredWidth
            radius: 8
            color: panel.tileColor

            Image {
              id: logo
              objectName: "launcher-logo"
              anchors.fill: parent
              anchors.margins: entry.modelData.preview ? 0 : 6
              source: panel.iconSource(entry.modelData.icon)
              fillMode: Image.PreserveAspectFit
              asynchronous: !!entry.modelData.preview
              sourceSize: entry.modelData.preview ? Qt.size(96, 96) : Qt.size(-1, -1)
              cache: !entry.modelData.preview
              visible: status === Image.Ready
            }
            Image {
              id: fallbackLogo
              objectName: "launcher-fallback-logo"
              visible: panel.session.modeName === "apps" && (logo.status === Image.Null || logo.status === Image.Error)
              anchors.fill: parent
              anchors.margins: 6
              source: visible ? panel.iconSource("applications-other") : ""
              fillMode: Image.PreserveAspectFit
            }
            Text {
              anchors.centerIn: parent
              visible: fallbackLogo.visible && fallbackLogo.status !== Image.Ready
              text: "\uf009"
              color: panel.secondaryColor
              font.family: Shared.Theme.fontFamily
              font.pixelSize: 15
            }
          }

          ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            LauncherLabel {
              objectName: "launcher-name"
              Layout.fillWidth: true
              text: entry.modelData.label
              color: panel.textColor
              font.pixelSize: 16
              elide: Text.ElideRight
              textFormat: Text.PlainText
            }
            LauncherLabel {
              Layout.fillWidth: true
              visible: text !== ""
              text: entry.modelData.detail ?? ""
              color: panel.secondaryColor
              font.pixelSize: 13
              elide: Text.ElideRight
              textFormat: Text.PlainText
            }
          }
          LauncherLabel {
            text: "↵"
            visible: entry.selected
            color: panel.accentColor
            font.pixelSize: 15
          }
        }
        MouseArea {
          id: pointer
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: panel.session.activate(entry.modelData.id)
        }
      }
    }

    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 1
      color: "#2a3442"
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: 8
      LauncherLabel {
        objectName: "launcher-hints"
        Layout.fillWidth: true
        text: "↑ ↓ Navigate   ↵ " + panel.actionLabel
        color: panel.secondaryColor
        font.pixelSize: 13
        elide: Text.ElideRight
      }
      LauncherLabel {
        objectName: "launcher-count"
        text: panel.session.rows.length + (panel.session.rows.length === 1 ? " result" : " results")
        color: panel.secondaryColor
        font.pixelSize: 13
      }
    }
  }
}
