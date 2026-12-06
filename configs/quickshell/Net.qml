pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking

// Whether this machine is online, for the bar's network meter, read from
// NetworkManager (Quickshell.Networking, the same service the settings menu's
// Wi-Fi rows use). A wired connection wins over Wi-Fi, as it does in
// NetworkManager's own routing.
//   kind      "wired", "wifi" or "offline"
//   name      the Wi-Fi network's name ("" otherwise)
//   strength  0.0–1.0: Wi-Fi signal; a wired link is full
//   limited   connected, but NetworkManager's check can't reach the internet
//             (no route, or a captive portal waiting for a login page)
Singleton {
    id: root

    readonly property var devices: Networking.devices.values
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi && d.connected) ?? null
    readonly property var network: wifi ? (wifi.networks.values.find(n => n.connected) ?? null) : null

    readonly property string kind: wired ? "wired" : wifi ? "wifi" : "offline"
    readonly property string name: !wired && network ? network.name : ""
    readonly property real strength: wired ? 1 : network ? network.signalStrength : 0
    // Only trusted when NetworkManager's connectivity check is on (Arch ships
    // it off); Unknown means it isn't, and then a link counts as online.
    readonly property bool limited: kind !== "offline"
        && (Networking.connectivity === NetworkConnectivity.Limited
            || Networking.connectivity === NetworkConnectivity.Portal)
}
