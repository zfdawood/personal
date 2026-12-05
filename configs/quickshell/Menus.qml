pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Which overlay menu is open. Hyprland binds call these over IPC
// (`quickshell ipc call launcher toggle`); the bar sets them directly.
Singleton {
    id: root
    property bool launcherOpen: false
    property bool settingsOpen: false
    // Where the settings card opens: "" (the top), "power" or "wifi".
    property string settingsAt: ""
    // Survives Quickshell's reload: saving a color rewrites Tokens.qml, which
    // reloads the shell, and the picker should still be open afterwards.
    property alias colorsOpen: persist.colorsOpen

    PersistentProperties {
        id: persist
        reloadableId: "menus"
        property bool colorsOpen: false
    }

    // One menu at a time: opening one closes the others.
    function only(name) {
        const was = root[name]
        launcherOpen = false; settingsOpen = false; colorsOpen = false
        root[name] = !was
    }
    function toggleLauncher() { only("launcherOpen") }
    function toggleSettings() { settingsAt = ""; only("settingsOpen") }
    function toggleColors() { only("colorsOpen") }
    // SUPER+M / SUPER+W: the settings card, opened at the power rows or Wi-Fi.
    function openSettingsAt(where) {
        if (settingsOpen && settingsAt === where) { settingsOpen = false; return }
        launcherOpen = false; colorsOpen = false
        settingsOpen = false              // reopen, so the card jumps to the row
        settingsAt = where
        settingsOpen = true
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.toggleLauncher() }
    }
    IpcHandler {
        target: "settings"
        function toggle(): void { root.toggleSettings() }
        function power(): void { root.openSettingsAt("power") }
        function wifi(): void { root.openSettingsAt("wifi") }
    }
    IpcHandler {
        target: "colors"
        function toggle(): void { root.toggleColors() }
    }
}
