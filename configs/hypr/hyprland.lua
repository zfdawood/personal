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

-- ── Keyboard ────────────────────────────────────────────────────────────────
-- Sets the typing layout and the focus keys, which sit where vim's h/j/k/l
-- physically are (qwerty H J K L, dvorak D H T N):
--   "qwerty"         a plain keyboard, typing QWERTY
--   "dvorak"         a plain keyboard; Hyprland remaps it to Dvorak
--   "dvorak-native"  the keyboard itself sends Dvorak (QMK/ZMK firmware), so
--                    Hyprland must NOT remap it again; Dvorak focus keys only
-- `lock` is SUPER+L, except on QWERTY, where L is already "focus right".
local keyboard = settings.keyboard or "dvorak-native"

local layouts = {
    ["qwerty"]        = { variant = "",       left = "H", down = "J", up = "K", right = "L", lock = "SHIFT + L" },
    ["dvorak"]        = { variant = "dvorak", left = "D", down = "H", up = "T", right = "N", lock = "L" },
    ["dvorak-native"] = { variant = "",       left = "D", down = "H", up = "T", right = "N", lock = "L" },
}
local kb = assert(layouts[keyboard],
    "keyboard must be \"qwerty\", \"dvorak\" or \"dvorak-native\"")

-- ── Monitors ────────────────────────────────────────────────────────────────
-- `preferred` auto-detects; for a real machine add one per output, e.g.
--   hl.monitor({ output = "DP-1", mode = "2560x1440@144", position = "0x0", scale = 1 })
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = 1,
})

-- ── GUI apps ────────────────────────────────────────────────────────────────
-- Qt apps take their palette and fonts from qt6ct, which apply.py points at
-- the current day/night colors (tools/gui.py); GTK apps get theirs from
-- gtk.css and gsettings, also set by apply.py. One cursor everywhere: the
-- same theme and size apply.py gives GTK.
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("XCURSOR_THEME", "Adwaita")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

-- ── Autostart ───────────────────────────────────────────────────────────────
-- apply.py --startup links the right day/night files and makes sure the
-- wallpaper for this screen size exists; Quickshell draws it, plus the bar,
-- the launcher and the settings menu.
local share = (os.getenv("XDG_DATA_HOME") or (os.getenv("HOME") .. "/.local/share")) .. "/cozy-archive"
hl.on("hyprland.start", function()
    -- Quickshell without qt6ct: it draws every color itself from the tokens,
    -- and a platform theme would only add a second source of fonts and colors.
    hl.exec_cmd("python3 " .. share .. "/apply.py --startup; env -u QT_QPA_PLATFORMTHEME quickshell")
    hl.exec_cmd("mako")
    hl.exec_cmd("hypridle")       -- locks on idle and before sleep (hypridle.conf)
    -- Shows the password prompt when an app asks for admin rights (mounting,
    -- pkexec, installers); without an agent those requests fail silently.
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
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
        border_size      = 3,      -- 3, not 2: the focused window's edge is easier to find
        -- Light from the top left (the shadows fall down-right): the top and
        -- left faces of each border are lit, the bottom and right in shade.
        col = {
            active_border   = faceted(c.rgb.focusBorder, c.rgb.focusBorderShade),
            inactive_border = faceted(c.rgb.highlight,   c.rgb.shadow),
        },
        layout           = "dwindle",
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
        preserve_split = true,
    },

    -- Scrolling is only used as "three columns" (SUPER+Tab), so its width is
    -- set here: a workspace rule's layout_opts doesn't reach it (checked on
    -- 0.57.2; centered master's orientation does).
    scrolling = {
        column_width = 1 / 3,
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
local mod  = "SUPER"
local term = "kitty"
local function key(k) return mod .. " + " .. k end

hl.bind(key("Return"), hl.dsp.exec_cmd(term))
hl.bind(key("Q"),      hl.dsp.window.close())
hl.bind(key("M"),      hl.dsp.exec_cmd("quickshell ipc call settings power"))   -- settings, at lock/log out/suspend/…
hl.bind(key("W"),      hl.dsp.exec_cmd("quickshell ipc call settings wifi"))    -- settings, at Wi-Fi (Bluetooth below)
hl.bind(key("E"),      hl.dsp.exec_cmd(term .. " --class yazi -e yazi"))   -- files: yazi, themed from tokens
hl.bind(key("Z"),      hl.dsp.exec_cmd(share .. "/zed-here.sh"))   -- Zed, on the focused terminal's folder
hl.bind(key("B"),      hl.dsp.exec_cmd("firefox"))
hl.bind(key("V"),      hl.dsp.window.float({ action = "toggle" }))
hl.bind(key("F"),      hl.dsp.window.fullscreen())
hl.bind(key("Space"),  hl.dsp.exec_cmd("quickshell ipc call launcher toggle"))
-- Tap SUPER alone for the same search. A release bind on the modifier itself
-- only fires when nothing else was pressed in between, so SUPER+E etc. don't.
hl.bind("SUPER + SUPER_L", hl.dsp.exec_cmd("quickshell ipc call launcher toggle"), { release = true })
-- Live captions (Captions.qml + captions.py): SUPER+C on/off, SUPER+SHIFT+C
-- cycles what they listen to: computer audio → room mic → both.
hl.bind(key("C"),         hl.dsp.exec_cmd("quickshell ipc call captions toggle"))
hl.bind(key("SHIFT + C"), hl.dsp.exec_cmd("quickshell ipc call captions cycleSource"))
hl.bind(key("comma"),  hl.dsp.exec_cmd("quickshell ipc call settings toggle"))
hl.bind(key("period"), hl.dsp.exec_cmd("quickshell ipc call mode toggle"))   -- day ↔ night
-- Lock: Quickshell's login card (Lock.qml). Through logind, so hypridle and
-- anything else that locks the session all land in the same place.
-- (Not SUPER+Escape: VM viewers keep that one for themselves.)
hl.bind(key(kb.lock), hl.dsp.exec_cmd("pgrep -x hypridle >/dev/null && loginctl lock-session || quickshell ipc call lock lock"))

-- Screenshots (screenshot.sh): saved to ~/Pictures/Screenshots and copied to
-- the clipboard. Print drags out a region, SHIFT+Print takes the whole monitor;
-- SUPER+S / SUPER+SHIFT+S do the same on keyboards without a Print key.
local shot = share .. "/screenshot.sh"
hl.bind("Print",          hl.dsp.exec_cmd(shot .. " region"))
hl.bind("SHIFT + Print",  hl.dsp.exec_cmd(shot .. " screen"))
hl.bind(key("S"),         hl.dsp.exec_cmd(shot .. " region"))
hl.bind(key("SHIFT + S"), hl.dsp.exec_cmd(shot .. " screen"))

-- Media keys. The keyboard sends XF86 keycodes, and with no desktop environment
-- nothing acts on them unless they're bound here. `locked` keeps them working
-- on the lock screen; `repeating` lets volume ramp while the key is held.
-- Volume stops at 100% (-l 1).
local sink = "@DEFAULT_AUDIO_SINK@"
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 " .. sink .. " 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume " .. sink .. " 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute " .. sink .. " toggle"),     { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
hl.bind("XF86AudioPlay",        hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause",       hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext",        hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPrev",        hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

-- Focus (vim positions for the chosen keyboard, + arrows)
for _, pair in ipairs({
    { kb.left, "left" }, { kb.down, "down" }, { kb.up, "up" }, { kb.right, "right" },
    { "left", "left" }, { "right", "right" }, { "up", "up" }, { "down", "down" },
}) do
    hl.bind(key(pair[1]), hl.dsp.focus({ direction = pair[2] }))
    -- SHIFT + the same key swaps the focused window with its neighbour that
    -- way: dwindle has no master slot, so this is how a window reaches the
    -- big half. Skipped where it would take the lock key (QWERTY's SHIFT+L);
    -- SUPER+SHIFT+Right still swaps right there.
    if "SHIFT + " .. pair[1] ~= kb.lock then
        hl.bind(key("SHIFT + " .. pair[1]), hl.dsp.window.swap({ direction = pair[2] }))
    end
end

-- Workspaces 1–5 (match the bar's numbered squares)
for i = 1, 5 do
    hl.bind(key(i),              hl.dsp.focus({ workspace = i }))
    hl.bind(key("SHIFT + " .. i), hl.dsp.window.move({ workspace = i }))
end

-- Layout per workspace: SUPER+Tab steps the focused workspace through these,
-- SUPER+SHIFT+Tab back. Other workspaces keep theirs. On 1920 px:
--   dwindle   each new window halves the focused one (the default)
--   columns   three 640 px full-height columns; more scroll in sideways
--   center    a main window in the middle, stacks either side (432|1056|432);
--             only once there are 3 windows, before that main + one stack
-- A choice is a live workspace rule, saved to the file below so login and
-- config reloads bring it back. It's state, not a setting: SUPER+Tab is the
-- only thing that writes it.
local LAYOUTS = {
    { key = "dwindle", rule = { layout = "dwindle" } },
    { key = "columns", rule = { layout = "scrolling" } },
    { key = "center",  rule = { layout = "master", layout_opts = { orientation = "center" } } },
}
local state_dir  = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/cozy-archive"
local state_file = state_dir .. "/workspace-layouts.lua"

local function layout_index(k)
    for i, l in ipairs(LAYOUTS) do if l.key == k then return i end end
end

-- { ["2"] = "columns", … }: only workspaces off dwindle are listed.
local ok_state, ws_layouts = pcall(dofile, state_file)
if not ok_state or type(ws_layouts) ~= "table" then ws_layouts = {} end

local function apply_layout(ws, k)
    local rule = { workspace = ws }
    for name, v in pairs(LAYOUTS[layout_index(k)].rule) do rule[name] = v end
    hl.workspace_rule(rule)
end

for ws, k in pairs(ws_layouts) do
    if layout_index(k) then apply_layout(ws, k) else ws_layouts[ws] = nil end
end

local function save_layouts()
    os.execute("mkdir -p '" .. state_dir .. "'")
    local names = {}
    for ws in pairs(ws_layouts) do names[#names + 1] = ws end
    table.sort(names)
    local lines = { "-- Written by SUPER+Tab (hyprland.lua): each workspace's layout.", "return {" }
    for _, ws in ipairs(names) do
        lines[#lines + 1] = string.format("    [%q] = %q,", ws, ws_layouts[ws])
    end
    lines[#lines + 1] = "}"
    -- Write beside it, then rename: a crash mid-write can't leave half a file.
    local f = io.open(state_file .. ".tmp", "w")
    if not f then return end
    f:write(table.concat(lines, "\n"), "\n")
    f:close()
    os.rename(state_file .. ".tmp", state_file)
end

local function step_layout(step)
    local ws = hl.get_active_workspace()
    if not ws or ws.special or not ws.id then return end
    local id   = tostring(ws.id)
    local i    = layout_index(ws_layouts[id] or "dwindle")
    local next = LAYOUTS[(i - 1 + step) % #LAYOUTS + 1].key
    apply_layout(id, next)
    ws_layouts[id] = next ~= "dwindle" and next or nil
    save_layouts()
end

hl.bind(key("Tab"),         function() step_layout(1) end)
hl.bind(key("SHIFT + Tab"), function() step_layout(-1) end)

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
