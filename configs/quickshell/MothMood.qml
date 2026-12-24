pragma Singleton

import QtQuick
import Quickshell
import "moth.js" as Moth

// What the archive moth (bar/Moth.qml) is up to, one mood for every screen's
// bar. The rule and its thresholds are in moth.js.
//   nap      the machine has been quiet for a minute
//   awake    ordinary use
//   flutter  the cpu is busy
//   worried  the battery is low, or the network is down or can't reach the
//            internet; this one wins, and shows at once
// It never says anything the meters don't: it's a glance, they're the reading.
Singleton {
    id: root

    property var state: Moth.START
    readonly property bool worried: Power.low || Net.kind === "offline" || Net.limited
    readonly property string mood: worried ? "worried" : state.doing

    Timer {
        interval: 1500      // as often as Sys samples the cpu
        running: true
        repeat: true
        onTriggered: root.state = Moth.step(root.state, Sys.cpu, interval / 1000)
    }
}
