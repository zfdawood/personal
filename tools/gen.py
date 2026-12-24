#!/usr/bin/env python3
"""Render every app's colors (and the brand's web and editor files) from tokens.toml.

    tools/gen.py           write the generated files under configs/
    tools/gen.py --check   exit 1 if any generated file is out of date
    tools/gen.py --list    print generated paths, relative to the repo

Each renderer is a pure function Tokens → str; the generated files are
committed so install.sh works on a fresh clone without running anything.
"""

from __future__ import annotations

import sys
from pathlib import Path
import json
from functools import partial
from string import Template
from typing import Callable, Mapping

import brand
import gui
import tints
import yazi
from tokens import MODES, REPO, Tokens, load

CONFIGS = REPO / "configs"
TEMPLATES = REPO / "templates"

def font(t: Tokens, role: str) -> str:
    """The first family of a [type] CSS stack: what the desktop asks fontconfig for."""
    return t.type[role].split(",")[0].strip().strip('"\'')


HEADER = "GENERATED from tokens.toml by tools/gen.py — edit tokens.toml, then run `make`."


def kitty(t: Tokens, mode: str) -> str:
    colors = t.terminal[mode]
    width = max(map(len, colors))
    body = "\n".join(f"{k.ljust(width)}  {v}" for k, v in colors.items())
    body += f"\n\n# [structure] alpha: how much of the background you see.\nbackground_opacity  {t.structure['alpha']:g}"
    body += (
        "\n\n# This window's tint ([terminal_tint]): kitty-tinted.sh starts kitty with\n"
        "# COZY_TINT set, and kitty expands it here, on start and on every reload.\n"
        "# Without it (a kitty started some other way) the file isn't found and\n"
        "# kitty logs that and keeps the plain paper above.\n"
        f"include tints-{mode}/${{COZY_TINT}}.conf"
    )
    return (
        f"# {HEADER}\n# Uses terminal.{mode}. kitty.conf includes colors.conf, which the\n"
        f"# settings menu (apply.py) links to this file or its other-mode twin.\n\n{body}\n"
    )


def kitty_tint(t: Tokens, mode: str, name: str) -> str:
    background, opacity = tints.terminal_tints(t, mode)[name]
    return (
        f"# {HEADER}\n# terminal_tint.{name} on terminal.{mode}; colors-{mode}.conf includes this\n"
        f"# in a kitty window started with COZY_TINT={name}.\n\n"
        f"background          {background}\nbackground_opacity  {opacity:g}\n"
    )


def kitty_tint_names(t: Tokens) -> str:
    """The order kitty-tinted.sh hands tints out in: tokens.toml's."""
    return f"# {HEADER}\n# One [terminal_tint] per line, in the order kitty-tinted.sh hands them out.\n" + "".join(
        f"{name}\n" for name in t.terminal_tints
    )


def hypr(t: Tokens) -> str:
    names = ("focusBorder", "focusBorderShade", "border", "borderShade", "highlight", "desk", "shadow")
    width = max(map(len, names))

    def table(mode: str) -> str:
        roles = t.roles[mode]
        # Plain colors take 0xAARRGGBB numbers; gradient stops must be strings.
        nums = "\n".join(f"        {n.ljust(width)} = 0xff{roles[n][1:].lower()}," for n in names)
        strs = "\n".join(f'            {n.ljust(width)} = "rgba({roles[n][1:].lower()}ff)",' for n in names)
        return f"    {mode} = {{\n{nums}\n        rgb = {{\n{strs}\n        }},\n    }},"

    body = "\n".join(table(m) for m in MODES)
    return (
        f"-- {HEADER}\n-- Required by hyprland.lua, which picks a mode from settings.lua.\n\n"
        f"return {{\n{body}\n}}\n"
    )


def tokens_qml(t: Tokens) -> str:
    def obj(colors: Mapping[str, str]) -> str:
        width = max(map(len, colors)) + 1
        rows = ",\n".join(f'        {(k + ":").ljust(width)} "{v}"' for k, v in colors.items())
        return "({\n" + rows + "\n    })"

    return (
        f"// {HEADER}\n"
        "// Theme.qml picks light or dark from here; components read Theme, not this.\n"
        "pragma Singleton\n\n"
        "import QtQuick\n"
        "import Quickshell\n\n"
        "Singleton {\n"
        f"    // tokens.toml `mode`; Theme.darkMode follows it.\n"
        f"    readonly property bool darkMode: {'true' if t.mode == 'dark' else 'false'}\n"
        "    // [structure]: Theme.qml sizes everything in these.\n"
        f"    readonly property int unit: {t.structure['unit']}\n"
        f"    readonly property int cut: {t.structure['cut']}\n"
        f"    readonly property int shadow: {t.structure['shadow']}\n"
        f"    readonly property real alpha: {t.structure['alpha']:g}\n"
        "    // [type]: the first family of each stack.\n"
        + "".join(f'    readonly property string font{r.capitalize()}: "{font(t, r)}"\n' for r in ("mono", "text", "hand", "head"))
        + "    // [glyph]: the moth's ramps, darkest → lightest.\n"
        f"    readonly property var mothWing: {json.dumps(t.glyph['moth_wing'])}\n"
        f"    readonly property var mothFluff: {json.dumps(t.glyph['moth_fluff'])}\n"
        f"    readonly property var light: {obj(t.roles['light'])}\n"
        f"    readonly property var dark: {obj(t.roles['dark'])}\n"
        "}\n"
    )


def mako(t: Tokens, mode: str) -> str:
    template = Template((TEMPLATES / "mako.config").read_text())
    return (
        f"# {HEADER}\n# Template: templates/mako.config. Uses roles.{mode}.\n"
        f"# ~/.config/mako/config is a link to this file or its other-mode twin.\n\n"
        + template.substitute(t.roles[mode], fontText=font(t, "text"))
    )


def settings(t: Tokens) -> str:
    """Defaults for a fresh install; install.sh never overwrites an existing one."""
    return json.dumps(
        {"mode": t.mode, "keyboard": "dvorak-native", "clock24h": False, "wallpaperSeed": 1},
        indent=2,
    ) + "\n"


OUTPUTS: dict[Path, Callable[[Tokens], str]] = {
    **{CONFIGS / "kitty" / f"colors-{m}.conf": partial(kitty, mode=m) for m in MODES},
    CONFIGS / "kitty" / "tints": kitty_tint_names,
    **{CONFIGS / "mako" / f"config-{m}": partial(mako, mode=m) for m in MODES},
    **{CONFIGS / "yazi" / f"theme-{m}.toml": partial(yazi.theme, mode=m) for m in MODES},
    **{CONFIGS / "yazi" / f"syntax-{m}.tmTheme": partial(yazi.tmtheme, mode=m) for m in MODES},
    # GUI apps (tools/gui.py): GTK 3/4 through libadwaita's named colors, Qt through qt6ct.
    **{CONFIGS / "gtk-4.0" / f"colors-{m}.css": partial(gui.gtk_css, mode=m) for m in MODES},
    **{CONFIGS / "qt6ct" / "colors" / f"cozy-archive-{m}.conf": partial(gui.qt6ct_colors, mode=m) for m in MODES},
    CONFIGS / "hypr" / "colors.lua": hypr,
    CONFIGS / "quickshell" / "Tokens.qml": tokens_qml,
    CONFIGS / "cozy-archive" / "settings.json": settings,
    # Everything else that wears the brand (tools/brand.py).
    REPO / "web" / "brand.css": brand.brand_css,
    REPO / "web" / "theme.js": brand.theme_js,
    REPO / "web" / "glyphs" / "leaf.svg": brand.leaf_svg,
    REPO / "web" / "Brand.elm": brand.brand_elm,
    REPO / "editors" / "zed" / "cozy-archive.json": brand.zed,
    REPO / "editors" / "vscode" / "package.json": brand.vscode_package,
    **{
        REPO / "editors" / "vscode" / "themes" / f"cozy-archive-{'day' if m == 'light' else 'night'}.json":
            partial(brand.vscode_theme, mode=m)
        for m in MODES
    },
}


def outputs(t: Tokens) -> dict[Path, Callable[[Tokens], str]]:
    """OUTPUTS plus the files whose names come from tokens.toml: one kitty
    config per [terminal_tint] and mode. Renaming a tint leaves its old files
    behind until you delete them."""
    return {
        **OUTPUTS,
        **{
            CONFIGS / "kitty" / f"tints-{m}" / f"{name}.conf": partial(kitty_tint, mode=m, name=name)
            for name in t.terminal_tints
            for m in MODES
        },
    }


def render(t: Tokens) -> dict[Path, str]:
    return {path: fn(t) for path, fn in outputs(t).items()}


def main(argv: list[str]) -> int:
    if "--list" in argv:
        print("\n".join(str(p.relative_to(REPO)) for p in outputs(load())))
        return 0

    rendered = render(load())
    stale = [p for p, text in rendered.items() if not p.exists() or p.read_text() != text]

    if "--check" in argv:
        for p in stale:
            print(f"out of date: {p.relative_to(REPO)} (run `make`)", file=sys.stderr)
        return 1 if stale else 0

    for p in stale:
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(rendered[p])
        print(f"wrote {p.relative_to(REPO)}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
