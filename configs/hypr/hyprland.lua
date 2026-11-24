-- ── Warm Terminal / Cozy Archive — Hyprland (Lua config, Hyprland ≥ 0.57) ────
-- Paper on a desk: windows are parchment cards on a wooden desk (Quickshell
-- draws the wallpaper), each with cut corners, a bevelled edge lit from the
-- top left, and a hard shadow falling down-right. Every gap on screen is the
-- same 8px (2 × the 4px unit); the bar and menus follow the same rules.

-- ── Settings ────────────────────────────────────────────────────────────────
-- Written by apply.py from ~/.config/cozy-archive/settings.json; change them
-- from the settings menu (SUPER+comma). Defaults if it hasn't run yet.
-- dofile, not require: require caches, and these change while Hyprland runs.
local confdir = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
local ok, settings = pcall(dofile, confdir .. "/hypr/settings.lua")
if not ok or type(settings) ~= "table" then settings = {} end
local mode = settings.mode == "dark" and "dark" or "light"

-- Palette (both modes) — generated from tokens.toml.
local c = require("./colors.lua")[mode]

-- ── Keyboard and layout ─────────────────────────────────────────────────────
-- The keyboard setting sets the typing layout and the direction keys, which
-- sit where vim's h/j/k/l physically are (qwerty H J K L, dvorak D H T N):
--   "qwerty"         a plain keyboard, typing QWERTY
--   "dvorak"         a plain keyboard; Hyprland remaps it to Dvorak
--   "dvorak-native"  the keyboard itself sends Dvorak (QMK/ZMK firmware), so
--                    Hyprland must NOT remap it again; Dvorak keys only
-- Both tables come from tools/keys.py, which also writes the Zed and VS Code
-- keymaps, so the editors use the same four keys (with ALT) as the desktop.
local keys = require("./keys.lua")
local keyboard = settings.keyboard or "dvorak-native"
local kb = assert(keys.keyboards[keyboard],
    "keyboard must be \"qwerty\", \"dvorak\" or \"dvorak-native\"")

-- The tiling layout, picked from the bar (click its name) or SUPER+Tab.
local layout = "dwindle"
for _, l in ipairs(keys.layouts) do
    if settings.layout == l then layout = l end
end

-- ── Monitors ────────────────────────────────────────────────────────────────
-- `preferred` auto-detects; for a real machine add one per output, e.g.
--   hl.monitor({ output = "DP-1", mode = "2560x1440@144", position = "0x0", scale = 1 })
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = 1,
})

-- ── Autostart ───────────────────────────────────────────────────────────────
-- apply.py --startup links the right day/night files and makes sure the
-- wallpaper for this screen size exists; Quickshell draws it, plus the bar,
-- the launcher and the settings menu.
local share = (os.getenv("XDG_DATA_HOME") or (os.getenv("HOME") .. "/.local/share")) .. "/cozy-archive"
hl.on("hyprland.start", function()
    hl.exec_cmd("python3 " .. share .. "/apply.py --startup; quickshell")
    hl.exec_cmd("mako")
end)

-- A border that's flat-shaded, not smoothly blended: five stops of the lit
-- color then five of the shaded one (10 is Hyprland's maximum), so the 45°
-- gradient is solid on each side and only blends in a thin band across the
-- diagonal — a bevel with two faces, like low-poly geometry.
local function faceted(lit, shade)
    return { colors = { lit, lit, lit, lit, lit, shade, shade, shade, shade, shade }, angle = 45 }
end

-- ── Look & feel ─────────────────────────────────────────────────────────────
hl.config({
    general = {
        gaps_in          = 4,      -- per side, so 8 between two windows
        gaps_out         = 8,      -- screen edge and bar → window
        border_size      = 2,
        -- Light from the top left (the shadows fall down-right): the top and
        -- left faces of each border are lit, the bottom and right in shade.
        col = {
            active_border   = faceted(c.rgb.focusBorder, c.rgb.focusBorderShade),
            inactive_border = faceted(c.rgb.highlight,   c.rgb.shadow),
        },
        layout           = layout,
        resize_on_border = true,
    },

    decoration = {
        -- Cut corners: rounding_power = 1 makes the corner "curve" a straight
        -- 45° line, so an 8px rounding is an 8px chamfer — the low-poly corner.
        -- The border and the shadow follow the same shape.
        rounding       = 8,
        rounding_power = 1,
        -- No blur: paper, not glass. The shadow is sharp and offset, like a
        -- card resting on a desk, not a glow.
        blur   = { enabled = false },
        shadow = {
            enabled = true,
            sharp   = true,
            range   = 0,          -- no spread: exactly the window's shape…
            offset  = { 4, 4 },   -- …moved one unit down-right
            color   = c.shadow,
        },
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
    },

    animations = { enabled = true },

    dwindle = {
        preserve_split = true,   -- needed for togglesplit (SUPER+X)
    },

    misc = {
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        background_color         = c.desk,   -- under the wallpaper, if it's missing
    },

    input = {
        kb_layout    = "us",
        kb_variant   = kb.variant,
        follow_mouse = 1,
        sensitivity  = 0,
        touchpad     = { natural_scroll = true },
    },
})

-- Snappy, mechanical — nothing bouncy. (speed is in deciseconds)
hl.curve("crisp", { type = "bezier", points = { {0.2, 0.0}, {0.2, 1.0} } })
hl.animation({ leaf = "windows",    enabled = true, speed = 3, bezier = "crisp" })
hl.animation({ leaf = "fade",       enabled = true, speed = 3, bezier = "crisp" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3, bezier = "crisp", style = "slide" })
hl.animation({ leaf = "border",     enabled = true, speed = 4, bezier = "crisp" })

-- ── Keybinds ────────────────────────────────────────────────────────────────
-- The direction keys (kb.left …) follow the keyboard setting; everything else
-- is the same letter on every keyboard. The modifier says what moves:
--   SUPER + dir           focus the window there
--   SUPER + SHIFT + dir   move this window there
--   SUPER + CTRL + dir    put this window into the group there (tabs in one tile)
--   SUPER + arrows        resize
local mod  = "SUPER"
local term = "kitty"
local function key(k) return mod .. " + " .. k end
local dirs = {
    { kb.left, "left" }, { kb.down, "down" }, { kb.up, "up" }, { kb.right, "right" },
}

hl.bind(key("Return"), hl.dsp.exec_cmd(term))
hl.bind(key("Q"),      hl.dsp.window.close())
hl.bind(key("M"),      hl.dsp.exit())
hl.bind(key("E"),      hl.dsp.exec_cmd("nautilus"))
hl.bind(key("V"),      hl.dsp.window.float({ action = "toggle" }))
hl.bind(key("Space"),  hl.dsp.exec_cmd("quickshell ipc call launcher toggle"))
hl.bind(key("comma"),  hl.dsp.exec_cmd("quickshell ipc call settings toggle"))
hl.bind(key("CTRL + R"), hl.dsp.reload_config())

-- One window fills the screen but keeps the bar (like a monocle), or truly fullscreen.
hl.bind(key("F"),         hl.dsp.window.fullscreen({ mode = "maximized" }))
hl.bind(key("SHIFT + F"), hl.dsp.window.fullscreen({ mode = "fullscreen" }))

-- Focus, move, group
for _, d in ipairs(dirs) do
    hl.bind(key(d[1]),              hl.dsp.focus({ direction = d[2] }))
    hl.bind(key("SHIFT + " .. d[1]), hl.dsp.window.move({ direction = d[2] }))
    hl.bind(key("CTRL + " .. d[1]),  hl.dsp.window.move({ into_group = d[2] }))
end
hl.bind(key("U"),             hl.dsp.window.move({ out_of_group = true }))   -- ungroup
hl.bind(key("bracketleft"),   hl.dsp.group.prev())                           -- tabs in a group
hl.bind(key("bracketright"),  hl.dsp.group.next())

-- Resize (arrows): right/up grow, left/down shrink.
for _, r in ipairs({ { "right", 40, 0 }, { "left", -40, 0 }, { "up", 0, 40 }, { "down", 0, -40 } }) do
    hl.bind(key(r[1]), hl.dsp.window.resize({ x = r[2], y = r[3], relative = true }), { repeating = true })
end

-- Monitors: the first two keys of the left home row are the screen to the
-- left and the screen to the right (qwerty A S, dvorak A O).
hl.bind(key(kb.monitorLeft),             hl.dsp.focus({ monitor = "l" }))
hl.bind(key(kb.monitorRight),            hl.dsp.focus({ monitor = "r" }))
hl.bind(key("SHIFT + " .. kb.monitorLeft),  hl.dsp.window.move({ monitor = "l" }))
hl.bind(key("SHIFT + " .. kb.monitorRight), hl.dsp.window.move({ monitor = "r" }))

-- Workspaces 1–5 (match the bar's numerals)
for i = 1, 5 do
    hl.bind(key(i),              hl.dsp.focus({ workspace = i }))
    hl.bind(key("SHIFT + " .. i), hl.dsp.window.move({ workspace = i }))
end

-- Layout: SUPER+Tab goes through them (the bar shows which one, and how it
-- tiles). Quickshell owns the setting, so the key asks it; apply.py then
-- writes settings.lua and reloads this file.
hl.bind(key("Tab"),         hl.dsp.exec_cmd("quickshell ipc call layout next"))
hl.bind(key("SHIFT + Tab"), hl.dsp.exec_cmd("quickshell ipc call layout prev"))

-- What each layout does with the same three keys:
--   SUPER + SHIFT + Return   promote: this window takes the biggest tile
--   SUPER + X                flip: turn the split / the stack around
--   SUPER + SHIFT + [ ]      cycle focus (monocle shows one window at a time)
local per_layout = {
    dwindle   = { promote = "movetoroot", flip = "togglesplit" },
    master    = { promote = "swapwithmaster master", flip = "orientationnext" },
    scrolling = { promote = "promote" },
    monocle   = { prev = "cycleprev", next = "cyclenext" },
}
local here = per_layout[layout]
if here.promote then hl.bind(key("SHIFT + Return"), hl.dsp.layout(here.promote)) end
if here.flip    then hl.bind(key("X"),              hl.dsp.layout(here.flip)) end
if here.prev then
    hl.bind(key("SHIFT + bracketleft"),  hl.dsp.layout(here.prev))
    hl.bind(key("SHIFT + bracketright"), hl.dsp.layout(here.next))
else
    hl.bind(key("SHIFT + bracketleft"),  hl.dsp.window.cycle_next({ next = false }))
    hl.bind(key("SHIFT + bracketright"), hl.dsp.window.cycle_next({ next = true }))
end

-- Mouse drag move/resize
hl.bind(key("mouse:272"), hl.dsp.window.drag(),   { mouse = true })
hl.bind(key("mouse:273"), hl.dsp.window.resize(), { mouse = true })

-- ── Window rules ────────────────────────────────────────────────────────────
-- Apps don't get to maximize themselves; the tiling layout decides sizes.
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})
