import Quickshell
import QtQuick
import QtTest
import "../features/launcher" as Launcher
import "../layouts/LauncherScreen.js" as LauncherScreen

ShellRoot {
  id: root
  property int previousToken: 0

  TestCase { id: keys; name: "LauncherInput"; when: false }

  QtObject {
    id: fake
    property var rows: []
    property bool busy: false
    property string error: ""
    property int opens: 0
    property int closes: 0
    property string receivedQuery: ""
    property var actions: []
    property var replacement: undefined
    signal accepted(int token)
    function open(token) { opens++; receivedQuery = ""; rows = []; busy = false }
    function close() { closes++; rows = [] }
    function queryChanged(text) { receivedQuery = text }
    function activate(id) {
      actions = actions.concat(id)
      if (replacement !== undefined) return replacement
      busy = true
    }
  }
  Launcher.Session { id: session; modes: ({ apps: fake, calculator: fake }) }

  FloatingWindow {
    id: testWindow
    visible: true
    implicitWidth: 560
    implicitHeight: 430
    Launcher.Panel {
      id: panel
      session: session
      anchors.fill: parent
    }
  }

  function fixturePath(name) {
    return decodeURIComponent(Qt.resolvedUrl("fixtures/" + name).toString().slice("file://".length))
  }

  function find(item, name) {
    if (item.objectName === name) return item
    for (const child of item.children) {
      const match = find(child, name)
      if (match) return match
    }
    return null
  }

  TestHarness {
    id: t
    steps: [
      () => {
        t.equal(fake.opens, 0, "no provider activity at startup")
        t.verify(!session.open("toString"), "unknown inherited mode rejected")
        const screens = [{ name: "internal" }, { name: "external" }]
        t.equal(LauncherScreen.choose(screens, "external"), screens[1], "focused screen chosen by name")
        t.equal(LauncherScreen.choose(screens, "removed"), screens[0], "missing focused screen falls back to first")
        t.equal(LauncherScreen.choose([], "removed"), null, "no display refuses to open")
        t.verify(session.open("apps"), "configured mode opens")
        panel.focusInput()
      },
      () => {
        t.verify(root.find(panel, "launcher-input").activeFocus, "search field receives focus")
        keys.keyClick(Qt.Key_Return)
        t.equal(fake.actions.length, 0, "empty Enter has no effect")
        fake.rows = [
          { id: "system", label: "<b>Notes</b>", detail: "System", icon: "launcher-fixture" },
          { id: "local", label: "<b>Notes</b>", detail: "Local", icon: root.fixturePath("launcher logo.png") },
          { id: "svg", label: "Web", icon: root.fixturePath("launcher logo.svg") },
          { id: "broken", label: "Missing Logo", icon: root.fixturePath("no-such-file.png") }
        ]
        t.equal(root.find(panel, "launcher-count").text, "4 results", "footer counts visible results")
        t.equal(root.find(panel, "launcher-hints").text, "↑ ↓ Navigate   ↵ Launch", "apps show launch hint")
      },
      () => {
        const list = root.find(panel, "launcher-results")
        const entries = fake.rows.map((_, index) => list.itemAtIndex(index))
        if (entries.some(entry => !entry)) return false
        const logos = entries.map(entry => root.find(entry, "launcher-logo"))
        const fallback = root.find(entries[3], "launcher-fallback-logo")
        logos.slice(0, 3).forEach((logo, index) => t.equal(logo.status, Image.Ready, "logo " + index + " loaded " + logo.source))
        t.equal(logos[3].status, Image.Error, "invalid file reports image error")
        t.verify(fallback.visible && fallback.status === Image.Ready, "invalid file resolves fallback")
        t.equal(root.find(entries[0], "launcher-name").textFormat, Text.PlainText, "app name renders as plain text")
        t.equal(root.find(entries[0], "launcher-name").text, fake.rows[0].label, "configured name preserved")
        keys.keyClick(Qt.Key_Down)
        t.equal(session.selectedId, "local", "arrows select duplicate names by row ID")
        keys.keyClick(Qt.Key_G)
        t.equal(fake.receivedQuery, "g", "search forwards the typed text")
        t.equal(session.selectedId, "broken", "search resets selection to the first match")
        keys.mouseClick(list.itemAtIndex(0), 120, 12)
        t.equal(fake.actions[0], "broken", "row with broken logo remains clickable")
      },
      () => {
        t.equal(fake.actions.length, 1, "single mouse click")
        fake.busy = false
        keys.keyClick(Qt.Key_Backspace)
        t.equal(fake.actions.length, 1, "Backspace never activates")
        keys.keyClick(Qt.Key_Down)
        t.equal(fake.actions.length, 1, "arrow never activates")
        t.equal(session.selectedId, "local", "selection returns to first after removing query")
        keys.keyClick(Qt.Key_Return)
        t.equal(fake.actions.length, 2, "Enter activates once")
        keys.keyClick(Qt.Key_Return)
        t.equal(fake.actions.join(","), "broken,local", "double Enter activates duplicate name only once")
        root.previousToken = session.token
        keys.keyClick(Qt.Key_L)
        t.equal(session.query, "l", "Escape test starts with a nonempty query")
        keys.keyClick(Qt.Key_Escape)
        t.equal(fake.closes, 1, "Escape closes the mode")
        t.equal(session.query, "", "Escape clears query")
        session.open("apps")
        fake.rows = [{ id: "new", label: "New result" }]
        fake.accepted(root.previousToken)
        t.equal(session.selectedId, "new", "old completion cannot close newly opened results")
        fake.accepted(session.token)
        t.equal(session.modeName, "", "current completion dismisses")
        session.open("calculator")
        fake.rows = [{ id: "first", label: "12" }, { id: "second", label: "64" }]
      },
      () => {
        keys.keyClick(Qt.Key_Down)
        t.equal(session.selectedId, "second", "calculator history supports keyboard navigation")
        keys.keyClick(Qt.Key_2)
        t.equal(session.selectedId, "first", "query resets selection even if calculator rows are unchanged")
        fake.busy = true
        keys.keyClick(Qt.Key_Return)
        t.equal(fake.actions.length, 2, "pending calculation suppresses Enter")
        fake.rows = [{ id: "result", label: "2" }, { id: "second", label: "64" }]
        fake.busy = false
        t.equal(session.selectedId, "result", "asynchronous rows restore a valid keyboard selection")
        fake.replacement = "64"
        keys.keyClick(Qt.Key_Down)
        keys.keyClick(Qt.Key_Return)
        t.equal(fake.actions[2], "second", "keyboard can reuse history after calculation completes")
        t.equal(session.query, "64", "history replacement updates query")
        t.equal(root.find(panel, "launcher-input").text, "64", "history replacement appears in the field")
        t.equal(root.find(panel, "launcher-hints").text, "↑ ↓ Navigate   ↵ Select", "calculator shows select hint")
        testWindow.implicitWidth = 320
        testWindow.implicitHeight = 280
      },
      () => {
        const list = root.find(panel, "launcher-results")
        const footer = root.find(panel, "launcher-count")
        t.verify(list.width > 0 && list.height > 0, "small panel leaves space for results")
        t.verify(footer.x + footer.width <= panel.width, "small panel keeps footer inside the window")
      }
    ]
  }
}
