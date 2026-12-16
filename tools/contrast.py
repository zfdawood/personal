#!/usr/bin/env python3
"""Contrast checker for the Cozy Archive tokens.

Every color a program might render as *text* has to be readable against the
background it will actually sit on. "Readable" is WCAG 2.x relative-luminance
contrast (https://www.w3.org/TR/WCAG21/#dfn-contrast-ratio):

    4.5:1  minimum for normal text (AA)
    7.0:1  enhanced (AAA) — used for the main body-text pairs
    3.0:1  non-text UI state, e.g. the focused window's border (WCAG 1.4.11)

Surfaces are a different question: not "can I read it" but "does this sit on
that". WCAG has no rule for it, so it's checked as a lightness step in OKLab
(https://bottosson.github.io/posts/oklab/), whose L is close to perceptually
uniform: the same ΔL looks like the same step in light mode and dark mode.

Usage:
    tools/contrast.py            check all rules; exit 1 on any failure
    tools/contrast.py --preview  print truecolor samples of both terminal palettes

Both modes are always checked, whichever one tokens.toml has active, so
flipping the switch can never land on an unreadable palette.

Stdlib only, so it runs anywhere the repo does.
"""

from __future__ import annotations

import sys
from dataclasses import dataclass
from typing import Mapping

import tints
from tokens import MODES, Colors, Tokens, load

AA = 4.5
AAA = 7.0
NON_TEXT = 3.0

RGB = tuple[float, float, float]


# ── Color math (pure) ───────────────────────────────────────────────────────

def parse_hex(h: str) -> RGB:
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255, int(h[2:4], 16) / 255, int(h[4:6], 16) / 255)


def _linear(c: float) -> float:
    # sRGB transfer function inverse (the threshold is 0.04045 in the sRGB spec;
    # WCAG's 0.03928 differs only for values no 8-bit channel can hit).
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def luminance(rgb: RGB) -> float:
    r, g, b = map(_linear, rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def oklab_l(h: str) -> float:
    """OKLab lightness in [0, 1] (Björn Ottosson's sRGB → LMS → OKLab matrices)."""
    r, g, b = map(_linear, parse_hex(h))
    l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
    m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
    s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b
    return 0.2104542553 * l ** (1 / 3) + 0.7936177850 * m ** (1 / 3) - 0.0040720420 * s ** (1 / 3)


def lightness_step(upper: str, lower: str) -> float:
    """How far `lower` sits below `upper` in OKLab L (negative if above)."""
    return oklab_l(upper) - oklab_l(lower)


def contrast(a: str, b: str) -> float:
    """WCAG contrast ratio, in [1, 21]; symmetric in its arguments."""
    hi, lo = sorted((luminance(parse_hex(a)), luminance(parse_hex(b))), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


# ── Rules ───────────────────────────────────────────────────────────────────

@dataclass(frozen=True)
class Rule:
    fg: str          # token rendered as text…
    bg: str          # …on top of this token
    minimum: float
    why: str


ACCENTS = [1, 2, 3, 4, 5, 6, 9, 10, 11, 12, 13, 14]

_TERMINAL_COMMON: list[Rule] = [
    Rule("foreground", "background", AAA, "body text"),
    Rule("color8", "background", AA, "dim text (comments, autosuggestions)"),
    *(Rule(f"color{n}", "background", AA, "ANSI accent as text") for n in ACCENTS),
    Rule("color7", "color0", AA, "white on black (inverse video, TUIs)"),
    Rule("color15", "color0", AA, "bright white on black"),
    Rule("selection_foreground", "selection_background", AA, "selected text"),
    Rule("cursor_text_color", "cursor", AA, "character under the block cursor"),
    Rule("active_tab_foreground", "active_tab_background", AA, "active tab title"),
    Rule("inactive_tab_foreground", "inactive_tab_background", AA, "inactive tab title"),
]

# ANSI semantics are kept (black dark, white light), so which of them is text
# on the default background depends on the mode; the other is exempt there.
TERMINAL_RULES: Mapping[str, list[Rule]] = {
    "light": [
        *_TERMINAL_COMMON,
        Rule("color0", "background", AA, "black text"),
    ],
    "dark": [
        *_TERMINAL_COMMON,
        Rule("color7", "background", AA, "white text"),
        Rule("color15", "background", AA, "bright white text"),
    ],
}

# Applied to roles.light and roles.dark alike (bar, mako). textTertiary is
# deliberately absent: it only marks inactive UI (empty workspaces), which
# WCAG exempts from contrast requirements.
ROLE_RULES: list[Rule] = [
    Rule("textPrimary", "bgPrimary", AAA, "clock, workspace numbers, notifications"),
    Rule("textSecondary", "bgPrimary", AA, "meter labels, low-urgency notifications, captions in progress"),
    Rule("onAccentSolid", "accentSolid", AA, "active workspace number"),
    Rule("focusBorder", "bgPrimary", NON_TEXT, "focused window edge, lit side"),
    Rule("focusBorderShade", "bgPrimary", NON_TEXT, "focused window edge, shaded side"),
    Rule("pencil", "bgPrimary", AA, "the clock, pencilled in"),
    Rule("alert", "bgPrimary", AA, "login and caption errors"),
    Rule("textPrimary", "bgAlt", AA, "typed text in a slot (launcher, login); the cpu meter's end mark"),
    # The raised paper: menus, the launcher and the caption strip, over windows.
    Rule("textPrimary", "bgRaised", AAA, "menu text, captions"),
    Rule("textSecondary", "bgRaised", AA, "menu labels, captions in progress, file folders"),
    Rule("alert", "bgRaised", AA, "caption and save errors"),
]


@dataclass(frozen=True)
class Step:
    upper: str       # this surface…
    lower: str       # …must sit at least `minimum` OKLab L above this one
    minimum: float
    why: str


# These floors are this project's own, not a published standard: picked by eye
# as where a step stops reading as a tint and starts reading as a different
# surface. Above the floor, how big a step to take is taste. Night can't go as
# far as day: there's little room below umber before black.
STEP_RULES: list[Step] = [
    Step("bgPrimary", "desk", 0.09, "papers lie on the desk"),
    Step("desk", "shadow", 0.05, "a card's shadow shows on the desk"),
    Step("bgRaised", "bgPrimary", 0.05, "an overlay reads as a lighter sheet over the papers"),
]

# The web sheet (brand.css): text on the parchment, chips and the footer label on
# the recess, and the same paper-over-desk steps as the desktop.
WEB_RULES: list[Rule] = [
    Rule("ink", "sheet", AAA, "running text"),
    Rule("muted", "sheet", AA, "ledes, labels, captions"),
    Rule("faint", "sheet", AA, "source lines, the header strip"),
    Rule("gel", "sheet", AA, "item numbers, dates, asks, quotes"),
    Rule("pink", "sheet", AA, "+/- marks"),
    Rule("good", "sheet", AA, "done tags"),
    Rule("ink", "recess", AA, "chip labels"),
    Rule("muted", "recess", AA, "the footer label"),
    Rule("sheet", "ink", AA, "a focused chip (inverted block)"),
]
WEB_STEPS: list[Step] = [
    Step("sheet", "desk", 0.09, "the sheet lies on the desk"),
    Step("desk", "shadow", 0.05, "the sheet's shadow shows on the desk"),
]

# Editors (Zed, VS Code): UI text on its surfaces, and every code color as text
# on the editor background (checked as syntax.* against editor.background).
EDITOR_RULES: list[Rule] = [
    Rule("text", "background", AAA, "code and body text"),
    Rule("textMuted", "background", AA, "secondary text"),
    Rule("textFaint", "background", AA, "line numbers, placeholders"),
    Rule("text", "surface", AA, "sidebar and panel text"),
    Rule("textMuted", "surface", AA, "inactive tab titles"),
    Rule("text", "chrome", AA, "title and status bars"),
    Rule("text", "selection", AA, "selected text"),
    Rule("text", "lineHighlight", AAA, "the current line"),
    Rule("onAccentSolid", "accentSolid", AA, "button and badge text"),
    Rule("accent", "background", NON_TEXT, "focus borders"),
    Rule("accent", "background", AA, "links and accent text in GTK and Qt apps (tools/gui.py)"),
    Rule("cursor", "background", NON_TEXT, "the cursor"),
    *(Rule(k, "background", AA, "diagnostic text") for k in ("error", "warning", "success", "info")),
]
SYNTAX_KEYS = ("comment", "keyword", "string", "number", "constant", "function", "type", "tag",
               "attribute", "property", "variable", "operator", "punctuation")
SYNTAX_RULES: list[Rule] = [Rule(f"syntax.{k}", "background", AA, "code") for k in SYNTAX_KEYS]


@dataclass(frozen=True)
class Result:
    rule: Rule
    fg_hex: str
    bg_hex: str
    ratio: float

    @property
    def ok(self) -> bool:
        return self.ratio >= self.rule.minimum


def evaluate(rules: list[Rule], colors: Mapping[str, str]) -> list[Result]:
    return [
        Result(r, colors[r.fg], colors[r.bg], contrast(colors[r.fg], colors[r.bg]))
        for r in rules
    ]


# ── Output ──────────────────────────────────────────────────────────────────

def _swatch(fg: str, bg: str, text: str) -> str:
    """Truecolor sample, independent of whatever theme the terminal runs."""
    (fr, fg_, fb), (br, bg_, bb) = (
        tuple(round(c * 255) for c in parse_hex(x)) for x in (fg, bg)
    )
    return f"\033[38;2;{fr};{fg_};{fb};48;2;{br};{bg_};{bb}m{text}\033[0m"


@dataclass(frozen=True)
class StepResult:
    rule: Step
    step: float

    @property
    def ok(self) -> bool:
        return self.step >= self.rule.minimum


def _report_steps(title: str, rules: list[Step], colors: Colors, tty: bool) -> list[StepResult]:
    results = [StepResult(r, lightness_step(colors[r.upper], colors[r.lower])) for r in rules]
    print(title)
    for res in results:
        mark = "ok  " if res.ok else "FAIL"
        sample = _swatch(colors[res.rule.lower], colors[res.rule.upper], " ██ ") if tty else ""
        print(
            f"  {mark} ΔL {res.step:4.2f} ≥ {res.rule.minimum:<4} "
            f"{res.rule.upper:<11} over {res.rule.lower:<8} {sample} {res.rule.why}"
        )
    return results


def _report(title: str, rules: list[Rule], colors: Colors, tty: bool) -> list[Result]:
    missing = sorted({k for r in rules for k in (r.fg, r.bg)} - colors.keys())
    if missing:
        raise SystemExit(f"{title}: missing tokens {', '.join(missing)}")
    results = evaluate(rules, colors)
    print(title)
    for res in results:
        mark = "ok  " if res.ok else "FAIL"
        sample = _swatch(res.fg_hex, res.bg_hex, " Aa ") if tty else ""
        print(
            f"  {mark} {res.ratio:5.2f} ≥ {res.rule.minimum:<3}  "
            f"{res.rule.fg:<24} on {res.rule.bg:<22} {sample} {res.rule.why}"
        )
    return results


# ── See-through surfaces ([structure] alpha) ────────────────────────────────
# A surface with alpha < 1 shows the desk through it, so its text sits on the
# surface blended over whatever desk pixel is behind. The desk is dithered to
# its ramp colors only (tokens.toml [wallpaper], wallpaper.py), so checking
# against the surface over each of those colors, plus the plain desk color, is
# exact for the desk, not a sample. (Windows only overlap the bar or each other
# when floating, which isn't covered.) Compositors blend in sRGB, so we do too.

BAR_TEXT = {"textPrimary", "textSecondary", "pencil"}


def over(top: str, under: str, alpha: float) -> str:
    """`top` at `alpha` laid over `under`, blended per sRGB channel as compositors do."""
    a, b = parse_hex(top), parse_hex(under)
    return "#" + "".join(f"{round((alpha * x + (1 - alpha) * y) * 255):02X}" for x, y in zip(a, b))


def desk_colors(t: Tokens, mode: str) -> list[str]:
    ramps = t.wallpaper[mode].values()
    return sorted({c for ramp in ramps for c in ramp} | {t.roles[mode]["desk"]})


def see_through(rules: list[Rule], colors: Mapping[str, str], surfaces: set[str],
                alpha: float, desk: list[str]) -> tuple[list[Rule], dict[str, str]]:
    """The rules whose background is a see-through surface, each against the
    worst desk pixel for that text color: same thresholds, new backgrounds."""
    out_rules, out_colors = [], dict(colors)
    for r in rules:
        if r.bg not in surfaces:
            continue
        worst = min((over(colors[r.bg], d, alpha) for d in desk), key=lambda h: contrast(colors[r.fg], h))
        name = f"{r.bg} over desk"
        out_colors[f"{name}/{r.fg}"] = worst
        out_rules.append(Rule(r.fg, f"{name}/{r.fg}", r.minimum, r.why + " (worst desk pixel)"))
    return out_rules, out_colors


def sections(t: Tokens) -> list[tuple[str, list, Mapping[str, str]]]:
    """Every check, as (title, rules, the colors they name): the one list that
    `check` prints and tools/palette.py (the settings menu's color picker) reads."""
    alpha = t.structure["alpha"]

    def translucent(mode: str) -> list[tuple[str, list, Mapping[str, str]]]:
        if alpha >= 1:
            return []
        desk = desk_colors(t, mode)
        syntax = {"background": t.editor[mode]["background"], **{f"syntax.{k}": v for k, v in t.syntax[mode].items()}}
        found = [
            (f"terminal.{mode} see-through",
             *see_through(TERMINAL_RULES[mode], t.terminal[mode], {"background"}, alpha, desk)),
            (f"bar.{mode} see-through",          # the bar's own text: labels, numbers, the clock
             *see_through([r for r in ROLE_RULES if r.fg in BAR_TEXT], t.roles[mode], {"bgPrimary"}, alpha, desk)),
            (f"editor.{mode} see-through",
             *see_through(EDITOR_RULES, t.editor[mode], {"background", "surface", "chrome"}, alpha, desk)),
            (f"syntax.{mode} see-through",
             *see_through(SYNTAX_RULES, syntax, {"background"}, alpha, desk)),
        ]
        return [s for s in found if s[1]]

    def tinted(mode: str) -> list[tuple[str, list, Mapping[str, str]]]:
        """Each kitty window's tint ([terminal_tint], tools/tints.py): the text
        on its own paper, over the desk when the tint lets the desk through."""
        base, found = t.terminal[mode], []
        for name, (bg, a) in tints.terminal_tints(t, mode).items():
            if bg == base["background"] and a == alpha:
                continue   # the plain paper: checked as terminal.<mode> already
            colors = {**base, "background": bg}
            if a < 1:
                found.append((f"terminal.{mode} tint {name} see-through",
                              *see_through(TERMINAL_RULES[mode], colors, {"background"}, a, desk_colors(t, mode))))
            else:
                found.append((f"terminal.{mode} tint {name}",
                              [r for r in TERMINAL_RULES[mode] if r.bg == "background"], colors))
        return found

    return [
        s
        for mode in MODES
        for s in (
            *translucent(mode),
            *tinted(mode),
            (f"terminal.{mode}", TERMINAL_RULES[mode], t.terminal[mode]),
            (f"roles.{mode}", ROLE_RULES, t.roles[mode]),
            (f"surfaces.{mode}", STEP_RULES, t.roles[mode]),
            (f"web.{mode}", WEB_RULES, t.web[mode]),
            (f"web surfaces.{mode}", WEB_STEPS, t.web[mode]),
            (f"editor.{mode}", EDITOR_RULES, t.editor[mode]),
            (
                f"syntax.{mode}",
                SYNTAX_RULES,
                {"background": t.editor[mode]["background"], **{f"syntax.{k}": v for k, v in t.syntax[mode].items()}},
            ),
        )
    ]


def measure(rules: list, colors: Mapping[str, str]) -> list[Result | StepResult]:
    """Rules are contrast `Rule`s or lightness `Step`s; a section holds one kind."""
    if rules and isinstance(rules[0], Step):
        return [StepResult(r, lightness_step(colors[r.upper], colors[r.lower])) for r in rules]
    return evaluate(rules, colors)


def check() -> int:
    t = load()
    tty = sys.stdout.isatty()
    results = [
        r
        for title, rules, colors in sections(t)
        for r in (_report_steps if rules and isinstance(rules[0], Step) else _report)(title, rules, colors, tty)
    ]
    print(f"active mode: {t.mode}")
    failures = [r for r in results if not r.ok]
    print(f"{len(results) - len(failures)}/{len(results)} pass")
    return 1 if failures else 0


def preview() -> int:
    t = load()
    for mode in MODES:
        print(f"terminal.{mode}" + ("  (active)" if mode == t.mode else ""))
        _preview_one(t.terminal[mode])
        print()
    return 0


def _preview_one(c: Colors) -> None:
    bg = c["background"]
    names = ["black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"]
    print(_swatch(c["foreground"], bg, "  default foreground on background  ".ljust(44)))
    for i, name in enumerate(names):
        normal, bright = c[f"color{i}"], c[f"color{i + 8}"]
        print(
            _swatch(normal, bg, f"  {name:<8} {normal}  ")
            + _swatch(bright, bg, f"bright {bright}".ljust(22))
        )
    print(_swatch(c["color7"], c["color0"], "  white on black (inverse video)".ljust(44)))
    print(_swatch(c["selection_foreground"], c["selection_background"], "  selection".ljust(44)))
    print(_swatch(c["cursor_text_color"], c["cursor"], "█ cursor".ljust(44)))


if __name__ == "__main__":
    sys.exit(preview() if "--preview" in sys.argv[1:] else check())
