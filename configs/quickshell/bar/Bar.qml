import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

// One bar per screen: a parchment card lying on the desk, like the windows
// below it — same cut corners, same bevel lit from the top left, same hard
// shadow, same 8px gap. Click the clock for settings, cpu or ram for htop;
// scroll over vol to change the volume.
// Left: workspaces. Center: date and time. Right: captions (when on), then
// cpu (in the trans flag's colors) / ram / vol meters, then the network and,
// on a laptop, the battery. At the far right, the archive moth.
// Vines from the desk climb over its top edge.
Scope {
    // The desk picture's path (apply.py). The vines' strip is beside it, named
    // …/bar-<mode>-<seed>-<this screen's size>-<art>.png.
    FileView {
        id: desk
        path: Settings.cacheDir + "/cozy-archive/wallpaper"
        watchChanges: true
        onFileChanged: reload()
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: bar
            required property var modelData
            screen: modelData

            WlrLayershell.namespace: "cozy-archive:bar"
            WlrLayershell.layer: WlrLayer.Top

            anchors {
                top: true
                left: true
                right: true
            }

            // The surface is transparent desk-space: an 8px margin, the card,
            // and room for the card's shadow to fall below it.
            color: "transparent"
            implicitHeight: Theme.gap + Theme.barHeight + Theme.shadowOffset

            // Windows start gaps_out (8px) below this line — the card's bottom
            // edge — so card → window is the same 8px as window → window. The
            // shadow hangs into that gap, exactly as a window's does.
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: Theme.gap + Theme.barHeight

            // ── the card (draws its own hard shadow) ──
            Card {
                id: card
                // Half the windows' cut: on a card this long and thin, the full
                // 8px cut looks clipped rather than bevelled. (Still at least
                // the shadow offset, which Card's shadow shape needs.)
                chamfer: Theme.unit
                x: Theme.gap
                y: Theme.gap
                width: parent.width - 2 * Theme.gap
                height: Theme.barHeight
                fillAlpha: Theme.barAlpha      // tokens.toml alpha

                Item {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.padX - Theme.borderWidth   // Card already insets the border
                    anchors.rightMargin: Theme.padX - Theme.borderWidth

                    Workspaces {
                        id: workspaces
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        screenName: bar.screen.name
                    }

                    // SUPER+Tab: the layout just picked, beside the workspace
                    // numbers, for about a second (LayoutFlash.qml). Top-aligned
                    // like the numerals, so the text shares their line.
                    Text {
                        anchors.left: workspaces.right
                        anchors.leftMargin: Theme.groupGap
                        anchors.top: workspaces.top
                        text: LayoutFlash.name
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        color: Theme.textSecondary
                        opacity: LayoutFlash.showing && LayoutFlash.monitor === bar.screen.name ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                    }

                    Clock {
                        anchors.centerIn: parent
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Menus.toggleSettings()   // same as SUPER+comma
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.groupGap

                        // Live captions are on: "cc", and what they listen to.
                        // Click to turn them off (SUPER+C toggles, SUPER+SHIFT+C
                        // changes the source).
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: Captions.active
                            text: "cc " + Captions.sourceNames[Captions.source]
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            color: Captions.statusIsError ? Theme.alert : Theme.textPrimary
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Captions.toggle()
                            }
                        }
                        // cpu and ram: click for htop in a new terminal.
                        // Each meter is wrapped in an Item (like the network
                        // one below) so the mouse area covers it.
                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            width: cpuMeter.implicitWidth
                            height: cpuMeter.implicitHeight
                            BarMeter {
                                id: cpuMeter
                                label: "cpu"
                                value: Sys.cpu
                                stripes: Theme.transFlag
                                endMark: !Theme.darkMode
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Quickshell.execDetached(["kitty", "--class", "htop", "-e", "htop"])
                            }
                        }
                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            width: ramMeter.implicitWidth
                            height: ramMeter.implicitHeight
                            BarMeter {
                                id: ramMeter
                                label: "ram"
                                value: Sys.mem
                                fillColor: value > 0.85 ? Theme.warning : Theme.accent
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Quickshell.execDetached(["kitty", "--class", "htop", "-e", "htop"])
                            }
                        }
                        // vol: scroll over it to change the volume, 5% a
                        // notch, stopping at 100% like the volume keys.
                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            width: volMeter.implicitWidth
                            height: volMeter.implicitHeight
                            BarMeter {
                                id: volMeter
                                label: "vol"
                                value: Audio.muted ? 0 : Audio.volume
                                fillColor: Audio.muted ? Theme.textTertiary : Theme.media
                            }
                            WheelHandler {
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                onWheel: event => Audio.scroll(event.angleDelta.y)
                            }
                        }
                        // "wifi" with its signal, "eth" full, or "offline" in
                        // the alert ink over an empty slot. The fill takes the
                        // warning color when connected but the internet isn't
                        // reachable (Net.qml). Click for the Wi-Fi rows of the
                        // settings menu (= SUPER+W). Wrapped in an Item so the
                        // click area covers the meter instead of joining its Row.
                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            width: netMeter.implicitWidth
                            height: netMeter.implicitHeight
                            BarMeter {
                                id: netMeter
                                label: Net.kind === "wired" ? "eth" : Net.kind === "wifi" ? "wifi" : "offline"
                                labelColor: Net.kind === "offline" ? Theme.alert : Theme.textSecondary
                                value: Net.strength
                                fillColor: Net.limited ? Theme.warning : Theme.accent
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Menus.openSettingsAt("wifi")
                            }
                        }
                        // Laptops only. "bat" on battery, "chg" on the charger;
                        // the fill turns to the warning color at 15% on battery
                        // and the label to the alert ink (Power.qml also sends a
                        // notification at 10%).
                        BarMeter {
                            visible: Power.present
                            label: Power.plugged ? "chg" : "bat"
                            labelColor: Power.low ? Theme.alert : Theme.textSecondary
                            value: Power.level
                            fillColor: Power.low ? Theme.warning : Power.plugged ? Theme.good : Theme.accent
                        }
                        // Last, so nothing that comes and goes moves its perch.
                        Moth {
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                // ── optional CRT scanline overlay (off by default) ──
                Rectangle {
                    anchors.fill: parent
                    visible: Theme.scanlines
                    opacity: Theme.scanlineOpacity
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: Theme.scanline }
                        GradientStop { position: 0.5; color: "transparent" }
                        GradientStop { position: 1.0; color: Theme.scanline }
                    }
                }
            }

            // ── the vines, over the card ──
            // The top rows of the desk's climbers (tools/wallpaper.py), at the
            // desk's own 4×, so each stem carries on from the wallpaper. They
            // hang only where the bar is always empty; wallpaper.py has the
            // widths (BAR_LEFT…), so widen those if the bar gains a meter. An
            // Image takes no clicks, so everything under it still works.
            Image {
                readonly property var parts:
                    desk.text().trim().match(/^(.*\/)(\w+-\d+)-\d+x\d+-(\w+)\.png$/)
                readonly property string size:
                    Math.ceil(bar.screen.width / Theme.unit) + "x" + Math.ceil(bar.screen.height / Theme.unit)
                source: parts ? "file://" + parts[1] + "bar-" + parts[2] + "-" + size + "-" + parts[3] + ".png" : ""
                cache: false
                smooth: false
                width: implicitWidth * Theme.unit
                height: implicitHeight * Theme.unit
            }
        }
    }
}
