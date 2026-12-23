import Quickshell
import QtQuick
import "../features/launcher" as Launcher

ShellRoot {
  id: root

  property var fixture: [
    { id: "vendor.desktop", label: "My Notes" },
    { id: "my-notes.desktop", label: "My Notes", icon: "/tmp/my notes.svg" },
    { id: "chromium-profile:work;demo", label: "Chromium - Work" }
  ]

  FakeRunner { id: catalog }
  FakeRunner {
    id: launch
    onDetachedRequested: if (launch.detachedCalls.length === 1) session.open("bookmarks")
  }

  Launcher.Apps {
    id: apps
    catalogProgram: "fixture-catalog"
    profileProgram: "fixture-profiles"
    desktopProgram: "gtk-launch"
    catalogRunner: catalog
    launchRunner: launch
  }
  QtObject {
    id: bookmarks
    property var rows: []
    property bool busy: false
    property string error: ""
    signal accepted(int token)
    function open(token) {}
    function close() {}
    function queryChanged(text) {}
    function activate(id) {}
  }
  Launcher.Session { id: session; modes: ({ apps: apps, bookmarks: bookmarks }) }

  function finishList() { catalog.finish(JSON.stringify(root.fixture)) }

  TestHarness {
    id: t
    steps: [
      () => {
        t.equal(catalog.calls.length, 0, "no process on startup")
        session.open("apps")
        t.equal(catalog.calls[0].argv.join("|"), "fixture-catalog|list|fixture-profiles", "load argv")
        t.verify(session.busy, "mode loads on open")
        session.close()
        session.open("apps")
        session.close()
        session.open("apps")
        t.equal(catalog.calls.length, 1, "refreshes coalesce while running")
        catalog.finish(JSON.stringify([{ id: "old.desktop", label: "Old" }]))
        t.equal(session.rows.length, 0, "stale result dropped")
        t.equal(catalog.calls.length, 2, "latest session refreshes")
        root.finishList()
        session.setQuery("My Notes")
        t.equal(session.rows.length, 2, "configured name searches alongside discovered apps")
        t.equal(session.rows[1].icon, "/tmp/my notes.svg", "icon path is unchanged")
        session.activate("my-notes.desktop")
        t.equal(catalog.calls[2].argv.join("|"), "fixture-catalog|bump|my-notes.desktop", "selected stable ID counted")
        t.equal(launch.detachedCalls[0].argv.join("|"), "gtk-launch|my-notes", "gtk-launch uses basename without suffix")
        t.equal(session.modeName, "bookmarks", "immediately reopened mode survives")
        t.equal(apps.rows.length, 0, "closed mode cleared")
        session.open("apps")
        t.equal(catalog.calls.length, 3, "new catalog waits for pending bump")
        catalog.finish("", "cache is read-only", 1)
        t.equal(catalog.calls.length, 4, "cache error does not block refresh")
        t.equal(launch.detachedCalls.length, 1, "cache failure did not prevent launch or retry it")
        root.finishList()
        session.activate("chromium-profile:work;demo")
        session.activate("chromium-profile:work;demo")
        t.equal(catalog.calls[4].argv[2], "chromium-profile:work;demo", "counts retain full profile ID")
        t.equal(launch.detachedCalls.length, 2, "repeat Enter submits no duplicate")
        t.equal(launch.detachedCalls[1].argv.join("|"), "fixture-profiles|work;demo", "profile key is one argument")
        catalog.finish()
        session.open("apps")
        catalog.finish("", "", 1)
        t.verify(session.error.length > 0 && session.rows.length === 0, "catalog failure is visible")
        session.close()
        t.equal(catalog.calls.length, 6, "close does not bump counts")
      }
    ]
  }
}
