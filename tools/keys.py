"""The desktop's and the editors' navigation keys, for each keyboard setting.

Directions sit where vim's h j k l physically are, whatever the keyboard types:
on QWERTY that's h j k l, on Dvorak d h t n (the same four keys, relabelled). The
same shape works in three places, one modifier each, so they never collide:

    SUPER  the desktop (hyprland.lua, from hypr/keys.lua)
    ALT    panes and tabs inside Zed and VS Code (the keymaps below)
    vim    the editors' own vim mode, which is left alone

The settings menu's Keyboard row picks one of KEYBOARDS; apply.py points the
editors at the matching keymap and Hyprland reads the rest from keys.lua.
"""

from __future__ import annotations

import json
from typing import Any

HEADER = "GENERATED from tools/keys.py by tools/gen.py: edit keys.py, then run `make`."

# "variant" is the xkb variant Hyprland types with. "dvorak-native" is a
# keyboard that sends Dvorak itself (QMK/ZMK firmware), so nothing is remapped
# again, but the keys still wear Dvorak letters. `monitors` are the first two
# keys of the left home row: the screen to the left, the screen to the right.
KEYBOARDS: dict[str, dict[str, str]] = {
    "qwerty":        {"variant": "",       "left": "h", "down": "j", "up": "k", "right": "l", "monitorLeft": "a", "monitorRight": "s"},
    "dvorak":        {"variant": "dvorak", "left": "d", "down": "h", "up": "t", "right": "n", "monitorLeft": "a", "monitorRight": "o"},
    "dvorak-native": {"variant": "",       "left": "d", "down": "h", "up": "t", "right": "n", "monitorLeft": "a", "monitorRight": "o"},
}
DEFAULT_KEYBOARD = "dvorak-native"

# Hyprland's tiling layouts, in the order the bar's menu and SUPER+Tab go through them.
LAYOUTS = ("dwindle", "master", "scrolling", "monocle")
DEFAULT_LAYOUT = "dwindle"

DIRECTIONS = ("left", "down", "up", "right")


def editor_keymap(keyboard: str) -> str:
    """Which editor keymap a keyboard setting uses: the letters, not the hardware, matter."""
    return "qwerty" if keyboard == "qwerty" else "dvorak"


EDITOR_KEYMAPS = ("qwerty", "dvorak")
KEYMAP_KEYBOARD = {"qwerty": "qwerty", "dvorak": "dvorak"}   # a keyboard that uses each keymap

# ── The editors ─────────────────────────────────────────────────────────────
# ALT is the desktop's SUPER, one level in: panes are the editor's windows and
# tabs its stacked windows. (keys, Zed action, VS Code command); `{dir}` rows
# expand to all four directions. None: that editor has no such action.
ZED_DIR = {"left": "Left", "down": "Down", "up": "Up", "right": "Right"}
VSCODE_GROUP = {"left": "Left", "down": "Below", "up": "Above", "right": "Right"}
VSCODE_SPLIT = {"left": "Left", "down": "Down", "up": "Up", "right": "Right"}

EDITOR_BINDINGS: list[tuple[str, Any, Any]] = [
    # Focus the pane in that direction (the desktop: focus a window).
    ("alt {dir}",
     lambda d: f"workspace::ActivatePane{ZED_DIR[d]}",
     lambda d: f"workbench.action.focus{VSCODE_GROUP[d]}Group"),
    # Take this tab to the pane in that direction, making one if there's none
    # (the desktop: move a window).
    ("alt shift {dir}",
     lambda d: ["workspace::MoveItemToPaneInDirection", {"direction": d}],
     lambda d: f"workbench.action.moveEditorTo{VSCODE_GROUP[d]}Group"),
    # Split this tab into a new pane in that direction.
    ("ctrl alt {dir}",
     lambda d: f"pane::Split{ZED_DIR[d]}",
     lambda d: f"workbench.action.splitEditor{VSCODE_SPLIT[d]}"),
    # Tabs in a pane, like windows in a group: [ and ].
    ("alt [", "pane::ActivatePreviousItem", "workbench.action.previousEditorInGroup"),
    ("alt ]", "pane::ActivateNextItem", "workbench.action.nextEditorInGroup"),
    # One pane fills the editor (the desktop's SUPER+F), close the tab (SUPER+Q),
    # flip the split from side by side to stacked (SUPER+X).
    ("alt f", "workspace::ToggleZoom", "workbench.action.toggleMaximizeEditorGroup"),
    ("alt q", "pane::CloseActiveItem", "workbench.action.closeActiveEditor"),
    ("alt x", None, "workbench.action.toggleEditorGroupLayout"),
]


def _expand(keymap: str) -> list[tuple[list[str], Any, Any]]:
    """Every binding as (modifiers + key, Zed action, VS Code command) for one keymap."""
    kb = KEYBOARDS[KEYMAP_KEYBOARD[keymap]]
    out = []
    for keys, zed, code in EDITOR_BINDINGS:
        parts = keys.split()
        if parts[-1] == "{dir}":
            for d in DIRECTIONS:
                out.append((parts[:-1] + [kb[d]],
                            zed(d) if callable(zed) else zed,
                            code(d) if callable(code) else code))
        else:
            out.append((parts, zed, code))
    return out


def _json(value: Any) -> str:
    return json.dumps(value, indent=2, ensure_ascii=False)


def zed_keymap(keymap: str) -> str:
    rows = [(k, z) for k, z, _ in _expand(keymap) if z is not None]
    bindings = {"-".join(k): z for k, z in rows}
    blocks = [
        # Workspace: everywhere in the window. Editor too, because the editor's
        # own alt keys (edit predictions on alt-[ ] and alt-j/k/l) sit deeper
        # and would win otherwise.
        {"context": "Workspace", "bindings": bindings},
        {"context": "Editor", "bindings": bindings},
        # The terminal keeps its alt keys: the shell uses them (alt-d, alt-f…).
        {"context": "Terminal", "bindings": {k: None for k in bindings}},
    ]
    return (
        f"// {HEADER}\n"
        f"// Zed keymap for a {keymap.upper()} keyboard. ~/.config/zed/keymap.json links here;\n"
        "// apply.py switches the link when the keyboard setting changes (SUPER+comma).\n"
        + _json(blocks) + "\n"
    )


def vscode_keybindings(keymap: str) -> str:
    entries = [
        {"key": "+".join(k), "command": c, "when": "!terminalFocus"}
        for k, _, c in _expand(keymap) if c is not None
    ]
    return (
        f"// {HEADER}\n"
        f"// VS Code keybindings for a {keymap.upper()} keyboard. ~/.config/Code/User/keybindings.json\n"
        "// links here; apply.py switches the link when the keyboard setting changes (SUPER+comma).\n"
        + _json(entries) + "\n"
    )


def hypr_keys() -> str:
    width = max(map(len, KEYBOARDS)) + 4
    rows = []
    for name, kb in KEYBOARDS.items():
        fields = ", ".join(
            f'{k} = "{v.upper() if k != "variant" else v}"' for k, v in kb.items()
        )
        rows.append(f'    {("[" + json.dumps(name) + "]").ljust(width)} = {{ {fields} }},')
    layouts = ", ".join(json.dumps(l) for l in LAYOUTS)
    return (
        f"-- {HEADER}\n"
        "-- Required by hyprland.lua, which picks a keyboard and a layout from settings.lua.\n\n"
        "return {\n"
        "  keyboards = {\n" + "\n".join(rows) + "\n  },\n"
        f"  layouts = {{ {layouts} }},\n"
        "}\n"
    )


def keys_qml() -> str:
    def obj(kb: dict[str, str]) -> str:
        return "{ " + ", ".join(f'{d}: "{kb[d]}"' for d in DIRECTIONS) + " }"

    rows = ",\n".join(f'        "{name}": {obj(kb)}' for name, kb in KEYBOARDS.items())
    layouts = ", ".join(json.dumps(l) for l in LAYOUTS)
    return (
        f"// {HEADER}\n"
        "// The vim-position direction keys for each keyboard setting, and the\n"
        "// layouts in menu order. Settings.qml reads this; components ask Settings.\n"
        "pragma Singleton\n\n"
        "import QtQuick\n"
        "import Quickshell\n\n"
        "Singleton {\n"
        f"    readonly property var keyboards: ({{\n{rows}\n    }})\n"
        f"    readonly property var layouts: [{layouts}]\n"
        "}\n"
    )
