import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

// SUPER+M (or click "power" in the bar): lock, suspend, hibernate, log out,
// restart, shut down. Up/Down and Enter, or the underlined letter; Esc closes.
// Hibernate is offered only when logind says this machine can (it needs swap
// at least as big as RAM; see README → Power); otherwise it says why.
// Before any sleep, cozy-bluetooth-sleep turns Bluetooth off cleanly, and
// hypridle locks the screen.
PanelWindow {
    id: win
    visible: Menus.powerOpen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "cozy-archive:power"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    readonly property int rowHeight: 7 * Theme.unit
    implicitWidth: 80 * Theme.unit + Theme.shadowOffset
    implicitHeight: card.height + Theme.shadowOffset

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

    readonly property string lockCmd:
        "pgrep -x hypridle >/dev/null && loginctl lock-session || quickshell ipc call lock lock"
    readonly property var actions: [
        { key: "l", label: "Lock",      cmd: lockCmd },
        { key: "s", label: "Suspend",   cmd: "systemctl suspend" },
        { key: "h", label: "Hibernate", cmd: "systemctl hibernate",
          disabled: canHibernate !== "yes",
          why: canHibernate === "" ? "checking…" : "needs swap as big as RAM (README → Power)" },
        // Ends the logind session: back to the login card under greetd, or to
        // the TTY login after start-hyprland.
        { key: "o", label: "Log out",   cmd: "loginctl terminate-session \"$XDG_SESSION_ID\" || hyprctl dispatch exit" },
        { key: "r", label: "Restart",   cmd: "systemctl reboot" },
        { key: "d", label: "Shut down", cmd: "systemctl poweroff" },
    ]
    property int focusRow: 0

    function run(a) {
        if (!a || a.disabled) return
        Menus.powerOpen = false
        // Let the menu close before the screen locks or the machine sleeps.
        Qt.callLater(() => Quickshell.execDetached(["sh", "-c", a.cmd]))
    }

    onVisibleChanged: if (visible) {
        focusRow = 0
        hibernateCheck.running = true
        keys.forceActiveFocus()
    }

    Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
            const n = win.actions.length
            if (event.key === Qt.Key_Escape) Menus.powerOpen = false
            else if (event.key === Qt.Key_Down) win.focusRow = Math.min(n - 1, win.focusRow + 1)
            else if (event.key === Qt.Key_Up) win.focusRow = Math.max(0, win.focusRow - 1)
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) win.run(win.actions[win.focusRow])
            else {
                const a = win.actions.find(x => x.key === event.text.toLowerCase())
                if (!a) return
                win.run(a)
            }
            event.accepted = true
        }
    }

    Card {
        id: card
        raised: true                 // over the windows: the lighter paper
        width: win.implicitWidth - Theme.shadowOffset
        height: 2 * Theme.borderWidth + 4 * Theme.unit
              + 7 * Theme.unit                                   // title
              + win.actions.length * win.rowHeight
              + 7 * Theme.unit                                   // hint

        Column {
            anchors.fill: parent
            anchors.margins: 2 * Theme.unit

            Text {
                height: 7 * Theme.unit
                leftPadding: 2 * Theme.unit
                verticalAlignment: Text.AlignVCenter
                text: "Power"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: Theme.textPrimary
            }

            Repeater {
                model: win.actions
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool current: win.focusRow === index
                    readonly property bool off: !!modelData.disabled

                    width: parent.width
                    height: win.rowHeight
                    color: current && !off ? Theme.accentSolid : "transparent"

                    // The focused row on a disabled action: the settings menu's marker.
                    Rectangle {
                        visible: row.current && row.off
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.borderWidth
                        height: 4 * Theme.unit
                        color: Theme.focusBorder
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 2 * Theme.unit
                        // The letter that triggers it, underlined where it first appears.
                        readonly property int at: row.modelData.label.toLowerCase().indexOf(row.modelData.key)
                        text: row.modelData.label.slice(0, at) + "<u>" + row.modelData.label.slice(at, at + 1)
                              + "</u>" + row.modelData.label.slice(at + 1)
                        textFormat: Text.StyledText
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        color: row.off ? Theme.textTertiary
                             : row.current ? Theme.textOnAccent : Theme.textPrimary
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.right: parent.right
                        anchors.rightMargin: 2 * Theme.unit
                        visible: row.off
                        text: row.modelData.why || ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        color: Theme.textSecondary
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: row.off ? Qt.ArrowCursor : Qt.PointingHandCursor
                        onEntered: win.focusRow = row.index
                        onClicked: win.run(row.modelData)
                    }
                }
            }

            Text {
                height: 7 * Theme.unit
                leftPadding: 2 * Theme.unit
                verticalAlignment: Text.AlignVCenter
                text: "Enter or the underlined letter. Esc closes."
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: Theme.textSecondary
            }
        }
    }
}
