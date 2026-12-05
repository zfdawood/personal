import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

// Tap SUPER (or SUPER+Space): search apps and files on a low-poly card. Type to
// filter, Up/Down to choose, Enter to open, Shift+Enter to show a file in yazi,
// Esc to close. Apps come first; files under ~ follow, from plocate's index
// (refreshed daily by plocate-updatedb.timer, so a file made today may be missing).
PanelWindow {
    id: win
    visible: Menus.launcherOpen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cozy-archive:launcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    readonly property int rows: 8
    readonly property int rowHeight: 6 * Theme.unit
    implicitWidth: 120 * Theme.unit + Theme.shadowOffset
    implicitHeight: card.height + Theme.shadowOffset

    // ── matching ──
    // Prefix beats word-start beats substring beats letters-in-order; ties
    // go alphabetically. Hidden entries (NoDisplay) never show.
    property string query: ""
    property int selected: 0

    function score(name, q) {
        const n = name.toLowerCase()
        if (!q) return 1
        if (n.startsWith(q)) return 4
        if (n.includes(" " + q)) return 3
        if (n.includes(q)) return 2
        let i = 0
        for (const ch of n) if (ch === q[i]) i++
        return i === q.length ? 1 : 0
    }

    readonly property var apps: {
        const q = query.trim().toLowerCase()
        return DesktopEntries.applications.values
            .filter(e => !e.noDisplay)
            .map(e => ({ entry: e, s: score(e.name, q) }))
            .filter(m => m.s > 0)
            .sort((a, b) => b.s - a.s || a.entry.name.localeCompare(b.entry.name))
            .map(m => ({ kind: "app", name: m.entry.name, detail: m.entry.genericName, entry: m.entry }))
    }
    readonly property var matches: apps.concat(files)

    // ── files ──
    // Every word must appear somewhere in the path (plocate ANDs its patterns);
    // the ranking then looks at the file's own name: more of the words in it
    // first, a name that starts with one of them next, then fewer folders deep,
    // then alphabetical.
    // Hidden paths (any /.part) and node_modules are skipped: caches, dotfiles
    // and dependencies drown real files. ~ itself is one of plocate's patterns,
    // so its limit isn't spent on /usr. (Not a --regex anchor that could also
    // skip dot folders: regexes bypass plocate's index, 7 ms → 200 ms a search.)
    readonly property string home: Quickshell.env("HOME")
    readonly property int maxFiles: 50
    property var files: []
    property string filesFor: ""     // the query `files` answers

    function rankFiles(lines, q) {
        const words = q.split(/\s+/)
        const out = []
        for (const path of lines) {
            if (!path.startsWith(home + "/") || path.includes("/.") || path.includes("/node_modules/")) continue
            // Words must match below ~: every path contains the home folder's own name.
            const rel = path.slice(home.length).toLowerCase()
            if (!words.every(w => rel.includes(w))) continue
            const slash = path.lastIndexOf("/")
            const base = path.slice(slash + 1)
            const b = base.toLowerCase()
            const s = 2 * words.filter(w => b.includes(w)).length
                    + (words.some(w => b.startsWith(w)) ? 1 : 0)
            const dir = "~" + path.slice(home.length, slash)
            out.push({ kind: "file", name: base, detail: dir, path: path, s: s,
                       depth: path.split("/").length })
        }
        out.sort((a, b) => b.s - a.s || a.depth - b.depth || a.name.localeCompare(b.name))
        return out.slice(0, maxFiles)
    }

    // Debounced; one search at a time, and the latest query wins.
    Timer {
        id: fileTimer
        interval: 120
        onTriggered: {
            const q = win.query.trim().toLowerCase()
            if (q.length < 2) { win.files = []; win.filesFor = q; return }
            if (locate.running) { locate.pending = true; return }
            locate.q = q
            locate.command = ["plocate", "--ignore-case", "--limit", "20000", "--", win.home + "/"]
                             .concat(q.split(/\s+/))
            locate.running = true
        }
    }
    Process {
        id: locate
        property string q: ""
        property bool pending: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (locate.q !== win.query.trim().toLowerCase()) return
                win.files = win.rankFiles(text.split("\n").filter(l => l), locate.q)
                win.filesFor = locate.q
            }
        }
        onExited: if (pending) { pending = false; fileTimer.restart() }
    }
    // Keep the selection on screen: the list scrolls a row at a time.
    property int first: 0
    onSelectedChanged: {
        if (selected < first) first = selected
        if (selected >= first + rows) first = selected - rows + 1
    }
    onQueryChanged: {
        selected = 0; first = 0
        // Drop file results that no longer contain what's typed, so a stale
        // list never sits under a new query; the search refills it.
        const q = query.trim().toLowerCase()
        const words = q.split(/\s+/)
        files = filesFor && q.startsWith(filesFor)
            ? files.filter(f => words.every(w => f.path.slice(home.length).toLowerCase().includes(w)))
            : []
        fileTimer.restart()
    }

    onVisibleChanged: if (visible) {
        query = ""
        input.text = ""
        input.forceActiveFocus()
    }

    function launch(item, reveal) {
        if (!item) return
        if (item.kind === "app") item.entry.execute()
        else if (reveal) Quickshell.execDetached(["kitty", "--class", "yazi", "-e", "yazi", item.path])
        else Quickshell.execDetached(["xdg-open", item.path])
        Menus.launcherOpen = false
    }

    Card {
        id: card
        raised: true                 // over the windows: the lighter paper
        width: win.implicitWidth - Theme.shadowOffset
        height: 2 * Theme.borderWidth + 4 * Theme.unit            // padding
              + 7 * Theme.unit                                    // search slot
              + 2 * Theme.unit                                    // gap
              + win.rows * win.rowHeight

        Column {
            anchors.fill: parent
            anchors.margins: 2 * Theme.unit
            spacing: 2 * Theme.unit

            // ── search: a slot cut into the card ──
            Rectangle {
                width: parent.width
                height: 7 * Theme.unit
                color: Theme.bgAlt
                Rectangle { width: parent.width; height: Theme.borderThin; color: Theme.borderShade }
                Rectangle { width: Theme.borderThin; height: parent.height; color: Theme.borderShade }
                Rectangle { y: parent.height - Theme.borderThin; width: parent.width; height: Theme.borderThin; color: Theme.highlightRaised }
                Rectangle { x: parent.width - Theme.borderThin; width: Theme.borderThin; height: parent.height; color: Theme.highlightRaised }

                TextInput {
                    id: input
                    anchors.fill: parent
                    anchors.leftMargin: 2 * Theme.unit
                    anchors.rightMargin: 2 * Theme.unit
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    color: Theme.textPrimary
                    selectionColor: Theme.accentSolid
                    selectedTextColor: Theme.textOnAccent
                    onTextChanged: win.query = text

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !input.text
                        text: "Type an app or file name"
                        font: input.font
                        color: Theme.textTertiary
                    }

                    Keys.onPressed: event => {
                        const n = win.matches.length
                        if (event.key === Qt.Key_Escape) {
                            Menus.launcherOpen = false
                        } else if (event.key === Qt.Key_Down || (event.key === Qt.Key_N && event.modifiers & Qt.ControlModifier)) {
                            if (n) win.selected = Math.min(n - 1, win.selected + 1)
                        } else if (event.key === Qt.Key_Up || (event.key === Qt.Key_P && event.modifiers & Qt.ControlModifier)) {
                            win.selected = Math.max(0, win.selected - 1)
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            win.launch(win.matches[win.selected], event.modifiers & Qt.ShiftModifier)
                        } else {
                            return
                        }
                        event.accepted = true
                    }
                }
            }

            // ── results ──
            Item {
                width: parent.width
                height: win.rows * win.rowHeight

                Text {
                    visible: win.matches.length === 0
                    anchors.left: parent.left
                    anchors.leftMargin: 2 * Theme.unit
                    y: (win.rowHeight - height) / 2
                    text: (locate.running || fileTimer.running ? "Searching for “" : "Nothing matches “")
                          + win.query.trim() + "”"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    color: Theme.textSecondary
                }

                Repeater {
                    model: win.matches.slice(win.first, win.first + win.rows)
                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool current: win.first + index === win.selected

                        y: index * win.rowHeight
                        width: parent.width
                        height: win.rowHeight
                        color: current ? Theme.accentSolid : "transparent"

                        // Name on the left, up to 60% of the row; detail (an app's
                        // kind, a file's folder) fills the rest, right-aligned, and
                        // loses its start first so the nearest folders stay readable.
                        Text {
                            id: name
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 2 * Theme.unit
                            width: Math.min(implicitWidth, 0.6 * (parent.width - 4 * Theme.unit))
                            elide: Text.ElideRight
                            text: row.modelData.name
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            color: row.current ? Theme.textOnAccent : Theme.textPrimary
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: name.right
                            anchors.leftMargin: 4 * Theme.unit
                            anchors.right: parent.right
                            anchors.rightMargin: 2 * Theme.unit
                            horizontalAlignment: Text.AlignRight
                            elide: Text.ElideLeft
                            // An app's kind is noise once it's chosen; a file's folder isn't.
                            visible: (!row.current || row.modelData.kind === "file")
                                     && text !== "" && text !== row.modelData.name
                            text: row.modelData.detail || ""
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            color: row.current ? Theme.textOnAccent : Theme.textSecondary
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: win.selected = win.first + row.index
                            onClicked: win.launch(row.modelData)
                        }
                    }
                }
            }
        }
    }
}
