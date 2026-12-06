pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

// The laptop battery, for the bar's "bat" meter, read from UPower (the upower
// daemon, installed by setup.sh). On a machine with no battery, `present` is
// false and the meter stays hidden.
// Running low (10% or less, on battery), it sends one urgent notification,
// and sends it again only after the battery has charged above that.
Singleton {
    id: root

    readonly property var device: UPower.displayDevice
    readonly property bool present: device !== null && device.ready && device.isLaptopBattery

    // 0.0–1.0, as energy over capacity (watt-hours): newer Quickshell versions
    // give `percentage` as 0–1 and older ones as 0–100, which can't be told
    // apart at the bottom (a 1 could be full or nearly empty).
    readonly property real level: {
        if (!device) return 0
        const cap = device.energyCapacity ?? 0
        const f = cap > 0 ? (device.energy ?? 0) / cap : (device.percentage ?? 0) / 100
        return Math.max(0, Math.min(1, f))
    }
    // On the charger: charging, full, or waiting to charge.
    readonly property bool plugged: present && !UPower.onBattery
    readonly property bool low: present && !plugged && level <= 0.15

    readonly property real critical: 0.10
    property bool warned: false

    function check() {
        if (!present) return
        if (!plugged && level <= critical && !warned) {
            warned = true
            Quickshell.execDetached(["notify-send", "--urgency=critical", "--app-name=battery",
                                     "Battery at " + Math.round(level * 100) + "%",
                                     "Plug in soon; the machine shuts down when it's empty."])
        } else if (plugged || level > critical) {
            warned = false
        }
    }
    onLevelChanged: check()
    onPluggedChanged: check()
    onPresentChanged: check()
}
