"""GTK and Qt app colors from tokens.toml, so file pickers and GUI apps match.

Both read the editor role set ([editor.<mode>]): it already describes an
app window (background, sidebars, title bar, accent, selection, diagnostics)
and every pair used below is checked by contrast.py, either in that set or,
for popovers and dialogs, in [roles.<mode>] (textPrimary on bgRaised).
Contrast is symmetric, so the status colors, checked as text on the
background, also pass with the background as text on them.

    gtk_css      ~/.config/gtk-4.0/colors-<mode>.css. apply.py links
                 gtk-4.0/gtk.css and gtk-3.0/gtk.css to the current mode's
                 file. It redefines libadwaita's named colors, which GTK 4
                 apps use directly and the adw-gtk3 theme gives GTK 3 apps.
    qt6ct_colors ~/.config/qt6ct/colors/cozy-archive-<mode>.conf, a qt6ct
                 palette (apply.py points qt6ct.conf at the current one).
"""

from __future__ import annotations

from tokens import Tokens

HEADER = "GENERATED from tokens.toml by tools/gen.py — edit tokens.toml, then run `make`."


def gtk_css(t: Tokens, mode: str) -> str:
    e, r = t.editor[mode], t.roles[mode]
    shade = f"alpha({r['shadow']}, {0.25 if mode == 'light' else 0.5})"
    colors = {
        # The page: parchment (or umber) with the brand's ink.
        "window_bg_color": e["background"], "window_fg_color": e["text"],
        "view_bg_color": e["background"], "view_fg_color": e["text"],
        # Title bars are the editors' chrome, sidebars their surface.
        "headerbar_bg_color": e["chrome"], "headerbar_fg_color": e["text"],
        "headerbar_backdrop_color": e["chrome"], "headerbar_border_color": e["border"],
        "headerbar_shade_color": shade,
        "sidebar_bg_color": e["surface"], "sidebar_fg_color": e["text"],
        "sidebar_backdrop_color": e["surface"], "sidebar_border_color": e["border"],
        "sidebar_shade_color": shade,
        "secondary_sidebar_bg_color": e["surface"], "secondary_sidebar_fg_color": e["text"],
        "secondary_sidebar_backdrop_color": e["surface"], "secondary_sidebar_border_color": e["border"],
        "secondary_sidebar_shade_color": shade,
        # Cards lie on the page a step lighter; popovers and dialogs open over
        # it on the desktop's raised paper, like the launcher and menus.
        "card_bg_color": e["lineHighlight"], "card_fg_color": e["text"], "card_shade_color": shade,
        "thumbnail_bg_color": e["lineHighlight"], "thumbnail_fg_color": e["text"],
        "dialog_bg_color": r["bgRaised"], "dialog_fg_color": r["textPrimary"],
        "popover_bg_color": r["bgRaised"], "popover_fg_color": r["textPrimary"],
        "popover_shade_color": shade,
        "shade_color": shade,
        "scrollbar_outline_color": e["border"],
        # Pink for links and focus, purple for filled buttons and selection.
        "accent_color": e["accent"],
        "accent_bg_color": e["accentSolid"], "accent_fg_color": e["onAccentSolid"],
        **{
            f"{name}_{part}": value
            for name, role in (("destructive", "error"), ("error", "error"),
                               ("warning", "warning"), ("success", "success"))
            for part, value in (("color", e[role]), ("bg_color", e[role]), ("fg_color", e["background"]))
        },
    }
    width = max(map(len, colors))
    body = "\n".join(f"@define-color {k.ljust(width)} {v};" for k, v in colors.items())
    return (
        f"/* {HEADER}\n"
        f"   Uses editor.{mode} and roles.{mode}. gtk.css (GTK 3 and 4) is a link to\n"
        f"   this file or its other-mode twin; apply.py switches it. */\n\n{body}\n"
    )


# qt6ct reads a palette as one list per color group, in QPalette::ColorRole
# order (Accent, the 22nd, arrived in Qt 6.6; older qt6ct ignores it).
QT_ROLES = (
    "WindowText", "Button", "Light", "Midlight", "Dark", "Mid", "Text", "BrightText",
    "ButtonText", "Base", "Window", "Shadow", "Highlight", "HighlightedText", "Link",
    "LinkVisited", "AlternateBase", "NoRole", "ToolTipBase", "ToolTipText",
    "PlaceholderText", "Accent",
)


def qt6ct_colors(t: Tokens, mode: str) -> str:
    e, r = t.editor[mode], t.roles[mode]
    active = {
        "WindowText": e["text"], "Button": e["surface"],
        # Fusion draws bevels from these: lit above the button, shade below.
        "Light": e["lineHighlight"], "Midlight": e["background"],
        "Dark": e["border"], "Mid": e["chrome"],
        "Text": e["text"], "BrightText": e["background"], "ButtonText": e["text"],
        "Base": e["background"], "Window": e["background"], "Shadow": r["shadow"],
        "Highlight": e["accentSolid"], "HighlightedText": e["onAccentSolid"],
        "Link": e["accent"], "LinkVisited": e["accentSolid"],
        "AlternateBase": e["lineHighlight"], "NoRole": e["background"],
        "ToolTipBase": r["bgRaised"], "ToolTipText": r["textPrimary"],
        "PlaceholderText": e["textFaint"], "Accent": e["accentSolid"],
    }
    # Disabled controls: the faint ink, which still passes AA on the page.
    disabled = {**active, **{k: e["textFaint"] for k in ("WindowText", "Text", "ButtonText")}}

    def row(colors: dict[str, str]) -> str:
        return ", ".join(colors[k].lower() for k in QT_ROLES)

    return (
        f"# {HEADER}\n# Uses editor.{mode} and roles.{mode}; order is QPalette::ColorRole:\n"
        f"# {', '.join(QT_ROLES)}\n\n"
        "[ColorScheme]\n"
        f"active_colors={row(active)}\n"
        f"inactive_colors={row(active)}\n"
        f"disabled_colors={row(disabled)}\n"
    )
