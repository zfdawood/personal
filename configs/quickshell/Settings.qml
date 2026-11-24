pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The desktop's runtime settings: ~/.config/cozy-archive/settings.json.
// Quickshell reads it live; every change is written back and handed to
// apply.py, which switches the other apps (Hyprland, kitty, mako, wallpaper).
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"
    readonly property string dataDir: Quickshell.env("XDG_DATA_HOME") || home + "/.local/share"
    readonly property string cacheDir: Quickshell.env("XDG_CACHE_HOME") || home + "/.cache"

    property alias mode: adapter.mode                 // "light" | "dark"
    property alias keyboard: adapter.keyboard         // "qwerty" | "dvorak" | "dvorak-native"
    property alias layout: adapter.layout             // Hyprland's tiling layout (Keys.layouts)
    property alias clock24h: adapter.clock24h
    property alias wallpaperSeed: adapter.wallpaperSeed

    FileView {
        id: file
        path: root.configDir + "/cozy-archive/settings.json"
        blockWrites: true            // written before apply.py reads it
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: {
            writeAdapter()
            root.apply()
        }

        JsonAdapter {
            id: adapter
            property string mode: Tokens.darkMode ? "dark" : "light"
            property string keyboard: "dvorak-native"
            property string layout: "dwindle"
            property bool clock24h: false
            property int wallpaperSeed: 1
        }
    }

    // ── Layout ──────────────────────────────────────────────────────────────
    // The bar's layout menu sets it directly; SUPER+Tab comes in over IPC
    // (`quickshell ipc call layout next`). apply.py hands it to Hyprland.
    readonly property var layouts: Keys.layouts
    function stepLayout(dir) {
        const i = Math.max(0, layouts.indexOf(layout))
        layout = layouts[(i + dir + layouts.length) % layouts.length]
    }
    IpcHandler {
        target: "layout"
        function next(): void { root.stepLayout(1) }
        function prev(): void { root.stepLayout(-1) }
        function set(name: string): void { if (root.layouts.includes(name)) root.layout = name }
        function get(): string { return root.layout }
    }

    // ── Direction keys ──────────────────────────────────────────────────────
    // Where vim's h j k l sit on this keyboard (Dvorak: d h t n), so menus
    // move with the same keys as the windows. direction(event) gives "left",
    // "down", "up", "right" or "" for an arrow or one of those letters.
    readonly property var dirKeys: Keys.keyboards[keyboard] ?? Keys.keyboards["dvorak-native"]
    function direction(event) {
        switch (event.key) {
        case Qt.Key_Left:  return "left"
        case Qt.Key_Down:  return "down"
        case Qt.Key_Up:    return "up"
        case Qt.Key_Right: return "right"
        }
        for (const d of ["left", "down", "up", "right"])
            if (event.key === dirKeys[d].toUpperCase().charCodeAt(0)) return d
        return ""
    }

    // apply.py, one run at a time; changes made mid-run trigger one more run.
    property bool pending: false
    function apply() {
        if (applier.running) pending = true
        else applier.running = true
    }
    Process {
        id: applier
        command: ["python3", root.dataDir + "/cozy-archive/apply.py"]
        onExited: if (root.pending) {
            root.pending = false
            running = true
        }
    }
}
