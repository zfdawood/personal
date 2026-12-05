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
    property bool powerOpen: false
    property bool connectionsOpen: false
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
        powerOpen = false; connectionsOpen = false
        root[name] = !was
    }
    function toggleLauncher() { only("launcherOpen") }
    function toggleSettings() { only("settingsOpen") }
    function toggleColors() { only("colorsOpen") }
    function togglePower() { only("powerOpen") }
    function toggleConnections() { only("connectionsOpen") }

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.toggleLauncher() }
    }
    IpcHandler {
        target: "settings"
        function toggle(): void { root.toggleSettings() }
    }
    IpcHandler {
        target: "colors"
        function toggle(): void { root.toggleColors() }
    }
    IpcHandler {
        target: "power"
        function toggle(): void { root.togglePower() }
    }
    IpcHandler {
        target: "connections"
        function toggle(): void { root.toggleConnections() }
    }
}
