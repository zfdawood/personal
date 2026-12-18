pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// The layout SUPER+Tab just picked, for the bar to flash for about a second.
// hyprland.lua's step_layout runs `quickshell ipc call layout flash <name>`.
// The flash goes on the monitor that was focused when the key was pressed,
// and stays there even if focus moves before it fades.
Singleton {
    id: root

    property string name: ""
    property string monitor: ""
    property bool showing: false

    function show(layout) {
        name = layout
        monitor = Hyprland.focusedMonitor?.name ?? ""
        showing = true
        hide.restart()      // another press inside the second starts it over
    }

    Timer {
        id: hide
        interval: 1000
        onTriggered: root.showing = false
    }

    // Not `show`: `quickshell ipc show` is a subcommand, and the command line
    // takes the word for it.
    IpcHandler {
        target: "layout"
        function flash(layout: string): void { root.show(layout) }
    }
}
