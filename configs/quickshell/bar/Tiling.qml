import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// The bar's tiling switch: a thumbnail of the current layout and its name.
// Click it (or SUPER+Tab to step through) for the menu of all four, each with
// a line on how it places windows. The thumbnail's filled tile is where the
// next window you open will land.
Item {
    id: root
    required property var barWindow   // the bar's PanelWindow: the menu hangs off it
    property real menuY: 0            // where the menu's top goes, in the bar window

    property bool open: false
    property int focusRow: 0
    implicitWidth: row.implicitWidth
    implicitHeight: 5 * Theme.unit

    readonly property var info: ({
        dwindle:   { name: "dwindle",   how: "Each new window splits the focused one in half. SUPER+X turns the split." },
        master:    { name: "master",    how: "One big window; the rest stack beside it. SUPER+X moves the stack." },
        scrolling: { name: "scrolling", how: "Full-height columns on a strip that scrolls sideways." },
        monocle:   { name: "monocle",   how: "One window fills the screen. SUPER+SHIFT+[ ] flips through them." },
    })

    function choose(layout) {
        Settings.layout = layout
        open = false
    }

    onOpenChanged: if (open) {
        focusRow = Math.max(0, Settings.layouts.indexOf(Settings.layout))
        keys.forceActiveFocus()
    }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.labelGap

        TilingDiagram {
            anchors.verticalCenter: parent.verticalCenter
            layout: Settings.layout
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: (root.info[Settings.layout]?.name ?? Settings.layout) + (root.open ? " ▴" : " ▾")
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            color: Theme.textPrimary
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.open = !root.open
    }

    // ── the menu: a card hanging one gap below the bar, under the switch ──
    PopupWindow {
        id: menu
        visible: root.open
        color: "transparent"

        readonly property int rowHeight: 8 * Theme.unit
        readonly property int nameWidth: 34 * Theme.unit
        implicitWidth: 176 * Theme.unit + Theme.shadowOffset
        implicitHeight: card.height + Theme.shadowOffset

        anchor.window: root.barWindow
        // The menu's thumbnails line up under the bar's: past the card's bevel,
        // its 2-unit margin and the row's 2-unit indent.
        anchor.rect.x: root.mapToItem(null, 0, 0).x - Theme.borderWidth - 4 * Theme.unit
        anchor.rect.y: root.menuY
        anchor.rect.width: 1
        anchor.rect.height: 1
        anchor.edges: Edges.Top | Edges.Left
        anchor.gravity: Edges.Bottom | Edges.Right

        // Up/down (arrows or the vim-position keys) pick, Enter chooses, Esc closes.
        Item {
            id: keys
            focus: true
            Keys.onPressed: event => {
                const n = Settings.layouts.length
                const dir = Settings.direction(event)
                if (event.key === Qt.Key_Escape) root.open = false
                else if (dir === "down") root.focusRow = Math.min(n - 1, root.focusRow + 1)
                else if (dir === "up") root.focusRow = Math.max(0, root.focusRow - 1)
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.choose(Settings.layouts[root.focusRow])
                else return
                event.accepted = true
            }
        }

        Card {
            id: card
            width: menu.implicitWidth - Theme.shadowOffset
            height: 2 * Theme.borderWidth + 4 * Theme.unit
                  + 7 * Theme.unit                                  // title
                  + Settings.layouts.length * menu.rowHeight
                  + 7 * Theme.unit                                  // hint

            Column {
                anchors.fill: parent
                anchors.margins: 2 * Theme.unit

                Text {
                    height: 7 * Theme.unit
                    leftPadding: 2 * Theme.unit
                    verticalAlignment: Text.AlignVCenter
                    text: "Tiling"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    color: Theme.textPrimary
                }

                Repeater {
                    model: Settings.layouts
                    delegate: Item {
                        id: item
                        required property string modelData
                        required property int index
                        readonly property bool chosen: Settings.layout === modelData
                        readonly property bool focused: root.focusRow === index || hover.containsMouse

                        width: parent.width
                        height: menu.rowHeight

                        // The row under the keys or the pointer: the same solid
                        // marker as the active workspace and the settings menu.
                        Rectangle {
                            visible: item.focused
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.borderWidth
                            height: 4 * Theme.unit
                            color: Theme.focusBorder
                        }

                        TilingDiagram {
                            x: 2 * Theme.unit
                            anchors.verticalCenter: parent.verticalCenter
                            layout: item.modelData
                            ink: item.chosen ? Theme.textPrimary : Theme.textTertiary
                            fresh: item.chosen ? Theme.accent : Theme.textTertiary
                        }

                        // The layout in use is a raised, filled plate, as in settings.
                        Card {
                            id: chip
                            x: 10 * Theme.unit
                            anchors.verticalCenter: parent.verticalCenter
                            chamfer: Theme.unit
                            dropShadow: item.chosen
                            fill: item.chosen ? Theme.accentSolid : Theme.bgPrimary
                            lit: item.chosen ? Theme.highlight : Theme.bgPrimary
                            shade: item.chosen ? Theme.shadow : Theme.bgPrimary
                            width: name.implicitWidth + 4 * Theme.unit
                            height: 6 * Theme.unit

                            Text {
                                id: name
                                anchors.centerIn: parent
                                text: root.info[item.modelData]?.name ?? item.modelData
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                                color: item.chosen ? Theme.onAccentSolid : Theme.textPrimary
                            }
                        }

                        Text {
                            x: menu.nameWidth
                            width: parent.width - x - 2 * Theme.unit
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.info[item.modelData]?.how ?? ""
                            elide: Text.ElideRight
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            color: Theme.textSecondary
                        }

                        MouseArea {
                            id: hover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.choose(item.modelData)
                        }
                    }
                }

                Text {
                    height: 7 * Theme.unit
                    leftPadding: 2 * Theme.unit
                    verticalAlignment: Text.AlignVCenter
                    text: "Filled tile: where a new window lands. SUPER+Tab steps through."
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    color: Theme.textSecondary
                }
            }
        }
    }

    // A click anywhere else closes the menu. The bar is in the grab too, so
    // clicking the switch again toggles it instead of closing and reopening.
    HyprlandFocusGrab {
        windows: [menu, root.barWindow]
        active: root.open
        onCleared: root.open = false
    }
}
