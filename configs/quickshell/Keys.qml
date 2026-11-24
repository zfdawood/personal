// GENERATED from tools/keys.py by tools/gen.py: edit keys.py, then run `make`.
// The vim-position direction keys for each keyboard setting, and the
// layouts in menu order. Settings.qml reads this; components ask Settings.
pragma Singleton

import QtQuick
import Quickshell

Singleton {
    readonly property var keyboards: ({
        "qwerty": { left: "h", down: "j", up: "k", right: "l" },
        "dvorak": { left: "d", down: "h", up: "t", right: "n" },
        "dvorak-native": { left: "d", down: "h", up: "t", right: "n" }
    })
    readonly property var layouts: ["dwindle", "master", "scrolling", "monocle"]
}
