import QtQuick
import Quickshell
import "../../shared" as Shared

QtObject {
  id: calculator
  property var evaluationRunner: Shared.CommandRunner {}
  property var historyRunner: Shared.CommandRunner {}
  property string helper: Quickshell.env("LAUNCHER_CALCULATOR_BIN") ?? ""
  property var history: []
  property var rows: []
  property bool busy: evaluationRunner.busy || historyRunner.busy || debounce.running
  property string error: ""
  property bool active: false
  property int sessionToken: 0
  property int revision: 0
  property int evaluationRevision: -1
  property int historyToken: -1
  property string expression: ""
  property string value: ""
  property bool saved: false
  property bool pending: false
  property string savedValue: ""
  property int savedRevision: -1
  signal accepted(int token)

  function open(token) {
    active = true
    sessionToken = token
    expression = ""
    value = ""
    error = ""
    saved = false
    revision++
    history = []
    updateRows()
    loadHistory()
  }

  function close() {
    active = false
    revision++
    pending = false
    debounce.stop()
    rows = []
    error = ""
  }

  function loadHistory() {
    if (historyRunner.busy) return
    historyToken = sessionToken
    savedValue = ""
    historyRunner.start([helper, "list"])
  }

  function queryChanged(text) {
    expression = text
    revision++
    value = ""
    saved = false
    error = ""
    pending = text.trim() !== ""
    updateRows()
    debounce.stop()
    if (pending) debounce.restart()
  }

  function updateRows() {
    let result = []
    if (value) result.push({ id: "result", label: value, detail: "Add to history" })
    history.forEach((entry, index) => result.push({ id: "history:" + index, label: entry, detail: "History" }))
    rows = result
  }

  function evaluate() {
    if (!active || !pending || evaluationRunner.busy) return
    pending = false
    evaluationRevision = revision
    if (!evaluationRunner.start([helper, "evaluate"], expression)) {
      error = "Calculator unavailable"
    }
  }

  function activate(id) {
    if (id === "result" && value && !saved && !historyRunner.busy) {
      historyToken = sessionToken
      savedValue = value
      savedRevision = revision
      if (historyRunner.start([helper, "save"], value)) saved = true
    } else if (id.startsWith("history:")) {
      const index = Number(id.slice(8))
      if (index >= 0 && index < history.length) return history[index]
    }
  }

  property Timer debounce: Timer {
    interval: 180
    repeat: false
    onTriggered: calculator.evaluate()
  }

  property Connections evaluationSignals: Connections {
    target: calculator.evaluationRunner
    function onCompleted(result) {
      if (calculator.active && calculator.evaluationRevision === calculator.revision) {
        try {
          const data = JSON.parse(result.stdout)
          calculator.value = data.value || ""
          calculator.error = data.error || (calculator.value ? "" : "Invalid expression")
        } catch (error) {
          calculator.error = "Calculator unavailable"
        }
        calculator.updateRows()
      }
      if (calculator.pending && !calculator.debounce.running) calculator.evaluate()
    }
  }

  property Connections historySignals: Connections {
    target: calculator.historyRunner
    function onCompleted(result) {
      if (!calculator.active) return
      if (calculator.historyToken !== calculator.sessionToken) {
        calculator.loadHistory()
        return
      }
      if (result.failedToStart || result.exitCode !== 0) {
        if (calculator.savedValue && calculator.savedRevision === calculator.revision)
          calculator.saved = false
        calculator.error = "Unable to access calculator history"
        return
      }
      if (calculator.savedValue) {
        calculator.history = [calculator.savedValue].concat(calculator.history)
        if (calculator.savedRevision === calculator.revision) calculator.error = ""
      } else {
        try { calculator.history = JSON.parse(result.stdout).reverse() }
        catch (error) { calculator.error = "Unable to read calculator history" }
      }
      calculator.updateRows()
    }
  }
}
