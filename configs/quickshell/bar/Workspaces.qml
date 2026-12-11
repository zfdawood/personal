import QtQuick
import Quickshell.Hyprland
import ".."

// Workspaces 1–5 as plain numerals. The active one gets a solid bar under it;
// occupied ones are in full ink, empty ones faded. A fixed 1..count row reads
// as a fixed set of drawers rather than a shifting list. Click to switch.
//
// Each monitor has its own 1–5 (hyprland.lua, "Workspaces"): Hyprland ids in
// sets of ten, monitor 0 on 1–5, monitor 1 on 11–15. This bar shows the set
// its monitor is on. With the external unplugged, SUPER+O puts the laptop on
// the external's set, and a label says so.
Row {
    id: strip
    spacing: Theme.unit

    property int count: 5
    property string screenName: ""
    readonly property int setSize: 10
    readonly property var setNames: ["laptop", "external"]

    // The Hyprland monitor this bar sits on; falls back to the global focus
    // if it can't be matched (e.g. before the first IPC refresh).
    readonly property var monitor:
        Hyprland.monitors.values.find(m => m.name === strip.screenName) ?? null
    readonly property var shownWorkspace:
        monitor?.activeWorkspace ?? Hyprland.focusedWorkspace

    // This monitor's rank, the same rule as hyprland.lua's ranked(): the
    // built-in panel (eDP-*) first, the rest left to right.
    readonly property int rank: {
        const ms = Hyprland.monitors.values.slice().sort((a, b) => {
            const ai = a.name.startsWith("eDP"), bi = b.name.startsWith("eDP");
            return ai !== bi ? (ai ? -1 : 1) : a.x - b.x;
        });
        const i = ms.findIndex(m => m.name === strip.screenName);
        return i < 0 ? 0 : i;
    }
    // The set on show: the active workspace's, or this monitor's own.
    readonly property int shownSet: {
        const id = strip.shownWorkspace?.id ?? 0;
        return id > 0 ? Math.floor((id - 1) / strip.setSize) : strip.rank;
    }

    Text {
        visible: strip.shownSet !== strip.rank
        anchors.top: parent.top
        text: strip.setNames[strip.shownSet] ?? ("set " + (strip.shownSet + 1))
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        color: Theme.textTertiary
    }

    Repeater {
        model: strip.count
        delegate: Item {
            id: cell
            required property int index
            readonly property int wsId: strip.shownSet * strip.setSize + index + 1

            readonly property var hlWs:
                Hyprland.workspaces.values.find(w => w.id === wsId) ?? null
            readonly property bool occupied: hlWs !== null
            readonly property bool active: strip.shownWorkspace?.id === wsId

            width: 4 * Theme.unit
            height: 5 * Theme.unit

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                text: cell.index + 1
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: cell.active || cell.occupied ? Theme.textPrimary : Theme.textTertiary
            }

            // The marker: a solid bar for the active workspace.
            Rectangle {
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                width: 3 * Theme.unit
                height: Theme.borderWidth
                color: Theme.focusBorder
                visible: cell.active
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                // 0.57: `dispatch` takes a Lua dispatcher expression, not hyprlang.
                // on_current_monitor: the click focused this bar's monitor, so
                // the workspace opens here even if Hyprland had it elsewhere.
                onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + cell.wsId + ", on_current_monitor = true })")
            }
        }
    }
}
