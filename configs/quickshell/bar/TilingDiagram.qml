import QtQuick
import ".."

// A thumbnail of how a layout tiles four windows: each tile an outline, and
// the filled one is where the next window you open will land.
Item {
    id: diagram
    property string layout: "dwindle"
    property color ink: Theme.textSecondary
    property color fresh: Theme.accent

    width: 6 * Theme.unit
    height: 4 * Theme.unit
    clip: true                      // scrolling's last column runs off the edge

    // Tiles as fractions of the box: [x, y, w, h, isWhereTheNextOneGoes].
    readonly property var tiles: ({
        // Each window splits the newest one in half, spiralling into the corner.
        dwindle:   [[0, 0, .5, 1], [.5, 0, .5, .5], [.5, .5, .25, .5], [.75, .5, .25, .5, true]],
        // One main window; the rest stack beside it, the newest at the bottom.
        master:    [[0, 0, .55, 1], [.55, 0, .45, .34], [.55, .34, .45, .33], [.55, .67, .45, .33, true]],
        // Full-height columns on a strip that scrolls; new ones open to the right.
        scrolling: [[-.25, 0, .45, 1], [.25, 0, .5, 1], [.8, 0, .45, 1, true]],
        // One window at a time, the others stacked underneath it.
        monocle:   [[.25, 0, .75, .75], [.125, .125, .75, .75], [0, .25, .75, .75, true]],
    })

    Repeater {
        model: diagram.tiles[diagram.layout] ?? []
        delegate: Rectangle {
            required property var modelData
            // Whole pixels, with one pixel of desk between neighbours.
            x: Math.round(modelData[0] * diagram.width)
            y: Math.round(modelData[1] * diagram.height)
            width: Math.round((modelData[0] + modelData[2]) * diagram.width) - x - 1
            height: Math.round((modelData[1] + modelData[3]) * diagram.height) - y - 1
            color: modelData[4] ? diagram.fresh : Theme.bgPrimary
            border.width: Theme.borderThin
            border.color: diagram.ink
        }
    }
}
