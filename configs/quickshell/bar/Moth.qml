import QtQuick
import ".."
import "../moth.js" as Art

// The archive moth, a rosy maple moth (Dryocampa rubicunda) living at the end
// of the bar. MothMood.qml decides what it's doing; this draws it.
//
// The frames are all built once and shown one at a time, and nothing here
// animates smoothly: the bar redraws only when a frame flips. Asleep or
// worried it's completely still, so it costs nothing on an idle laptop, and
// fluttering is 5 redraws a second, not 60.
Item {
    id: moth

    property string mood: MothMood.mood
    readonly property int px: Theme.unit / 2      // one moth pixel
    readonly property bool flying: mood === "flutter"

    property bool beat: false        // flutter: wings up on this beat
    property bool blinking: false
    readonly property string frame: flying ? (beat ? "up" : "open")
        : mood === "awake" ? (blinking ? "blink" : "open")
        : mood

    readonly property var colors: ({
        o: Theme.mothWing[0], w: Theme.mothWing[1], l: Theme.mothWing[2],
        e: Theme.mothFluff[0], a: Theme.mothFluff[1], s: Theme.mothFluff[2], y: Theme.mothFluff[3],
    })

    implicitWidth: Art.COLS * px + 2 * Theme.unit    // the moth, then room for its z or !
    implicitHeight: Art.ROWS * px

    Repeater {
        model: Object.keys(Art.FRAMES)
        Item {
            id: pose
            required property string modelData
            visible: moth.frame === modelData
            y: modelData === "up" ? -1 : 0       // each downbeat lifts it a hair
            Repeater {
                model: Art.runs(pose.modelData)
                Rectangle {
                    required property var modelData
                    x: modelData.x * moth.px
                    y: modelData.y * moth.px
                    width: modelData.n * moth.px
                    height: moth.px
                    color: moth.colors[modelData.c]
                }
            }
        }
    }

    Text {
        visible: moth.mood === "nap" || moth.mood === "worried"
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: -Theme.unit
        text: moth.mood === "nap" ? "z" : "!"
        font.family: Theme.handFamily
        font.pixelSize: Theme.handSize
        color: moth.mood === "nap" ? Theme.pencil : Theme.alert
    }

    Timer {
        interval: 200
        running: moth.flying
        repeat: true
        onTriggered: moth.beat = !moth.beat
    }
    // A blink every few seconds, at uneven gaps so it doesn't tick like a clock.
    Timer {
        running: moth.mood === "awake"
        repeat: true
        interval: 4000
        onTriggered: {
            moth.blinking = !moth.blinking
            interval = moth.blinking ? 150 : 3000 + Math.random() * 5000
        }
        onRunningChanged: if (!running) moth.blinking = false
    }
}
