import Quickshell
import QtQuick
import "../features/launcher" as Launcher

ShellRoot {
  FakeRunner { id: reader }
  FakeRunner { id: browser }
  Launcher.Bookmarks {
    id: bookmarks
    path: "/fixture/bookmarks.md"
    reader: "fixture-cat"
    browser: "fixture-browser"
    readRunner: reader
    launchRunner: browser
  }
  Launcher.Session { id: session; modes: ({ bookmarks: bookmarks }) }

  TestHarness {
    id: t
    steps: [
      () => {
        t.equal(reader.calls.length, 0, "no read at construction")
        session.open("bookmarks")
        t.equal(reader.calls[0].argv.join("|"), "fixture-cat|/fixture/bookmarks.md", "reads configured path")
        reader.finish(" https://one.example/a | Same | extra\nhttps://two.example/?a=1&b=2 | Same\nftp://invalid | Bad\nHTTPS://invalid | Bad\nhttps://empty | \n")
        t.equal(session.rows.length, 2, "only valid HTTP entries")
        t.equal(session.rows[0].label, "Same", "label trimmed")
        t.verify(session.rows[0].id !== session.rows[1].id, "duplicate labels have different IDs")
        session.setQuery("two.example")
        t.equal(session.rows.length, 1, "URL is searchable")
        session.activate(session.rows[0].id)
        t.equal(browser.detachedCalls.length, 1, "one browser request")
        t.equal(browser.detachedCalls[0].argv.length, 2, "URL is one argument")
        t.equal(browser.detachedCalls[0].argv[1], "https://two.example/?a=1&b=2", "exact URL")
        session.activate()
        t.equal(browser.detachedCalls.length, 1, "no second launch")
        session.open("bookmarks")
        reader.finish("", "missing", 1)
        t.verify(session.error.includes("/fixture/bookmarks.md"), "missing file includes path")
        session.open("bookmarks")
        reader.finish("")
        t.equal(session.error, "No bookmarks found.", "empty differs from missing")
        session.open("bookmarks")
        session.close()
        session.open("bookmarks")
        reader.finish("https://stale.example | Stale")
        t.equal(session.rows.length, 0, "old read ignored")
        t.equal(reader.calls.length, 5, "new open queued")
        reader.finish("https://edited.example | Edited")
        t.equal(session.rows[0].label, "Edited", "refresh after edit")
        session.close()
        t.equal(browser.detachedCalls.length, 1, "cancel makes no browser request")
      }
    ]
  }
}
