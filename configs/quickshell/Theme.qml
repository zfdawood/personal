pragma Singleton

import QtQuick
import Quickshell

// ── Warm Terminal / Cozy Archive ────────────────────────────────────────────
// What every component reads: e.g. `Theme.bgPrimary`, never a hardcoded hex.
// Structure (borders, sizes, fonts) is set here; colors come from tokens.toml.
// `darkMode` swaps the shell between "day archive" (parchment) and "night
// archive" (deep umber); it and all colors come from tokens.toml.
Singleton {
    id: root

    // ── Mode ────────────────────────────────────────────────────────────────
    // Follows the settings menu (SUPER+comma), which writes settings.json;
    // `make install` / `make colors` set it from tokens.toml's `mode`.
    readonly property bool darkMode: Settings.mode === "dark"

    // ── Spacing: one 4px unit ───────────────────────────────────────────────
    // Every size below is a whole number of units, and the gaps match
    // Hyprland's (gaps_out = 8, two windows sit 8 apart), so the bar and the
    // windows share one grid. Change `unit` and everything scales together.
    readonly property int unit: Tokens.unit                 // tokens.toml [structure]
    readonly property int gap:          2 * unit   // between any two papers; bar ↔ screen edge
    readonly property int shadowOffset: Tokens.shadow * unit  // hard shadow, down-right (= Hyprland's)
    readonly property int barHeight:    7 * unit   // the bar card, border included
    readonly property int padX:         3 * unit   // inside the bar card, left/right
    readonly property int groupGap:     6 * unit   // between meters
    readonly property int labelGap:     2 * unit   // label → its meter
    readonly property int chamfer:      Tokens.cut * unit  // cut corners (= Hyprland's rounding 8, power 1)
    // tokens.toml [structure] alpha: how much of the bar's face you see (the
    // bevel stays solid, like a frame). Menus and the login card stay opaque.
    readonly property real barAlpha:    Tokens.alpha

    // Borders: the same 2px as Hyprland's windows; 1px only for recesses.
    readonly property int borderWidth: 2
    readonly property int borderThin:  1
    readonly property int radius: 0    // square corners, everywhere

    // Optional CRT scanline overlay — OFF by default (readability first).
    property bool scanlines: false
    property real scanlineOpacity: 0.06

    // ── Typography ──────────────────────────────────────────────────────────
    // The web's faces, from tokens.toml [type] (installed by `make fonts`):
    // mono for structure (bar, menus), the hand for the pencilled clock.
    readonly property string fontFamily: Tokens.fontMono
    readonly property int fontSize: 12
    readonly property string handFamily: Tokens.fontHand
    readonly property int handSize: 16     // Kalam runs small; 16 fills the bar's line
    // Live captions: a plain sans (the heading face) at 6 units, the size
    // caption guidance asks for when text is read at a glance from a desk's
    // distance; lines are 8 units apart, so the strip stays on the 4px grid.
    readonly property string captionFamily: Tokens.fontHead
    readonly property int captionSize: 6 * unit
    readonly property int captionLineHeight: 8 * unit

    // ── Clock ───────────────────────────────────────────────────────────────
    readonly property bool clock24h: Settings.clock24h   // false: "5:10 pm"; true: "17:10"

    // ── Palette ─────────────────────────────────────────────────────────────
    // Both mode sets are generated from tokens.toml into Tokens.qml; edit the
    // tokens (then `make`), not hex codes here.
    readonly property var  set:            darkMode ? Tokens.dark : Tokens.light
    readonly property color bgPrimary:     set.bgPrimary
    readonly property color bgAlt:         set.bgAlt
    readonly property color border:        set.border
    readonly property color borderStrong:  set.borderStrong
    readonly property color textPrimary:   set.textPrimary
    readonly property color textSecondary: set.textSecondary
    readonly property color textTertiary:  set.textTertiary

    // Semantic roles so widgets read intent, not color.
    readonly property color accent:        set.accent          // fills: meters, focus
    readonly property color warning:       set.warning
    readonly property color alert:         set.alert           // warning, as text
    readonly property color good:          set.good
    readonly property color media:         set.media
    readonly property color accentSolid:   set.accentSolid     // filled surface with text on it
    readonly property color textOnAccent:  set.onAccentSolid   // …the text on it (tokens: onAccentSolid;
    // QML reads a property named on + Capital as a signal handler, so it can't keep that name)
    readonly property color scanline:      set.scanline
    readonly property color desk:          set.desk          // what the papers lie on
    readonly property color shadow:        set.shadow        // hard card shadow
    // Light from the top left: lit edges top/left, shaded edges bottom/right.
    readonly property color focusBorder:      set.focusBorder
    readonly property color focusBorderShade: set.focusBorderShade
    readonly property color borderShade:      set.borderShade
    readonly property color highlight:        set.highlight   // 1px lit lip inside a card
    // Cards that open over the windows (launcher, menus, captions) are a step
    // lighter than the papers, so they read as lying on top.
    readonly property color bgRaised:         set.bgRaised
    readonly property color highlightRaised:  set.highlightRaised
    readonly property color pencil:           set.pencil      // purple ink, for the hand face

    // The trans flag, for the cpu meter: the flag's own colors, top to bottom,
    // so not themed. Against the night slot they're 9.5–17.8:1; against the
    // day slot (parchment) only 1.2–1.45:1, so by day the meter adds an end
    // mark in textPrimary (10.5:1 on bgAlt, checked by contrast.py).
    readonly property var transFlag: ["#5BCEFA", "#F5A9B8", "#FFFFFF", "#F5A9B8", "#5BCEFA"]

    // The archive moth (bar/Moth.qml), the same by day and night. Its pale
    // fluff is faint on parchment, so the wings' dark edge carries the shape.
    readonly property var mothWing:  Tokens.mothWing     // edge, face, lit
    readonly property var mothFluff: Tokens.mothFluff    // eyes, antennae, shaded, lit
}
