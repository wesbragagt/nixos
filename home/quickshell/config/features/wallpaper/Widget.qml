import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../shared" as Shared

Rectangle {
  id: widget
  required property var featureState
  property string pendingPath: ""
  signal closeRequested()

  radius: 16
  color: Shared.Theme.block
  border.color: Shared.Theme.hover

  function prepare() {
    pendingPath = ""
    grid.currentIndex = 0
    grid.positionViewAtBeginning()
    featureState.refresh()
  }

  function focusGrid() { grid.forceActiveFocus() }

  function choose(path) {
    if (featureState.applying) return
    pendingPath = path
    if (!featureState.apply(path)) pendingPath = ""
  }

  Keys.onEscapePressed: closeRequested()

  Connections {
    target: widget.featureState
    function onApplied(path) {
      if (widget.pendingPath === path) widget.closeRequested()
      widget.pendingPath = ""
    }
  }

  MouseArea { anchors.fill: parent }

  ColumnLayout {
    anchors.fill: parent
    anchors.margins: 20
    spacing: 12

    RowLayout {
      Layout.fillWidth: true
      spacing: 10

      Shared.Label {
        Layout.fillWidth: true
        text: "Wallpapers"
        font.pixelSize: 21
        font.bold: true
      }

      Button {
        id: rotation
        text: widget.featureState.rotationKnown
          ? "Rotation " + (widget.featureState.rotationEnabled ? "on" : "off")
          : "Rotation"
        enabled: widget.featureState.rotationKnown && !widget.featureState.rotationBusy
        Accessible.name: text
        onClicked: widget.featureState.toggleRotation()
        contentItem: Shared.Label { text: rotation.text; horizontalAlignment: Text.AlignHCenter }
        background: Rectangle {
          implicitWidth: 110
          implicitHeight: 34
          radius: 8
          color: rotation.hovered ? Shared.Theme.hover : Shared.Theme.surface
          border.color: rotation.activeFocus ? Shared.Theme.launcher : "transparent"
        }
      }

      Button {
        id: close
        text: "×"
        Accessible.name: "Close wallpaper picker"
        onClicked: widget.closeRequested()
        contentItem: Shared.Label { text: close.text; font.pixelSize: 20; horizontalAlignment: Text.AlignHCenter }
        background: Rectangle {
          implicitWidth: 34
          implicitHeight: 34
          radius: 8
          color: close.hovered ? Shared.Theme.hover : Shared.Theme.surface
          border.color: close.activeFocus ? Shared.Theme.launcher : "transparent"
        }
      }
    }

    Item {
      Layout.fillWidth: true
      Layout.fillHeight: true

      GridView {
        id: grid
        anchors.fill: parent
        clip: true
        activeFocusOnTab: true
        model: widget.featureState.entries
        keyNavigationEnabled: true
        readonly property int columns: width >= 700 ? 3 : width >= 440 ? 2 : 1
        cellWidth: Math.floor(width / columns)
        cellHeight: Math.min(156, (cellWidth - 20) * 9 / 16) + 48
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Keys.onReturnPressed: if (currentItem) widget.choose(currentItem.modelData.path)
        Keys.onEnterPressed: if (currentItem) widget.choose(currentItem.modelData.path)
        Keys.onSpacePressed: if (currentItem) widget.choose(currentItem.modelData.path)
        Keys.onEscapePressed: widget.closeRequested()

        delegate: Item {
          id: cell
          required property int index
          required property var modelData
          width: grid.cellWidth
          height: grid.cellHeight

          readonly property string previewUrl: modelData.preview || widget.featureState.previews[modelData.path] || ""

          Button {
            id: tile
            anchors.fill: parent
            anchors.rightMargin: 10
            anchors.bottomMargin: 10
            padding: 6
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            enabled: !widget.featureState.applying
            Accessible.name: cell.modelData.name + (cell.modelData.animated ? ", animated" : "")
            onClicked: {
              grid.currentIndex = cell.index
              widget.choose(cell.modelData.path)
            }
            onHoveredChanged: {
              if (hovered && cell.modelData.animated) widget.featureState.hover(cell.modelData.path)
              else widget.featureState.leave(cell.modelData.path)
            }

            background: Rectangle {
              radius: 10
              color: tile.hovered ? Shared.Theme.hover : Shared.Theme.surface
              border.width: 1
              border.color: grid.activeFocus && grid.currentIndex === cell.index ? Shared.Theme.launcher : "transparent"
            }

            contentItem: ColumnLayout {
              spacing: 5

              Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: Shared.Theme.inputBackground
                clip: true

                Shared.Label {
                  anchors.centerIn: parent
                  text: cell.modelData.animated ? "Animation" : "Image"
                  color: Shared.Theme.placeholder
                }

                Image {
                  anchors.fill: parent
                  source: cell.modelData.thumbnail || ""
                  sourceSize.width: 480
                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                }

                AnimatedImage {
                  anchors.fill: parent
                  source: tile.hovered ? cell.previewUrl : ""
                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                  playing: tile.hovered
                  visible: status === AnimatedImage.Ready
                }
              }

              RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Shared.Label {
                  Layout.fillWidth: true
                  Layout.minimumWidth: 0
                  text: cell.modelData.name
                  textFormat: Text.PlainText
                  elide: Text.ElideRight
                }

                Shared.Label {
                  visible: cell.modelData.animated
                  color: Shared.Theme.launcher
                  text: "Animated"
                  font.pixelSize: 11
                }
              }
            }
          }
        }
      }

      Shared.Label {
        anchors.centerIn: parent
        visible: grid.count === 0
        text: widget.featureState.loading ? "Loading wallpapers…"
          : widget.featureState.listError || "No wallpapers in ~/Wallpapers"
      }
    }

    Shared.Label {
      Layout.fillWidth: true
      color: widget.featureState.applyError || widget.featureState.rotationError ? Shared.Theme.pink : Shared.Theme.placeholder
      text: widget.featureState.applyError || widget.featureState.rotationError
        || (widget.featureState.applying ? "Applying wallpaper…" : "Arrow keys to browse · Enter to apply · Esc to close")
      elide: Text.ElideRight
    }
  }
}
