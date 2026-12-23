import Quickshell
import QtQuick
import "../features/launcher" as Launcher

ShellRoot {
  FakeRunner { id: data }
  FakeRunner { id: copy }
  Launcher.Emoji { id: emoji; dataPath: "/fixture"; copyProgram: "fake-copy"; dataRunner: data; copyRunner: copy }
  Launcher.Session { id: session; modes: ({ emoji: emoji }) }

  TestHarness {
    id: t
    steps: [
      () => {
        t.equal(data.calls.length, 0, "construction does not load")
        session.open("emoji")
        t.equal(data.calls[0].argv.join(" "), "cat /fixture", "loads data on open")
        data.finish("👍🏽\tPeople\thand\tthumbs up: medium skin tone\tapprove | agree\n👨‍👩‍👧‍👦\tPeople\tfamily\tfamily\thome | parents\n🇳🇱\tFlags\tflag\tflag: Netherlands\tHolland | dutch\n")
        session.setQuery("approve")
        t.equal(session.rows.length, 1, "alias search")
        session.activate(session.rows[0].id)
        t.equal(copy.receivedInput, "👍🏽", "exact skin tone sequence")
        session.activate(session.rows[0].id)
        t.equal(copy.calls.length, 1, "duplicate copy suppressed")
        copy.finish("", "", 1)
        t.equal(emoji.error, "Could not copy emoji. Try again.", "copy failure visible")
        session.activate(session.rows[0].id)
        t.equal(copy.calls.length, 2, "copy retry")
        copy.finish("")
        t.equal(session.modeName, "", "successful copy closes")
        session.open("emoji")
        data.finish("👍🏽\tPeople\thand\tthumbs up\tagree\n👨‍👩‍👧‍👦\tPeople\tfamily\tfamily\thome\n🇳🇱\tFlags\tflag\tflag: Netherlands\tHolland\n")
        session.setQuery("home")
        session.activate(session.rows[0].id)
        t.equal(copy.receivedInput, "👨‍👩‍👧‍👦", "exact joined sequence")
        copy.finish("")
        session.open("emoji")
        data.finish("🇳🇱\tFlags\tflag\tflag: Netherlands\tHolland\n")
        session.setQuery("Holland")
        session.activate(session.rows[0].id)
        t.equal(copy.receivedInput, "🇳🇱", "exact flag sequence")
        session.close()
        copy.finish("")
        t.equal(copy.calls.length, 4, "close does not copy")
        session.open("emoji")
        data.finish("", "missing", 1)
        t.verify(emoji.error.length > 0, "missing data shown")
        session.close()
        session.open("emoji")
        data.finish("🇳🇱\tFlags\tflag\tflag: Netherlands\tHolland\n")
        session.setQuery("nothing matches")
        t.equal(session.rows.length, 0, "no matches")
        session.close()
        t.equal(copy.calls.length, 4, "cancel does not copy")
        session.open("emoji")
        session.close()
        session.open("emoji")
        data.finish("stale\tPeople\tface\tstale\tstale\n")
        t.equal(emoji.rows.length, 0, "old data ignored after reopen")
        t.verify(data.busy, "new load starts when old one finishes")
        data.finish("😀\tPeople\tface\tsmile\tcheerful\n")
        session.activate(session.rows[0].id)
        session.close()
        session.open("emoji")
        data.finish("😀\tPeople\tface\tsmile\tcheerful\n")
        copy.finish("")
        t.equal(session.modeName, "emoji", "old copy cannot dismiss reopened session")
      }
    ]
  }
}
