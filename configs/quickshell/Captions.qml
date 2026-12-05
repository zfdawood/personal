pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Live captions: runs captions.py (speech → text, on this machine) while on,
// and keeps the last few lines for CaptionStrip.qml to show.
//   SUPER+C          on / off      (`quickshell ipc call captions toggle`)
//   SUPER+SHIFT+C    what they listen to: computer → room → both
// The source is kept in ~/.config/cozy-archive/captions.json, apart from
// settings.json, whose every change re-runs apply.py and reloads the desktop.
Singleton {
    id: root

    property bool active: false
    property alias source: adapter.source        // "out" | "mic" | "both"
    readonly property var sourceNames: ({ out: "computer", mic: "room", both: "both" })

    property bool ready: false
    property string status: ""                    // loading / error text, shown in the strip
    property bool statusIsError: false
    // Finished lines, oldest first ({src, text}), and the line still being
    // heard from each source (the model may revise it until the next pause).
    property var lines: []
    property var partial: ({})
    readonly property int keepLines: 8

    readonly property string python: Settings.dataDir + "/cozy-archive/captions/venv/bin/python"
    readonly property string script: Settings.dataDir + "/cozy-archive/captions.py"

    FileView {
        path: Settings.configDir + "/cozy-archive/captions.json"
        printErrors: false           // missing until the first change: defaults apply
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: adapter
            property string source: "out"
        }
    }

    function toggle() { active = !active }
    function cycleSource() {
        source = source === "out" ? "mic" : source === "mic" ? "both" : "out"
    }

    onActiveChanged: restart()
    onSourceChanged: if (active) restart()

    // Set while we stop the process ourselves, so its exit isn't reported as
    // a failure (on a source switch it can arrive after the restart began).
    property bool stopping: false
    function restart() {
        if (proc.running) { stopping = true; proc.running = false }
        lines = []; partial = ({}); ready = false; statusIsError = false
        status = active ? "Loading the speech model…" : ""
        if (active) Qt.callLater(() => { if (root.active) proc.running = true })
    }

    function handle(line) {
        let m
        try { m = JSON.parse(line) } catch (e) { return }
        if (m.type === "ready") {
            ready = true
            status = "Listening to " + (source === "both" ? "the computer and the room" : "the " + sourceNames[source])
        } else if (m.type === "error") {
            status = m.message; statusIsError = true
        } else if (m.type === "text") {
            const p = Object.assign({}, partial)
            if (m.final) {
                delete p[m.src]
                lines = lines.concat([{ src: m.src, text: m.text }]).slice(-keepLines)
            } else {
                p[m.src] = m.text
            }
            partial = p
        }
    }

    Process {
        id: proc
        // Through sh, so a missing install says how to fix it in the strip
        // instead of failing to start without a word.
        command: ["sh", "-c",
            '[ -x "$0" ] && [ -f "$1" ] || { echo \'{"type":"error","message":"Captions are not installed: run make captions"}\'; exit 1; }; exec "$0" "$@"',
            root.python, root.script, "--source", root.source]
        stdout: SplitParser { onRead: data => root.handle(data) }
        stderr: StdioCollector {
            onStreamFinished: if (root.active && !root.ready && text.trim()) {
                root.status = text.trim().split("\n").pop()
                root.statusIsError = true
            }
        }
        // captions.py exits only on a fatal error (its last line says which).
        onExited: code => {
            if (root.stopping) { root.stopping = false; return }
            if (root.active && code !== 0 && !root.statusIsError) {
                root.status = "Captions stopped (exit " + code + ")"
                root.statusIsError = true
            }
        }
    }

    IpcHandler {
        target: "captions"
        function toggle(): void { root.toggle() }
        function cycleSource(): void { root.cycleSource() }
    }
}
