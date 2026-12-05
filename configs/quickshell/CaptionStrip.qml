import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// Live captions (Captions.qml), on a card at the bottom of the focused screen.
// Clicks pass through it to the windows below. Text runs as one paragraph
// that rolls up: the newest words sit on the bottom line, older lines move up
// and leave the top. Words the model may still revise are drawn in the
// secondary ink and settle into the primary at the next pause. With both
// sources on, each change of speaker starts a new line tagged "computer" or "room".
Scope {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: Captions.active
                     && (Hyprland.focusedMonitor?.name ?? Quickshell.screens[0].name) === modelData.name

            WlrLayershell.namespace: "cozy-archive:captions"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            mask: Region {}                  // click-through
            color: "transparent"

            anchors.bottom: true
            margins.bottom: 4 * Theme.gap    // clear of a window's bottom edge and shadow

            readonly property int shownLines: 3
            readonly property int lineHeight: Theme.captionLineHeight
            implicitWidth: Math.min(modelData.width - 2 * Theme.gap, 200 * Theme.unit) + Theme.shadowOffset
            implicitHeight: card.height + Theme.shadowOffset

            function esc(s) {
                return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
            }
            // One paragraph: finished lines, then each source's line in progress.
            readonly property string paragraph: {
                const both = Captions.source === "both"
                const segs = Captions.lines.map(l => ({ src: l.src, text: l.text, done: true }))
                for (const src of ["out", "mic"])
                    if (Captions.partial[src]) segs.push({ src: src, text: Captions.partial[src], done: false })
                let html = "", prev = null
                for (const s of segs) {
                    if (both && s.src !== prev) {
                        if (html) html += "<br>"
                        html += "<font color='" + Theme.textSecondary + "'>" + Captions.sourceNames[s.src] + "&nbsp;›</font> "
                    } else if (html) {
                        html += " "
                    }
                    html += s.done ? esc(s.text)
                                   : "<font color='" + Theme.textSecondary + "'>" + esc(s.text) + "</font>"
                    prev = s.src
                }
                return html
            }

            Card {
                id: card
                raised: true                 // over the windows: the lighter paper
                width: win.implicitWidth - Theme.shadowOffset
                height: 2 * Theme.borderWidth + 6 * Theme.unit + win.shownLines * win.lineHeight
                // Always opaque, whatever [structure] alpha says: captions are read
                // at a glance and must never sit on a busy window.

                Item {
                    id: body
                    anchors.fill: parent
                    anchors.margins: 3 * Theme.unit
                    clip: true

                    // Anchored to the bottom: when the paragraph outgrows three
                    // lines, the oldest ones are clipped off the top.
                    Text {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        visible: text !== ""
                        text: win.paragraph
                        textFormat: Text.StyledText
                        wrapMode: Text.WordWrap
                        lineHeightMode: Text.FixedHeight
                        lineHeight: win.lineHeight
                        font.family: Theme.captionFamily
                        font.pixelSize: Theme.captionSize
                        color: Theme.textPrimary
                    }
                    // Loading, listening, or what went wrong, until words arrive.
                    Text {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        visible: win.paragraph === ""
                        text: Captions.status
                        wrapMode: Text.WordWrap
                        font.family: Theme.captionFamily
                        font.pixelSize: Theme.captionSize
                        color: Captions.statusIsError ? Theme.alert : Theme.textSecondary
                    }
                }
            }
        }
    }
}
