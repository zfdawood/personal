pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Default audio sink exposed as a simple {volume, muted} pair for the bar meter.
Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property var audio: sink?.audio ?? null

    readonly property real volume: audio?.volume ?? 0.0
    readonly property bool muted: audio?.muted ?? false

    // Scroll over the bar's vol meter. A mouse wheel notch is 120 units of
    // angleDelta; a touchpad sends many small deltas. Both add up here, and
    // each full 120 moves the volume one 5% step, so a touchpad swipe isn't
    // a hundred jumps. Capped at 100%, like the volume keys (wpctl -l 1).
    // Mute is left as it is, as the keys leave it.
    property real wheelRemainder: 0
    function scroll(deltaY) {
        if (!audio) return
        wheelRemainder += deltaY
        const steps = Math.trunc(wheelRemainder / 120)
        if (steps === 0) return
        wheelRemainder -= steps * 120
        audio.volume = Math.max(0, Math.min(1, Math.round((audio.volume + steps * 0.05) * 20) / 20))
    }

    // Keep the sink's PipeWire object bound/tracked so `audio` stays live.
    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }
}
