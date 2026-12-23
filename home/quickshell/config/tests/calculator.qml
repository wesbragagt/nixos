import Quickshell
import QtQuick
import "../features/launcher" as Launcher

ShellRoot {
  FakeRunner { id: evaluation }
  FakeRunner { id: history }
  Launcher.Calculator { id: calculator; helper: "calculator-fixture"; evaluationRunner: evaluation; historyRunner: history }
  Launcher.Session { id: session; modes: ({ calculator: calculator }) }

  TestHarness {
    id: t
    steps: [
      () => {
        t.equal(evaluation.calls.length, 0, "no evaluation at construction")
        t.equal(history.calls.length, 0, "no history at construction")
        session.open("calculator")
        t.equal(history.calls[0].argv.join(" "), "calculator-fixture list", "load history")
        history.finish('["2","3"]')
        t.equal(calculator.rows[0].label, "3", "history newest first")
        session.setQuery("2+3*4")
        t.equal(calculator.value, "", "old result cleared")
      },
      () => {
        if (!evaluation.busy) return false
        t.equal(evaluation.receivedInput, "2+3*4", "expression sent on stdin")
        session.setQuery("-5+2")
        evaluation.finish('{"value":"14"}')
        t.equal(calculator.value, "", "old response ignored")
      },
      () => {
        if (!evaluation.busy) return false
        t.equal(evaluation.receivedInput, "-5+2", "latest pending expression evaluated")
        evaluation.finish('{"value":"-3"}')
        t.equal(calculator.value, "-3", "new result displayed")
        session.activate("result")
        t.equal(history.receivedInput, "-3", "result saved")
        session.activate("result")
        t.equal(history.calls.length, 2, "duplicate save suppressed")
        history.finish("", "", 1)
        t.equal(calculator.error, "Unable to access calculator history", "save failure shown")
        session.activate("result")
        t.equal(history.calls.length, 3, "failed save can retry")
        session.setQuery("bad")
        history.finish("")
        t.equal(calculator.rows[0].label, "-3", "saved result appears after editing query")
        t.equal(calculator.activate("history:0"), "-3", "history reusable")
      },
      () => {
        if (!evaluation.busy) return false
        evaluation.finish('{"error":"Invalid expression"}')
        t.equal(calculator.error, "Invalid expression", "invalid shown")
        session.setQuery("slow")
      },
      () => {
        if (!evaluation.busy) return false
        evaluation.finish('{"error":"Calculation timed out"}')
        t.equal(calculator.error, "Calculation timed out", "timeout shown")
        session.setQuery("later")
      },
      () => {
        if (!evaluation.busy) return false
        session.close()
        evaluation.finish('{"value":"unexpected"}')
        t.equal(calculator.rows.length, 0, "close ignores completion")
        t.equal(history.calls.length, 3, "close does not save")
        session.open("calculator")
        history.finish('["2","3","-3"]')
        t.equal(calculator.rows[0].label, "-3", "history survives reopen")
        session.setQuery("--help")
      },
      () => {
        if (!evaluation.busy) return false
        evaluation.finish("", "", 1, 0, true)
        t.equal(calculator.error, "Calculator unavailable", "unavailable shown")
        t.equal(evaluation.detachedCalls.length, 0, "no clipboard action")
      }
    ]
  }
}
