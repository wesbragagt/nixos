import QtQuick

QtObject {
  id: session

  required property var modes
  readonly property string modeName: current.name
  readonly property string query: current.query
  readonly property int token: current.token
  readonly property string selectedId: current.selection
  readonly property var mode: modeName ? modes[modeName] : null
  readonly property bool busy: !!mode && mode.busy
  readonly property string error: mode ? mode.error : ""
  readonly property var rows: {
    if (!mode) return []
    if (modeName === "calculator") return mode.rows
    const terms = query.toLowerCase().trim().split(/\s+/)
    return mode.rows.filter(row => {
      const text = [row.label, row.detail, row.searchText].join(" ").toLowerCase()
      return terms.every(term => text.includes(term))
    })
  }
  readonly property int selectedIndex: rows.findIndex(row => row.id === selectedId)

  function hasMode(name): bool {
    return Object.prototype.hasOwnProperty.call(modes, name) && !!modes[name]
  }

  function open(name): bool {
    if (!hasMode(name)) return false
    close()
    current.token++
    current.name = name
    mode.open(token)
    return true
  }

  function close(): void {
    if (!mode) return
    const previous = mode
    current.name = ""
    current.query = ""
    current.selection = ""
    previous.close()
  }

  function setQuery(text): void {
    if (!mode || text === query) return
    current.selection = ""
    current.query = text
    mode.queryChanged(text)
    current.selection = rows[0]?.id ?? ""
  }

  function move(offset): void {
    if (!rows.length) return
    const index = Math.max(0, Math.min(rows.length - 1, selectedIndex + offset))
    current.selection = rows[index].id
  }

  function activate(id = selectedId): void {
    if (!mode || busy || current.activating || !rows.some(row => row.id === id)) return
    const request = token
    current.selection = id
    current.activating = true
    try {
      const replacement = mode.activate(id)
      if (mode && token === request && typeof replacement === "string") setQuery(replacement)
    } finally {
      current.activating = false
    }
  }

  onRowsChanged: {
    if (!rows.some(row => row.id === current.selection))
      current.selection = rows[0]?.id ?? ""
  }

  property QtObject current: QtObject {
    property string name: ""
    property string query: ""
    property string selection: ""
    property int token: 0
    property bool activating: false
  }

  property Connections modeSignals: Connections {
    target: session.mode
    function onAccepted(token) {
      if (session.token === token) session.close()
    }
  }
}
