#!/usr/bin/env python3
"""Make the running desktop match ~/.config/cozy-archive/settings.json.

    apply.py             apply and reload running apps (what the settings menu runs)
    apply.py --startup   apply without reloading (Hyprland runs this at login)

install.sh copies this, wallpaper.py, tokens.py and tokens.toml to
~/.local/share/cozy-archive/. Every app ships both day and night colors; this
only switches links and regenerates nothing but the wallpaper:

    mode           kitty/colors.conf → colors-<mode>.conf, mako/config → config-<mode>,
                   yazi/theme.toml → theme-<mode>.toml,
                   gtk-{3,4}.0/gtk.css → gtk-4.0/colors-<mode>.css,
                   qt6ct/colors/cozy-archive.conf → cozy-archive-<mode>.conf,
                   GTK's theme and dark preference (gsettings),
                   hypr/settings.lua (Hyprland picks its colors), wallpaper
    keyboard       hypr/settings.lua (layout + focus keys)
    clock24h       read by Quickshell straight from settings.json
    wallpaperSeed  which vines grow (wallpaper.py)

Wallpapers are cached by (mode, seed, size, art) under ~/.cache/cozy-archive/,
and the current one's path is written to ~/.cache/cozy-archive/wallpaper, which
Quickshell watches. "Art" is a fingerprint of the colors and the code that draws
them, so a changed picture always has a new path, and the shell notices it.
Beside each is a strip per screen size, bar-…png: the vines that climb over the
bar (wallpaper.draw_strip, bar/Bar.qml).
"""

from __future__ import annotations

import hashlib
import json
import math
import os
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import wallpaper  # noqa: E402
import tokens  # noqa: E402

CONFIG = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "cozy-archive"
SETTINGS = CONFIG / "cozy-archive" / "settings.json"

DEFAULTS = {"mode": "light", "keyboard": "dvorak-native", "clock24h": False, "wallpaperSeed": 1}
KEYBOARDS = ("qwerty", "dvorak", "dvorak-native")

PIXEL = 4          # one wallpaper pixel = one 4px spacing unit on screen


def load_settings() -> dict:
    try:
        s = {**DEFAULTS, **json.loads(SETTINGS.read_text())}
    except (OSError, ValueError):
        s = dict(DEFAULTS)
    if s["mode"] not in wallpaper.MODES:
        s["mode"] = DEFAULTS["mode"]
    if s["keyboard"] not in KEYBOARDS:
        s["keyboard"] = DEFAULTS["keyboard"]
    s["wallpaperSeed"] = int(s["wallpaperSeed"])
    return s


def relink(link: Path, target: str) -> None:
    """Point `link` at `target` (a sibling file name), replacing what's there."""
    tmp = link.with_name(link.name + ".tmp")
    tmp.unlink(missing_ok=True)
    tmp.symlink_to(target)
    tmp.replace(link)


def write_hypr_settings(s: dict) -> None:
    lua = (
        "-- Written by ~/.local/share/cozy-archive/apply.py from settings.json.\n"
        "-- Change these from the settings menu (SUPER+comma), not here.\n"
        f'return {{ mode = "{s["mode"]}", keyboard = "{s["keyboard"]}" }}\n'
    )
    path = CONFIG / "hypr" / "settings.lua"
    if not path.exists() or path.read_text() != lua:
        path.write_text(lua)


# GUI apps. GTK and Qt pick fonts and the cursor from here; colors come from
# the generated files (tools/gui.py). Same cursor as Hyprland's (hyprland.lua).
CURSOR = ("Adwaita", 24)
UI_SIZE = 11      # pt, for GTK and Qt app text


def first_family(stack: str) -> str:
    return stack.split(",")[0].strip().strip("\"'")


def link_gtk(mode: str) -> None:
    """gtk.css for GTK 4 and 3 → this mode's colors. A gtk.css that is a real
    file is someone's own: install.sh moves it aside once, and this never
    replaces one."""
    colors = CONFIG / "gtk-4.0" / f"colors-{mode}.css"
    if not colors.exists():
        return
    for version, target in (("gtk-4.0", colors.name), ("gtk-3.0", f"../gtk-4.0/{colors.name}")):
        link = CONFIG / version / "gtk.css"
        if link.exists() and not link.is_symlink():
            continue
        link.parent.mkdir(parents=True, exist_ok=True)
        relink(link, target)


def gsettings(mode: str) -> None:
    """GTK's theme (adw-gtk3 for GTK 3 apps), the dark preference libadwaita
    apps and browsers follow, fonts and the cursor. Read live by running apps."""
    t = tokens.load(HERE / "tokens.toml")
    dark = mode == "dark"
    values = {
        "gtk-theme": "adw-gtk3-dark" if dark else "adw-gtk3",
        "color-scheme": "prefer-dark" if dark else "prefer-light",
        "font-name": f"{first_family(t.type['head'])} {UI_SIZE}",
        "document-font-name": f"{first_family(t.type['text'])} {UI_SIZE}",
        "monospace-font-name": f"{first_family(t.type['mono'])} {UI_SIZE}",
        "cursor-theme": CURSOR[0],
        "cursor-size": str(CURSOR[1]),
    }
    for key, value in values.items():
        try:
            subprocess.run(["gsettings", "set", "org.gnome.desktop.interface", key, value],
                           capture_output=True, timeout=5)
        except (OSError, subprocess.SubprocessError):
            return      # no gsettings (glib2) or no dconf: nothing to do


def qt_font(family: str) -> str:
    """A QFont in the string form Qt 6 writes: family, size in points, then
    the defaults (normal weight, upright, no decorations)."""
    return f'"{family},{UI_SIZE},-1,5,400,0,0,0,0,0,0,0,0,0,0,1"'


def write_qt6ct(mode: str) -> None:
    """qt6ct.conf: the palette link, Fusion (which draws with the palette),
    and fonts. Only these keys; anything set from qt6ct's own window stays."""
    import configparser
    folder = CONFIG / "qt6ct"
    if not (folder / "colors" / f"cozy-archive-{mode}.conf").exists():
        return
    relink(folder / "colors" / "cozy-archive.conf", f"cozy-archive-{mode}.conf")
    t = tokens.load(HERE / "tokens.toml")
    conf = configparser.ConfigParser(interpolation=None)
    conf.optionxform = str                      # keep Qt's key case
    path = folder / "qt6ct.conf"
    try:
        conf.read(path)
    except configparser.Error:
        conf = configparser.ConfigParser(interpolation=None)
        conf.optionxform = str
    for section, values in {
        "Appearance": {
            "color_scheme_path": str(folder / "colors" / "cozy-archive.conf"),
            "custom_palette": "true",
            "style": "Fusion",
        },
        "Fonts": {
            "general": qt_font(first_family(t.type["head"])),
            "fixed": qt_font(first_family(t.type["mono"])),
        },
    }.items():
        if not conf.has_section(section):
            conf.add_section(section)
        for k, v in values.items():
            conf.set(section, k, v)
    with open(path, "w") as f:
        conf.write(f, space_around_delimiters=False)


def screen_sizes() -> list[tuple[int, int]]:
    """Every monitor, in layout pixels; 1920x1080 if Hyprland isn't reachable."""
    try:
        out = subprocess.run(["hyprctl", "monitors", "-j"], capture_output=True, text=True, timeout=3).stdout
        mons = json.loads(out)
        sizes = [(int(m["width"] / m.get("scale", 1)), int(m["height"] / m.get("scale", 1))) for m in mons]
        # transform 1, 3, 5, 7: turned on its side
        sizes = [(h, w) if m.get("transform", 0) % 2 else (w, h) for (w, h), m in zip(sizes, mons)]
        return sizes or [(1920, 1080)]
    except (OSError, ValueError, KeyError, subprocess.SubprocessError):
        return [(1920, 1080)]


def art() -> str:
    """Fingerprint of what the pictures are made from, besides mode, seed and size."""
    t = tokens.load(HERE / "tokens.toml")
    colors = json.dumps([[t.wallpaper[m], t.roles[m]["shadow"]] for m in tokens.MODES], sort_keys=True)
    return hashlib.sha256((HERE / "wallpaper.py").read_bytes() + colors.encode()).hexdigest()[:8]


def ensure_wallpaper(s: dict) -> Path:
    mode, seed, toml, mark = s["mode"], s["wallpaperSeed"], HERE / "tokens.toml", art()
    low = [(math.ceil(w / PIXEL), math.ceil(h / PIXEL)) for w, h in screen_sizes()]
    # One desk, big enough for every monitor; a strip for each size of monitor.
    lw, lh = max(w for w, _ in low), max(h for _, h in low)
    out = CACHE / "wallpapers" / f"{mode}-{seed}-{lw}x{lh}-{mark}.png"
    pictures = {out: lambda: wallpaper.draw(mode, seed, lw, lh, toml, bar=True)}
    for w, h in set(low):
        # Bar.qml builds this name from the desk's and its screen's size.
        pictures[out.with_name(f"bar-{mode}-{seed}-{w}x{h}-{mark}.png")] = \
            lambda w=w, h=h: wallpaper.draw_strip(mode, seed, w, h, toml)
    out.parent.mkdir(parents=True, exist_ok=True)
    for path, make in pictures.items():
        if not path.exists():
            tmp = path.with_suffix(".tmp")
            tmp.write_bytes(make())
            tmp.replace(path)
    pointer = CACHE / "wallpaper"
    if not pointer.exists() or pointer.read_text() != str(out):
        pointer.write_text(str(out))
    # Pictures from older colors or code, now that nothing points at them.
    for old in out.parent.glob("*.png"):
        if not old.stem.endswith(f"-{mark}"):
            old.unlink(missing_ok=True)
    return out


def reload_running() -> None:
    for cmd in (["hyprctl", "reload"], ["makoctl", "reload"], ["pkill", "-USR1", "-x", "kitty"]):
        try:
            subprocess.run(cmd, capture_output=True, timeout=5)
        except (OSError, subprocess.SubprocessError):
            pass


def main(argv: list[str]) -> int:
    s = load_settings()
    mode = s["mode"]
    if (CONFIG / "kitty").is_dir():
        relink(CONFIG / "kitty" / "colors.conf", f"colors-{mode}.conf")
    if (CONFIG / "mako").is_dir():
        relink(CONFIG / "mako" / "config", f"config-{mode}")
    if (CONFIG / "yazi").is_dir():
        relink(CONFIG / "yazi" / "theme.toml", f"theme-{mode}.toml")   # read when yazi starts
    if (CONFIG / "hypr").is_dir():
        write_hypr_settings(s)
    link_gtk(mode)
    gsettings(mode)
    if (CONFIG / "qt6ct").is_dir():
        write_qt6ct(mode)
    ensure_wallpaper(s)
    if "--startup" not in argv:
        reload_running()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
