import QtQuick
import ".."

// A short mono label and a proportionally-filled track, cut into the card
// like a slot. No icon, no percentage: reads as an instrument.
Row {
    id: meter
    spacing: Theme.labelGap
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

    property string label: ""
    property color labelColor: Theme.textSecondary
    property real value: 0.0                 // 0.0–1.0
    property color fillColor: Theme.accent
    // Horizontal bands instead of one color, top to bottom (e.g. a flag).
    // Leftover pixels go to the middle bands, so the bands stay symmetric:
    // 5 bands in the 6px fill are 1-1-2-1-1.
    property var stripes: []
    // A 1px mark at the fill's end, in the primary ink, for fills too pale to
    // see against the slot on their own (the level is read at that edge).
    property bool endMark: false

    function bandHeights(h, n) {
        const base = Math.floor(h / n), extra = h - base * n
        const lo = Math.floor((n - extra) / 2)
        return Array.from({ length: n }, (_, i) => base + (i >= lo && i < lo + extra ? 1 : 0))
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: meter.label
        color: meter.labelColor
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
    }

    // A slot cut into the card. Light from the top left means the slot's
    // top/left inner walls are in shadow and its bottom/right walls catch light.
    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: 12 * Theme.unit
        height: 2 * Theme.unit
        radius: Theme.radius
        color: Theme.bgAlt

        Rectangle {
            id: fill
            x: Theme.borderThin
            y: Theme.borderThin
            height: parent.height - 2 * Theme.borderThin
            width: Math.max(0, (parent.width - 2 * Theme.borderThin) * Math.max(0, Math.min(1, meter.value)))
            radius: Theme.radius
            clip: true
            color: meter.stripes.length ? "transparent" : meter.fillColor
            Behavior on width {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
            // Sheen: the fill's top row, a touch lighter (solid fills only).
            Rectangle {
                visible: !meter.stripes.length
                width: parent.width; height: 1
                color: Qt.lighter(meter.fillColor, 1.15)
            }
            Column {
                visible: meter.stripes.length > 0
                Repeater {
                    model: meter.stripes.length
                    Rectangle {
                        required property int index
                        width: fill.width
                        height: meter.bandHeights(fill.height, meter.stripes.length)[index]
                        color: meter.stripes[index]
                    }
                }
            }
            Rectangle {
                visible: meter.endMark && fill.width > 0
                x: parent.width - 1
                width: 1; height: parent.height
                color: Theme.textPrimary
            }
        }

        // Walls, drawn over the fill so it sits inside the slot.
        Rectangle { x: 0; y: 0; width: track.width; height: Theme.borderThin; color: Theme.borderShade }
        Rectangle { x: 0; y: 0; width: Theme.borderThin; height: track.height; color: Theme.borderShade }
        Rectangle { x: 0; y: track.height - Theme.borderThin; width: track.width; height: Theme.borderThin; color: Theme.highlight }
        Rectangle { x: track.width - Theme.borderThin; y: 0; width: Theme.borderThin; height: track.height; color: Theme.highlight }
    }
}
