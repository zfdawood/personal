import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Wayland
import ".."

// SUPER+comma (or click the clock): every setting on one low-poly card.
// SUPER+M opens it at the power rows, SUPER+W at Wi-Fi.
//   Up/Down      move through the rows (one list, top to bottom)
//   Left/Right   change a setting, or pick a button on a row of buttons
//   Enter        press the button; on a network or device, connect or
//                disconnect; on Wi-Fi/Bluetooth, show or hide its list
//                (turning it on first if it's off)
//   Tab          jump to the next section (settings, Wi-Fi, Bluetooth)
//   F            forget a saved network or paired device
//   Esc          close
// Settings are saved and applied at once (Settings.qml → apply.py). A secured
// network you haven't joined asks for its password in a field under it.
// Enterprise Wi-Fi (a username too) is left to nmtui. The network and device
// lists start folded away, with what's connected shown on the Wi-Fi and
// Bluetooth rows; SUPER+W opens the card with Wi-Fi's list showing. While a
// list is showing, Wi-Fi scans / Bluetooth looks for new devices; folded, it
// doesn't (a Bluetooth search shares the radio with your headphones).
PanelWindow {
    id: win
    visible: Menus.settingsOpen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cozy-archive:settings"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    readonly property int rowHeight: 8 * Theme.unit
    readonly property int labelWidth: 24 * Theme.unit
    // As tall as its rows, up to 16; the list scrolls past that.
    readonly property int shownRows: Math.min(list.length, 16)
    implicitWidth: 144 * Theme.unit + Theme.shadowOffset
    implicitHeight: card.height + Theme.shadowOffset

    // ── power ──
    // logind's answer to CanHibernate: "yes", or "no" / "na" / "challenge".
    property string canHibernate: ""
    Process {
        id: hibernateCheck
        command: ["busctl", "call", "org.freedesktop.login1", "/org/freedesktop/login1",
                  "org.freedesktop.login1.Manager", "CanHibernate"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.match(/"(\w+)"/)
                win.canHibernate = m ? m[1] : "no"
            }
        }
    }
    function run(cmd) {
        Menus.settingsOpen = false
        // Let the card close before the screen locks or the machine sleeps.
        Qt.callLater(() => Quickshell.execDetached(["sh", "-c", cmd]))
    }

    // ── the radios ──
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var adapter: Bluetooth.defaultAdapter
    Binding {
        when: win.wifi !== null
        target: win.wifi
        property: "scannerEnabled"
        value: win.visible && win.wifiOpen && Networking.wifiEnabled
    }
    Binding {
        when: win.adapter !== null
        target: win.adapter
        property: "discovering"
        value: win.visible && win.btOpen && win.adapter.enabled
    }
    function pskOnly(net) {
        return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(net.security)
    }
    function secured(net) { return net.security !== WifiSecurityType.Open && net.security !== WifiSecurityType.Owe }

    // Networks: connected, then saved, then by name. Devices: connected, then
    // paired, then by name. Only things that rarely change decide the order,
    // so rows don't jump as signal strength wobbles. Unpaired devices with no
    // real name (just an address) are left out: a scan finds dozens.
    readonly property var networks: {
        if (!wifi || !Networking.wifiEnabled) return []
        return wifi.networks.values
            .filter(n => n.name !== "")
            .sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || a.name.localeCompare(b.name))
    }
    readonly property var devices: {
        if (!adapter || !adapter.enabled) return []
        return adapter.devices.values
            .filter(d => d.paired || (d.deviceName && d.deviceName !== d.address))
            .sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))
    }
    property var askingFor: null       // the network whose password field is open
    // Whether each section's list is showing (folded by default).
    property bool wifiOpen: false
    property bool btOpen: false
    // What a folded section says on its row: what's connected, else how many.
    function summary(items, noun) {
        const on = items.filter(x => x.connected).map(x => x.name)
        return on.length ? on.join(", ")
             : items.length ? items.length + " " + noun + (items.length === 1 ? "" : "s") : ""
    }

    // ── the rows ──
    //   choice   chips; the chosen one is filled, Left/Right changes it
    //   buttons  chips that each do something; Left/Right picks, Enter presses
    //   net/psk/dev   a network, its password field, a Bluetooth device
    // `anchor` is where SUPER+M / SUPER+W open the card; `section` rows are
    // where Tab stops.
    readonly property string lockCmd:
        "pgrep -x hypridle >/dev/null && loginctl lock-session || quickshell ipc call lock lock"
    readonly property var list: {
        const out = [
            { kind: "choice", label: "Mode",
              choices: [["light", "Day"], ["dark", "Night"]],
              get: () => Settings.mode, set: v => Settings.mode = v },
            { kind: "choice", label: "Keyboard",
              choices: [["qwerty", "QWERTY"], ["dvorak", "Dvorak"], ["dvorak-native", "Dvorak keyboard"]],
              get: () => Settings.keyboard, set: v => Settings.keyboard = v },
            { kind: "choice", label: "Clock",
              choices: [[false, "12-hour"], [true, "24-hour"]],
              get: () => Settings.clock24h, set: v => Settings.clock24h = v },
            { kind: "buttons", label: "Wallpaper",
              buttons: [{ text: "Grow new vines", act: () => Settings.wallpaperSeed = Settings.wallpaperSeed + 1 }] },
            { kind: "buttons", label: "Colors",
              buttons: [{ text: "Edit the palette", act: () => Menus.toggleColors() }] },
            { kind: "buttons", label: "Session", anchor: "power",
              buttons: [{ text: "Lock", act: () => win.run(win.lockCmd) },
                        // Ends the logind session: back to the login card.
                        { text: "Log out", act: () => win.run("loginctl terminate-session \"$XDG_SESSION_ID\" || hyprctl dispatch exit") }] },
            { kind: "buttons", label: "Power",
              buttons: [{ text: "Suspend",   act: () => win.run("systemctl suspend") },
                        { text: "Hibernate", act: () => win.run("systemctl hibernate"),
                          disabled: win.canHibernate !== "yes",
                          why: win.canHibernate === "" ? "Checking whether this machine can hibernate…"
                             : "Hibernate needs swap at least as big as RAM: see README → Power" },
                        { text: "Restart",   act: () => win.run("systemctl reboot") },
                        { text: "Shut down", act: () => win.run("systemctl poweroff") }] },
            { kind: "choice", label: "Wi-Fi", anchor: "wifi", section: true,
              open: win.wifiOpen, summary: summary(networks, "network"),
              toggleOpen: () => { win.wifiOpen = !win.wifiOpen; if (!win.wifiOpen) win.askingFor = null },
              choices: [[true, "On"], [false, "Off"]],
              get: () => Networking.wifiEnabled, set: v => Networking.wifiEnabled = v,
              note: !wifi ? "no adapter" : !Networking.wifiHardwareEnabled ? "hardware switch is off" : "" },
        ]
        if (wifiOpen) for (const n of networks) {
            out.push({ kind: "net", net: n })
            if (n === askingFor) out.push({ kind: "psk", net: n })
        }
        out.push({ kind: "choice", label: "Bluetooth", anchor: "bluetooth", section: true,
                   open: win.btOpen, summary: summary(devices.filter(d => d.paired), "paired device"),
                   toggleOpen: () => { win.btOpen = !win.btOpen },
                   choices: [[true, "On"], [false, "Off"]],
                   get: () => !!adapter && adapter.enabled,
                   set: v => { if (adapter) adapter.enabled = v },
                   note: !adapter ? "no adapter"
                       : adapter.state === BluetoothAdapterState.Blocked ? "blocked: rfkill unblock bluetooth" : "" })
        if (btOpen) for (const d of devices) out.push({ kind: "dev", dev: d })
        return out
    }

    property int focusRow: 0
    property int focusChip: 0          // on a row of buttons, which one
    property int first: 0
    onFocusRowChanged: {
        focusChip = 0
        if (focusRow < first) first = focusRow
        if (focusRow >= first + shownRows) first = focusRow - shownRows + 1
        explain()
    }
    onFocusChipChanged: explain()
    // A disabled button says why when you land on it.
    function explain() {
        const b = list[focusRow]?.buttons?.[focusChip]
        say(b?.disabled ? b.why : "")
    }
    onListChanged: {
        if (focusRow >= list.length) focusRow = list.length - 1
        // A shorter list (Wi-Fi turned off, say) mustn't leave it scrolled past the top.
        first = Math.max(0, Math.min(first, list.length - shownRows))
    }

    property string status: ""
    property bool statusIsError: false
    function say(text, isError) { status = text; statusIsError = !!isError }

    onVisibleChanged: if (visible) {
        askingFor = null; psk.text = ""
        wifiOpen = Menus.settingsAt === "wifi"
        btOpen = false
        hibernateCheck.running = true
        const at = Menus.settingsAt ? list.findIndex(r => r.anchor === Menus.settingsAt) : 0
        first = 0
        focusRow = Math.max(0, at)
        say("")
        keys.forceActiveFocus()
    }

    // ── actions ──
    function step(dir) {
        const r = list[focusRow]
        if (!r) return
        if (r.kind === "choice") {
            if (r.note) return
            const values = r.choices.map(c => c[0])
            const i = values.indexOf(r.get())
            r.set(values[Math.max(0, Math.min(values.length - 1, i + dir))])
        } else if (r.kind === "buttons") {
            focusChip = Math.max(0, Math.min(r.buttons.length - 1, focusChip + dir))
        }
    }
    function press(r) {
        if (!r) return
        if (r.kind === "buttons") {
            const b = r.buttons[focusChip]
            if (b && !b.disabled) b.act()
        } else if (r.kind === "choice" && r.section) {
            if (r.note === "no adapter")
                return say(r.label === "Wi-Fi" ? "No Wi-Fi adapter. Is NetworkManager running? (make system)"
                                               : "No Bluetooth adapter. Is BlueZ running? (make system)", true)
            if (r.note) return
            // Off: turn it on and show its list. On: show or hide the list.
            if (!r.get()) { r.set(true); if (!r.open) r.toggleOpen() }
            else r.toggleOpen()
        } else if (r.kind === "net") {
            const n = r.net
            if (n.connected) { n.disconnect(); say("Disconnected from " + n.name) }
            else if (n.known || !secured(n)) { n.connect(); say("Connecting to " + n.name + "…") }
            else if (pskOnly(n)) {
                askingFor = n
                focusRow = list.findIndex(x => x.kind === "psk")
                psk.text = ""
                psk.forceActiveFocus()
            }
            else say(n.name + " needs a username too: use nmtui in a terminal", true)
        } else if (r.kind === "dev") {
            const d = r.dev
            if (d.connected) { d.disconnect(); say("Disconnected " + d.name) }
            else if (d.paired) { d.connect(); say("Connecting " + d.name + "…") }
            else {
                // Trusted, so it may reconnect by itself later; it connects once paired.
                d.trusted = true
                d.pair()
                say("Pairing with " + d.name + "… (some devices show a code to confirm)")
            }
        }
    }
    function forget(r) {
        if (r?.kind === "net" && r.net.known) { say("Forgot " + r.net.name); r.net.forget() }
        else if (r?.kind === "dev" && r.dev.paired) { say("Forgot " + r.dev.name); r.dev.forget() }
    }
    function closePsk() {
        const n = askingFor
        psk.text = ""
        askingFor = null
        focusRow = list.findIndex(x => x.kind === "net" && x.net === n)
        keys.forceActiveFocus()
    }
    function submitPsk() {
        const n = askingFor
        if (!n || psk.text === "") return
        n.connectWithPsk(psk.text)
        closePsk()
        say("Connecting to " + n.name + "…")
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
            const k = event.key
            if (k === Qt.Key_Escape) Menus.settingsOpen = false
            else if (k === Qt.Key_Down) win.focusRow = Math.min(n - 1, win.focusRow + 1)
            else if (k === Qt.Key_Up) win.focusRow = Math.max(0, win.focusRow - 1)
            else if (k === Qt.Key_Left) win.step(-1)
            else if (k === Qt.Key_Right) win.step(1)
            else if (k === Qt.Key_Tab) {
                const next = win.list.findIndex((r, i) => i > win.focusRow && r.section)
                win.focusRow = next >= 0 ? next : 0
            }
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) win.press(win.list[win.focusRow])
            else if (k === Qt.Key_F || k === Qt.Key_Delete) win.forget(win.list[win.focusRow])
            else return
            event.accepted = true
        }
    }

    // A chip: a raised plate when chosen (filled) or a button; flat words otherwise.
    component Chip: Card {
        id: chip
        property string text: ""
        property bool chosen: false     // a choice that's selected
        property bool button: false     // a button (always raised)
        property bool marked: false     // the button Left/Right is on
        property bool off: false        // a disabled button
        signal clicked()

        chamfer: Theme.unit
        dropShadow: chosen || button
        fill: chosen ? Theme.accentSolid : Theme.bgRaised
        lit: chosen || button ? Theme.highlightRaised : Theme.bgRaised
        shade: chosen || button ? Theme.shadow : Theme.bgRaised
        width: chipLabel.implicitWidth + 6 * Theme.unit
        height: 6 * Theme.unit

        // The button Left/Right is on: a focus-colored line under its label.
        Rectangle {
            visible: chip.marked
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theme.unit
            width: chipLabel.implicitWidth
            height: Theme.borderWidth
            color: Theme.focusBorder
        }
        Text {
            id: chipLabel
            anchors.centerIn: parent
            text: chip.text
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            color: chip.off ? Theme.textTertiary : chip.chosen ? Theme.textOnAccent : Theme.textPrimary
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: chip.off ? Qt.ArrowCursor : Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    // A small level slot, like the bar's meters (Wi-Fi signal).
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
              + win.shownRows * win.rowHeight
              + 7 * Theme.unit                                   // status

        Column {
            anchors.fill: parent
            anchors.margins: 2 * Theme.unit

            Text {
                height: 7 * Theme.unit
                leftPadding: 2 * Theme.unit
                verticalAlignment: Text.AlignVCenter
                text: "Settings"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: Theme.textPrimary
            }

            Item {
                width: parent.width
                height: win.shownRows * win.rowHeight
                clip: true

                // The password field: one input laid over the password row,
                // not part of the rows, which are rebuilt whenever a scan finds
                // a network (typing would be lost with them).
                Rectangle {
                    readonly property int pskRow: win.list.findIndex(r => r.kind === "psk")
                    z: 1                         // above the rows
                    visible: pskRow >= win.first && pskRow < win.first + win.shownRows
                    x: win.labelWidth
                    y: (pskRow - win.first) * win.rowHeight + (win.rowHeight - height) / 2
                    width: parent.width - win.labelWidth - 2 * Theme.unit
                    height: 6 * Theme.unit
                    color: Theme.bgAlt
                    Rectangle { width: parent.width; height: Theme.borderThin; color: Theme.borderShade }
                    Rectangle { width: Theme.borderThin; height: parent.height; color: Theme.borderShade }
                    Rectangle { y: parent.height - Theme.borderThin; width: parent.width; height: Theme.borderThin; color: Theme.highlightRaised }
                    Rectangle { x: parent.width - Theme.borderThin; width: Theme.borderThin; height: parent.height; color: Theme.highlightRaised }
                    TextInput {
                        id: psk
                        anchors.fill: parent
                        anchors.leftMargin: 2 * Theme.unit
                        anchors.rightMargin: 2 * Theme.unit
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        passwordCharacter: "•"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        color: Theme.textPrimary
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !psk.text
                            text: "password for " + (win.askingFor?.name ?? "")
                            font: psk.font
                            color: Theme.textSecondary
                        }
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) win.submitPsk()
                            else if (event.key === Qt.Key_Escape) win.closePsk()
                            else return
                            event.accepted = true
                        }
                    }
                }

                Repeater {
                    model: win.list.slice(win.first, win.first + win.shownRows)
                    delegate: Item {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property int at: win.first + index
                        readonly property bool focused: win.focusRow === at
                        readonly property string kind: modelData.kind
                        readonly property bool hasChips: kind === "choice" || kind === "buttons"
                        readonly property bool isItem: kind === "net" || kind === "dev"

                        y: index * win.rowHeight
                        width: parent.width
                        height: win.rowHeight

                        // Focused row: the same solid marker as the active workspace.
                        Rectangle {
                            visible: row.focused
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.borderWidth
                            height: 4 * Theme.unit
                            color: Theme.focusBorder
                        }

                        // ── label; section headings (Wi-Fi, Bluetooth) in bold ──
                        Text {
                            visible: row.hasChips
                            x: 2 * Theme.unit
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.label ?? ""
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            font.bold: !!row.modelData.section
                            color: row.modelData.section ? Theme.textPrimary : Theme.textSecondary
                        }

                        // ── chips ──
                        Row {
                            visible: row.hasChips
                            x: win.labelWidth
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2 * Theme.unit

                            Repeater {
                                model: row.kind === "choice" && !row.modelData.note ? row.modelData.choices : []
                                delegate: Chip {
                                    required property var modelData
                                    text: modelData[1]
                                    chosen: row.modelData.get() === modelData[0]
                                    onClicked: { win.focusRow = row.at; row.modelData.set(modelData[0]) }
                                }
                            }
                            Repeater {
                                model: row.kind === "buttons" ? row.modelData.buttons : []
                                delegate: Chip {
                                    required property var modelData
                                    required property int index
                                    text: modelData.text
                                    button: true
                                    off: !!modelData.disabled
                                    marked: row.focused && win.focusChip === index && row.modelData.buttons.length > 1
                                    onClicked: {
                                        win.focusRow = row.at
                                        win.focusChip = index
                                        if (!modelData.disabled) modelData.act()
                                    }
                                }
                            }
                            // A radio with no adapter, or blocked: say so instead of chips.
                            Text {
                                visible: row.kind === "choice" && !!row.modelData.note
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.modelData.note ?? ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                                color: Theme.textSecondary
                            }
                        }

                        // ── Wi-Fi / Bluetooth, while on: what's connected and a
                        //    › to show the list; "hide" while it's showing ──
                        Text {
                            id: fold
                            readonly property bool shown: !!row.modelData.section && !row.modelData.note
                                                          && row.modelData.get()
                            visible: shown
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            anchors.rightMargin: 2 * Theme.unit
                            width: Math.min(implicitWidth, parent.width / 2)
                            horizontalAlignment: Text.AlignRight
                            elide: Text.ElideLeft          // keep the › when a name is long
                            text: !shown ? "" : row.modelData.open ? "hide"
                                : (row.modelData.summary ? row.modelData.summary + "  ›" : "›")
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            color: Theme.textSecondary
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { win.focusRow = row.at; row.modelData.toggleOpen() }
                            }
                        }

                        // ── a network or device: name, then its state on the right ──
                        Text {
                            visible: row.isItem
                            x: win.labelWidth
                            anchors.verticalCenter: parent.verticalCenter
                            width: (parent.width - win.labelWidth) * 0.6
                            elide: Text.ElideRight
                            text: row.kind === "net" ? row.modelData.net.name
                                : row.kind === "dev" ? row.modelData.dev.name : ""
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            color: Theme.textPrimary
                        }
                        Row {
                            visible: row.isItem
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            anchors.rightMargin: 2 * Theme.unit
                            spacing: 2 * Theme.unit
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: {
                                    if (row.kind === "net") {
                                        const n = row.modelData.net
                                        return n.stateChanging ? "…" : n.connected ? "connected" : n.known ? "saved"
                                             : win.secured(n) ? "locked" : "open"
                                    }
                                    if (row.kind === "dev") {
                                        const d = row.modelData.dev
                                        return d.pairing ? "pairing…"
                                             : d.state === BluetoothDeviceState.Connecting ? "connecting…"
                                             : d.state === BluetoothDeviceState.Disconnecting ? "…"
                                             : d.connected ? "connected" : d.paired ? "paired" : "new"
                                    }
                                    return ""
                                }
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                                color: Theme.textSecondary
                            }
                            // Battery, where a device reports it (hearing aids often do).
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: row.kind === "dev" && row.modelData.dev.batteryAvailable
                                text: row.kind === "dev" ? Math.round(row.modelData.dev.battery * 100) + "%" : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                                color: Theme.textSecondary
                            }
                            Level {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: row.kind === "net"
                                value: row.kind === "net" ? row.modelData.net.signalStrength : 0
                            }
                        }
                        MouseArea {
                            visible: row.isItem
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { win.focusRow = row.at; win.press(row.modelData) }
                        }
                    }
                }
            }

            // What just happened, or why a button is off. Empty otherwise.
            Text {
                height: 7 * Theme.unit
                width: parent.width
                leftPadding: 2 * Theme.unit
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                text: win.status
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: win.statusIsError ? Theme.alert : Theme.textSecondary
            }
        }
    }
}
