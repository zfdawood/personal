import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

// Tap SUPER (or SUPER+Space): search apps, files and folders on a low-poly card.
// Type to filter, Up/Down to choose, Enter to open (a folder opens in yazi),
// Shift+Enter to show a file in yazi, Esc to close. Apps come first; files and
// folders under ~ follow, searched live on every keystroke (no index, so a
// file saved a second ago is found).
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

    // ── files and folders ──
    // ripgrep lists the files under ~ (skipping hidden folders and anything a
    // .gitignore excludes, plus node_modules) and keeps the paths containing
    // the query's longest word; about 20 ms for ~26k files. Every word must then
    // appear in the path below ~. Folders come from those paths: any folder on
    // the way whose own name has one of the words, and whose path has them all.
    // Ranking looks at the item's own name: more of the words in it first, a
    // name starting with one of them next, then fewer folders deep, then A–Z.
    readonly property string home: Quickshell.env("HOME")
    readonly property int maxFiles: 50
    property var files: []
    property string filesFor: ""     // the query `files` answers

    function rankFiles(lines, q) {
        const words = q.split(/\s+/)
        const score = name => {
            const b = name.toLowerCase()
            return 2 * words.filter(w => b.includes(w)).length + (words.some(w => b.startsWith(w)) ? 1 : 0)
        }
        // Words must match below ~: every path contains the home folder's own name.
        const below = path => path.slice(home.length).toLowerCase()
        const out = [], seen = new Set()
        for (const path of lines) {
            if (!path.startsWith(home + "/") || path.includes("/.") || path.includes("/node_modules/")) continue
            if (!words.every(w => below(path).includes(w))) continue
            const slash = path.lastIndexOf("/")
            const base = path.slice(slash + 1)
            out.push({ kind: "file", name: base, detail: "~" + path.slice(home.length, slash),
                       path: path, s: score(base), depth: path.split("/").length })
            // The folders above it, once each.
            for (let d = path.slice(0, slash); d.length > home.length && !seen.has(d); d = d.slice(0, d.lastIndexOf("/"))) {
                seen.add(d)
                const cut = d.lastIndexOf("/")
                const name = d.slice(cut + 1)
                if (!words.some(w => name.toLowerCase().includes(w))) continue
                if (!words.every(w => below(d).includes(w))) continue
                out.push({ kind: "dir", name: name + "/", detail: "~" + d.slice(home.length, cut),
                           path: d, s: score(name), depth: d.split("/").length })
            }
        }
        out.sort((a, b) => b.s - a.s || a.depth - b.depth || a.name.localeCompare(b.name))
        return out.slice(0, maxFiles)
    }

    // Debounced; one search at a time, and the latest query wins. The longest
    // word narrows the most, so ripgrep filters on it; QML checks the rest.
    readonly property string searchScript:
        'rg --files --glob "!node_modules" "$HOME" 2>/dev/null | rg --ignore-case --fixed-strings -- "$1" | head -n 5000'
    Timer {
        id: fileTimer
        interval: 80
        onTriggered: {
            const q = win.query.trim().toLowerCase()
            if (q.length < 2) { win.files = []; win.filesFor = q; return }
            if (locate.running) { locate.pending = true; return }
            locate.q = q
            const longest = q.split(/\s+/).reduce((a, b) => b.length > a.length ? b : a)
            locate.command = ["sh", "-c", win.searchScript, "sh", longest]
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
        else if (reveal || item.kind === "dir") Quickshell.execDetached(["kitty", "--class", "yazi", "-e", "yazi", item.path])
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
                            // An app's kind is noise once it's chosen; a file's or folder's location isn't.
                            visible: (!row.current || row.modelData.kind !== "app")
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
