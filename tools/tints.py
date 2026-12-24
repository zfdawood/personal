"""Terminal tints: each kitty window's own sheet of paper, plain or pastel.

A tint ([terminal_tint.<name>] in tokens.toml) is a nudge, not a color, so the
same tint works by day and by night: push terminal.<mode>.background `chroma`
OKLab units toward `hue`, step its lightness `lift` away from the foreground
(lighter paper by day, darker by night, so contrast can only go up), and
multiply [structure] alpha by the tint's alpha. gen.py writes the results as
kitty config, and contrast.py checks them, both through `terminal_tints`.
"""

from __future__ import annotations

import math

import oklab
from tokens import Tint, Tokens


def nudge(hex_: str, tint: Tint, away_from: str) -> str:
    L, a, b = oklab.to_oklab(hex_)
    sign = 1 if L >= oklab.to_oklab(away_from)[0] else -1
    h = math.radians(tint.hue)
    return oklab.from_oklab((L + sign * tint.lift, a + tint.chroma * math.cos(h), b + tint.chroma * math.sin(h)))


def terminal_tints(t: Tokens, mode: str) -> dict[str, tuple[str, float]]:
    """name → (background hex, background_opacity), in tokens.toml order."""
    term = t.terminal[mode]
    return {
        name: (nudge(term["background"], tint, term["foreground"]), round(t.structure["alpha"] * tint.alpha, 4))
        for name, tint in t.terminal_tints.items()
    }
