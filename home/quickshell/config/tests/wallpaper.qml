import QtQuick
import Quickshell
import "../features/wallpaper" as Wallpaper

ShellRoot {
  id: root
  property string appliedPath: ""
  property int closeCount: 0
  property string campfire: "/wallpapers/Camp fire.html"
  property string desert: "/wallpapers/desert.html"
  property string image: "/wallpapers/peak.jpg"

  FakeRunner { id: list }
  FakeRunner { id: apply }
  FakeRunner { id: rotation }
  FakeRunner { id: preview }

  Wallpaper.State {
    id: state
    listRunner: list
    applyRunner: apply
    rotationRunner: rotation
    previewRunner: preview
    onApplied: path => root.appliedPath = path
  }

  FloatingWindow {
    visible: false
    implicitWidth: 904
    implicitHeight: 536
    Wallpaper.Widget {
      id: widget
      anchors.fill: parent
      featureState: state
      onCloseRequested: root.closeCount++
    }
  }

  function finishList() {
    list.finish(JSON.stringify([
      { path: campfire, name: "Campfire", animated: true, thumbnail: "", preview: "" },
      { path: desert, name: "Desert", animated: true, thumbnail: "", preview: "" },
      { path: image, name: "Peak", animated: false, thumbnail: "", preview: "" }
    ]))
  }

  TestHarness {
    id: test
    steps: [
      () => {
        widget.prepare()
        test.equal(list.calls[0].argv[0], "wallpaper-list", "opening starts list load")
        finishList()
        rotation.finish("active\n")
        test.equal(state.entries.length, 3, "static and HTML items load")
        test.verify(state.rotationKnown && state.rotationEnabled, "active timer is recognized")
        state.hover(root.image)
        test.equal(preview.calls.length, 0, "static hover does not generate animation")
        state.hover(root.campfire)
        state.hover(root.desert)
        test.equal(preview.calls.length, 1, "only one preview generation runs")
        preview.finish("file:///campfire.gif\n")
        test.equal(preview.calls[1].argv[1], root.desert, "latest hover runs as soon as worker is free")
        test.equal(state.previews[root.campfire], "file:///campfire.gif", "result remains associated with original item")
        test.equal(state.previews[root.desert], undefined, "first result cannot play on a different item")
        preview.finish("file:///desert.gif")
        test.equal(state.previews[root.desert], "file:///desert.gif", "latest result is cached")
      },
      () => {
        widget.choose(root.campfire)
        widget.choose(root.desert)
        test.equal(apply.calls.length, 1, "duplicate selection cannot interrupt apply")
        test.equal(apply.calls[0].argv[1], root.campfire, "spaces stay in a single path argument")
        apply.finish("", "unavailable", 1)
        test.verify(state.applyError.length > 0, "failure is shown without closing")
        test.equal(root.closeCount, 0, "failure leaves picker open")
        widget.choose(root.desert)
        apply.finish("")
        test.equal(root.appliedPath, root.desert, "retry applies selected wallpaper")
        test.equal(root.closeCount, 1, "success closes picker")
        state.toggleRotation()
        test.equal(rotation.calls[1].argv[2], "stop", "toggle stops active timer")
        rotation.finish("")
        test.equal(rotation.calls[2].argv[2], "is-active", "toggle checks actual timer state")
        rotation.finish("inactive\n", "", 3)
        test.verify(state.rotationKnown && !state.rotationEnabled, "inactive timer is recognized")
        widget.prepare()
        list.finish("invalid JSON")
        test.verify(state.listError.length > 0 && state.entries.length === 0, "invalid data cannot leave a stale list")
        rotation.finish("inactive\n", "", 3)
      },
      () => {
        widget.prepare()
        finishList()
        state.hover(root.campfire)
        widget.prepare()
        finishList()
        preview.finish("file:///stale.gif")
        test.equal(state.previews[root.campfire], undefined, "previous list completion cannot populate refreshed model")
        test.equal(preview.calls[3].argv[1], root.campfire, "hover is regenerated against current list")
        preview.finish("file:///fresh.gif")
        test.equal(state.previews[root.campfire], "file:///fresh.gif", "current preview is retained")
      }
    ]
  }
}
