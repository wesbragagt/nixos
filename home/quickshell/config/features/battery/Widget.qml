import QtQuick
import "../../shared" as Shared

Shared.Badge {
  id: widget
  required property var featureState
  property var popupHostWindow: null
  readonly property bool focusRequired: popup.visible
  visible: featureState.available
  icon: featureState.charging ? "\uf0e7" : featureState.capacity <= 15 ? "\uf244" : featureState.capacity <= 35 ? "\uf243" : featureState.capacity <= 65 ? "\uf242" : featureState.capacity <= 85 ? "\uf241" : "\uf240"
  value: featureState.capacity + "%"
  tooltipText: popup.visible ? "" : featureState.tooltipText
  accent: featureState.charging || featureState.status === "Full" ? Shared.Theme.green : featureState.capacity <= 15 ? Shared.Theme.pink : featureState.capacity <= 30 ? Shared.Theme.yellow : Shared.Theme.blue
  MouseArea {
    anchors.fill: parent
    enabled: widget.popupHostWindow !== null
    cursorShape: Qt.PointingHandCursor
    onClicked: popup.visible = !popup.visible
  }
  PowerPanel {
    id: popup
    featureState: widget.featureState
    hostWindow: widget.popupHostWindow
    anchor.item: widget.popupHostWindow ? widget : null
    anchor.rect.y: widget.height + 12
  }
  onVisibleChanged: if (!visible) popup.visible = false
}
