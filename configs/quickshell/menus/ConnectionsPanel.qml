import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Wayland
import ".."

// SUPER+W (or Settings → Connections): Wi-Fi and Bluetooth on one card.
// Up/Down moves through both lists, Tab jumps between them, Enter acts on a
// row: on a heading it turns the radio on or off; on a network or device it
// connects, or disconnects if it's connected. F forgets a saved network or
// paired device. Esc closes.
// A secured network you haven't joined asks for its password in a field under
// it. Enterprise Wi-Fi (a username as well as a password) is left to nmtui.
// While the card is open, Wi-Fi scans and Bluetooth looks for new devices.
// Quickshell.Networking talks to NetworkManager; Quickshell.Bluetooth to BlueZ
// (`make system` enables both).
PanelWindow {
    id: win
    visible: Menus.connectionsOpen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cozy-archive:connections"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    readonly property int rows: 14
    readonly property int rowHeight: 6 * Theme.unit
    implicitWidth: 120 * Theme.unit + Theme.shadowOffset
    implicitHeight: card.height + Theme.shadowOffset

    // ── the radios ──
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var adapter: Bluetooth.defaultAdapter

    // Scan while the card is open; stop when it closes.
    Binding {
        when: win.wifi !== null
        target: win.wifi
        property: "scannerEnabled"
        value: win.visible && Networking.wifiEnabled
    }
    Binding {
        when: win.adapter !== null
        target: win.adapter
        property: "discovering"
        value: win.visible && win.adapter.enabled
    }

    // Security types a password alone can open (connectWithPsk's own list).
    function pskOnly(net) {
        return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(net.security)
    }
    function secured(net) { return net.security !== WifiSecurityType.Open && net.security !== WifiSecurityType.Owe }

    // ── the list: both sections in one, so Up/Down runs straight through ──
    // Networks: connected, then saved, then by name; devices: connected, then
    // paired, then by name. Order uses only things that rarely change, so
    // rows don't jump around as signal strength wobbles.
    readonly property var networks: {
        if (!wifi || !Networking.wifiEnabled) return []
        return wifi.networks.values
            .filter(n => n.name !== "")
            .sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || a.name.localeCompare(b.name))
    }
    // Unpaired devices without a real name (just an address) are left out:
    // a scan finds dozens of them.
    readonly property var devices: {
        if (!adapter || !adapter.enabled) return []
        return adapter.devices.values
            .filter(d => d.paired || (d.deviceName && d.deviceName !== d.address))
            .sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))
    }
    property var askingFor: null       // the network whose password field is open
    readonly property var list: {
        const out = [{ kind: "wifi" }]
        for (const n of networks) {
            out.push({ kind: "net", net: n })
            if (n === askingFor) out.push({ kind: "psk", net: n })
        }
        out.push({ kind: "bt" })
        for (const d of devices) out.push({ kind: "dev", dev: d })
        return out
    }

    property int focusRow: 0
    property int first: 0
    onFocusRowChanged: {
        if (focusRow < first) first = focusRow
        if (focusRow >= first + rows) first = focusRow - rows + 1
    }
    onListChanged: if (focusRow >= list.length) focusRow = list.length - 1

    property string status: ""
    property bool statusIsError: false
    function say(text, isError) { status = text; statusIsError = !!isError }

    onVisibleChanged: if (visible) {
        focusRow = 0; first = 0; askingFor = null; psk.text = ""
        say("")
        keys.forceActiveFocus()
    }

    // ── actions ──
    function act(row) {
        if (!row) return
        if (row.kind === "wifi") {
            if (!wifi) return say("No Wi-Fi adapter. Is NetworkManager running? (make system)", true)
            Networking.wifiEnabled = !Networking.wifiEnabled
        } else if (row.kind === "bt") {
            if (!adapter) return say("No Bluetooth adapter. Is BlueZ running? (make system)", true)
            if (adapter.state === BluetoothAdapterState.Blocked)
                return say("Bluetooth is blocked by rfkill: rfkill unblock bluetooth", true)
            adapter.enabled = !adapter.enabled
        } else if (row.kind === "net") {
            const n = row.net
            if (n.connected) { n.disconnect(); say("Disconnected from " + n.name) }
            else if (n.known || !secured(n)) { n.connect(); say("Connecting to " + n.name + "…") }
            else if (pskOnly(n)) { askingFor = n; focusRow = list.findIndex(r => r.kind === "psk"); psk.text = ""; psk.forceActiveFocus() }
            else say(n.name + " needs a username too: use nmtui in a terminal", true)
        } else if (row.kind === "dev") {
            const d = row.dev
            if (d.connected) { d.disconnect(); say("Disconnected " + d.name) }
            else if (d.paired) { d.connect(); say("Connecting " + d.name + "…") }
            else {
                // Trusted, so it may reconnect by itself later; connect once paired.
                d.trusted = true
                d.pair()
                say("Pairing with " + d.name + "… (some devices show a code to confirm)")
            }
        }
    }
    function forget(row) {
        if (row?.kind === "net" && row.net.known) { say("Forgot " + row.net.name); row.net.forget() }
        else if (row?.kind === "dev" && row.dev.paired) { say("Forgot " + row.dev.name); row.dev.forget() }
    }
    function submitPsk() {
        const n = askingFor
        if (!n || psk.text === "") return
        n.connectWithPsk(psk.text)
        say("Connecting to " + n.name + "…")
        psk.text = ""
        askingFor = null
        focusRow = list.findIndex(r => r.kind === "net" && r.net === n)
        keys.forceActiveFocus()
    }

    // Failures and pairing, per network and device.
    Instantiator {
        model: win.networks
        delegate: Connections {
            required property var modelData
            target: modelData
            function onConnectionFailed(reason) {
                win.say(reason === ConnectionFailReason.NoSecrets
                        ? "Wrong password for " + modelData.name
                        : "Couldn't connect to " + modelData.name + ": " + ConnectionFailReason.toString(reason), true)
            }
            function onConnectedChanged() { if (modelData.connected) win.say("Connected to " + modelData.name) }
        }
    }
    Instantiator {
        model: win.devices
        delegate: Connections {
            required property var modelData
            target: modelData
            function onPairedChanged() { if (modelData.paired) modelData.connect() }
            function onConnectedChanged() { if (modelData.connected) win.say("Connected " + modelData.name) }
        }
    }

    Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
            const n = win.list.length
            if (event.key === Qt.Key_Escape) Menus.connectionsOpen = false
            else if (event.key === Qt.Key_Down) win.focusRow = Math.min(n - 1, win.focusRow + 1)
            else if (event.key === Qt.Key_Up) win.focusRow = Math.max(0, win.focusRow - 1)
            else if (event.key === Qt.Key_Tab) {
                const bt = win.list.findIndex(r => r.kind === "bt")
                win.focusRow = win.focusRow < bt ? bt : 0
            }
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) win.act(win.list[win.focusRow])
            else if (event.key === Qt.Key_F || event.key === Qt.Key_Delete) win.forget(win.list[win.focusRow])
            else return
            event.accepted = true
        }
    }

    // A small level slot, like the bar's meters.
    component Level: Rectangle {
        property real value: 0
        width: 8 * Theme.unit
        height: 2 * Theme.unit
        color: Theme.bgAlt
        Rectangle {
            x: Theme.borderThin; y: Theme.borderThin
            height: parent.height - 2 * Theme.borderThin
            width: (parent.width - 2 * Theme.borderThin) * Math.max(0, Math.min(1, parent.value))
            color: Theme.accent
        }
        Rectangle { width: parent.width; height: Theme.borderThin; color: Theme.borderShade }
        Rectangle { width: Theme.borderThin; height: parent.height; color: Theme.borderShade }
    }

    Card {
        id: card
        raised: true                 // over the windows: the lighter paper
        width: win.implicitWidth - Theme.shadowOffset
        height: 2 * Theme.borderWidth + 4 * Theme.unit
              + 7 * Theme.unit                                   // title
              + win.rows * win.rowHeight
              + 7 * Theme.unit                                   // status / hint

        Column {
            anchors.fill: parent
            anchors.margins: 2 * Theme.unit

            Text {
                height: 7 * Theme.unit
                leftPadding: 2 * Theme.unit
                verticalAlignment: Text.AlignVCenter
                text: "Connections"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: Theme.textPrimary
            }

            Item {
                width: parent.width
                height: win.rows * win.rowHeight
                clip: true

                // The password field: one input laid over the password row,
                // not part of the rows, which are rebuilt whenever a scan finds
                // a network (typing would be lost with them).
                Rectangle {
                    readonly property int pskRow: win.list.findIndex(r => r.kind === "psk")
                    z: 1                         // above the rows
                    visible: pskRow >= win.first && pskRow < win.first + win.rows
                    x: 4 * Theme.unit
                    y: (pskRow - win.first) * win.rowHeight + (win.rowHeight - height) / 2
                    width: parent.width - 6 * Theme.unit
                    height: 5 * Theme.unit
                    color: Theme.bgAlt
                    Rectangle { width: parent.width; height: Theme.borderThin; color: Theme.borderShade }
                    Rectangle { width: Theme.borderThin; height: parent.height; color: Theme.borderShade }
                    TextInput {
                        id: psk
                        anchors.fill: parent
                        anchors.leftMargin: 2 * Theme.unit
                        anchors.rightMargin: 2 * Theme.unit
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        color: Theme.textPrimary
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !psk.text
                            text: "Password for " + (win.askingFor?.name ?? "") + ", then Enter (Esc to cancel)"
                            font: psk.font
                            color: Theme.textSecondary
                        }
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) win.submitPsk()
                            else if (event.key === Qt.Key_Escape) {
                                const n = win.askingFor
                                psk.text = ""
                                win.askingFor = null
                                win.focusRow = win.list.findIndex(r => r.kind === "net" && r.net === n)
                                keys.forceActiveFocus()
                            } else return
                            event.accepted = true
                        }
                    }
                }

                Repeater {
                    model: win.list.slice(win.first, win.first + win.rows)
                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property int at: win.first + index
                        readonly property bool current: win.focusRow === at
                        readonly property bool heading: modelData.kind === "wifi" || modelData.kind === "bt"

                        y: index * win.rowHeight
                        width: parent.width
                        height: win.rowHeight
                        color: current && modelData.kind !== "psk" ? Theme.accentSolid : "transparent"
                        readonly property color ink: current ? Theme.textOnAccent : Theme.textPrimary
                        readonly property color quiet: current ? Theme.textOnAccent : Theme.textSecondary

                        // ── headings: "Wi-Fi  on" / "Bluetooth  off" ──
                        Text {
                            visible: row.heading
                            anchors.verticalCenter: parent.verticalCenter
                            x: 2 * Theme.unit
                            text: row.modelData.kind === "wifi" ? "Wi-Fi" : "Bluetooth"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            font.bold: true
                            color: row.ink
                        }
                        Text {
                            visible: row.heading
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            anchors.rightMargin: 2 * Theme.unit
                            text: {
                                if (row.modelData.kind === "wifi") {
                                    if (!win.wifi) return "no adapter"
                                    if (!Networking.wifiHardwareEnabled) return "off (hardware switch)"
                                    return Networking.wifiEnabled ? "on" : "off"
                                }
                                if (!win.adapter) return "no adapter"
                                if (win.adapter.state === BluetoothAdapterState.Blocked) return "blocked"
                                return win.adapter.enabled ? "on" : "off"
                            }
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            color: row.quiet
                        }

                        // ── a network: name, then tags and signal on the right ──
                        Text {
                            visible: row.modelData.kind === "net"
                            anchors.verticalCenter: parent.verticalCenter
                            x: 4 * Theme.unit
                            width: parent.width * 0.55
                            elide: Text.ElideRight
                            text: row.modelData.net?.name ?? ""
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            color: row.ink
                        }
                        Row {
                            visible: row.modelData.kind === "net"
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            anchors.rightMargin: 2 * Theme.unit
                            spacing: 2 * Theme.unit
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                readonly property var n: row.modelData.net
                                text: !n ? "" : n.stateChanging ? "…" : n.connected ? "connected" : n.known ? "saved"
                                      : win.secured(n) ? "locked" : "open"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                                color: row.quiet
                            }
                            Level {
                                anchors.verticalCenter: parent.verticalCenter
                                value: row.modelData.net?.signalStrength ?? 0
                            }
                        }

                        // ── a device: name, then state and battery on the right ──
                        Text {
                            visible: row.modelData.kind === "dev"
                            anchors.verticalCenter: parent.verticalCenter
                            x: 4 * Theme.unit
                            width: parent.width * 0.55
                            elide: Text.ElideRight
                            text: row.modelData.dev?.name ?? ""
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            color: row.ink
                        }
                        Row {
                            visible: row.modelData.kind === "dev"
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            anchors.rightMargin: 2 * Theme.unit
                            spacing: 2 * Theme.unit
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                readonly property var d: row.modelData.dev
                                text: !d ? "" : d.pairing ? "pairing…"
                                      : d.state === BluetoothDeviceState.Connecting ? "connecting…"
                                      : d.state === BluetoothDeviceState.Disconnecting ? "…"
                                      : d.connected ? "connected" : d.paired ? "paired" : "new"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                                color: row.quiet
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !!row.modelData.dev?.batteryAvailable
                                text: Math.round((row.modelData.dev?.battery ?? 0) * 100) + "%"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                                color: row.quiet
                            }
                        }

                        MouseArea {
                            visible: row.modelData.kind !== "psk"
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: win.focusRow = row.at
                            onClicked: win.act(row.modelData)
                        }
                    }
                }
            }

            Text {
                height: 7 * Theme.unit
                width: parent.width
                leftPadding: 2 * Theme.unit
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                text: win.status || "Enter connects or switches · Tab: Wi-Fi ↔ Bluetooth · F forgets · Esc closes"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: win.statusIsError ? Theme.alert : Theme.textSecondary
            }
        }
    }
}
