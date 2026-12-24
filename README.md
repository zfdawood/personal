# personal

Everything that wears Z. Dawood's look, from one `tokens.toml`:

| Path | What |
|---|---|
| `configs/`, `tools/`, `templates/` | **Cozy Archive**, the Hyprland + Quickshell desktop (below) |
| `web/` | The brand for web pages, GENERATED: `brand.css`, `theme.js`, `Brand.elm`, glyphs |
| `editors/` | Zed and VS Code themes, GENERATED |
| `site/` | zdawood.dev: Elm, built from `web/`, deployed by Cloudflare ([site/README.md](site/README.md)) |
| `skills/` | Claude Code skills: `personal-brand` (the brand's rules) and `written-agenda` |

Nothing generated is copied by hand: the site and the skills read `web/` in place, so a change to
`tokens.toml` reaches all of them with `make`. `make check` keeps them current and readable.

# Warm Terminal / Cozy Archive

A Hyprland + Quickshell desktop theme: Signalis-style retro-terminal UI bones
(square panels, monospace type, instrument-panel meters) in a warm
library/archive palette — parchment, rust amber, dusty rose, sage moss. Minus
the horror, minus the clinical grey-and-red.

## Look

- **Paper on a desk.** Windows and the bar are parchment cards lying on a
  darker desk, each with a hard offset shadow (no blur). The step between desk
  and paper is measured, not eyeballed: `make check` holds it to a minimum
  OKLab lightness difference in both modes.
- **Lit from the top left.** The shadows fall down-right, so every edge
  follows the same light: borders run from a lit color (top/left) to a shaded
  one (bottom/right), cards have a 1px highlight lip, and the meters are slots
  cut into the bar. Both ends of the focused border pass the 3:1 check.
- **One spacing unit (4px).** Every gap on screen is 8px, whether between
  windows, from window to bar, or from screen edge to paper, and every size
  in the bar is a whole number of units.
- **One loud edge.** The focused window's 3px border is pink (the web's focus
  pink), at a contrast of at least 3:1 against the paper it outlines on both
  its lit and shaded sides (WCAG 1.4.11). Everything else is quiet.
- **Low-poly edges.** Corners are cut at 45° (Hyprland's rounding with
  `rounding_power = 1`), and every edge is a flat-shaded bevel: each face is
  shaded by how directly it faces the top-left light, so the top-left
  diagonal is brightest and the bottom-right darkest. Windows, the bar and
  the menus all follow the same rule. Windows and menus are cut 8px in; the
  bar, long and thin, only 4px.
- **A wooden desk, drawn by code.** `tools/wallpaper.py` paints low-poly
  planks and seeded vines at a quarter of screen resolution, dithers each
  material to its own palette ramp, and the desktop shows it at exactly 4×,
  so one wallpaper pixel is one 4px unit. Same seed, same picture.
- **Departure Mono at 11px.** It's a pixel font drawn on an 11px grid, so the
  bar uses that one size and builds hierarchy from color instead.
- **Bar-graph meters, not icons**: cpu / ram / volume as proportional fills.
  The cpu fill wears the trans flag's five stripes (1-1-2-1-1 px). By day
  those pale colors are only 1.2–1.45:1 on the parchment slot, so the fill
  ends in a 1px mark in the primary ink, where the level is read.
  Then the network, `wifi` with its signal or `eth` (`offline` in the alert
  ink; click for the Wi-Fi rows), and on a laptop the battery: `bat`, or
  `chg` on the charger, turning to the warning color at 15%, with a
  notification at 10%.
- **An archive moth** at the end of the bar, a rosy maple moth in pixels. It
  naps when the machine has been quiet for a minute, flutters when the cpu is
  busy, and frets when the battery is low or the network is down. It only
  repeats what the meters say. The art and the thresholds are in
  `quickshell/moth.js`, its colors in tokens.toml `[glyph]`.
- **Vines on the bar.** Two climbers grow up the bare strips at the sides of
  the desk and along the bar's top edge, hanging down only in the gaps beside
  the clock, never over text. `wallpaper.py` draws them once into the desk and
  once into a see-through strip that `Bar.qml` lays over the bar. "Grow new
  vines" in the settings regrows them too.
- **Workspaces as numerals**, with a solid bar under the active one; empty
  workspaces are faded.
- **One settings menu** (SUPER+comma, or click the clock): day/night,
  keyboard layout, 12/24-hour clock, "grow new vines", colors; then the
  session and power buttons (lock, log out, suspend, hibernate, restart, shut
  down; SUPER+M opens the menu there); then Wi-Fi and Bluetooth (SUPER+W opens
  it there). Up/Down through every row, Left/Right to change a setting or pick
  a button, Enter to press it, Tab between sections, Esc to close. Changes
  apply at once. The network and device lists start folded: the Wi-Fi and
  Bluetooth rows say what's connected, and Enter (or clicking the ›) shows
  the list. SUPER+W opens with Wi-Fi's list showing.
  - Wi-Fi lists networks with their signal; a new secured one gets a password
    field under it. Enterprise Wi-Fi (username and password) is left to `nmtui`.
  - Bluetooth lists paired and nearby devices to pair, connect and forget (F),
    with battery level where the device reports it.
- **Day ↔ night** in one step: SUPER+period.
- **Windows**: SUPER+direction (D H T N, or arrows) moves focus, SUPER+SHIFT+direction
  swaps with the neighbour that way, SUPER+SHIFT+1–5 sends a window to a workspace.
  SUPER+scroll steps to the next or previous tile: the next column on a
  three-column workspace, every tiled window in turn elsewhere.
- **A layout per workspace**: SUPER+Tab steps the focused workspace through dwindle
  (each window halves the last), three columns, a centered main window with
  stacks either side, and a main window on the left with a stack on the
  right; SUPER+SHIFT+Tab steps back. Remembered across logins in
  `~/.local/state/cozy-archive/workspace-layouts.lua`.
- **Screenshots**: Print (or SUPER+S) drags out a region, SHIFT+Print (or
  SUPER+SHIFT+S) takes the whole monitor. Each is saved to
  `~/Pictures/Screenshots` and copied to the clipboard; Esc cancels.
- **Notifications**: SUPER+G goes to the app behind the topmost toast, as
  clicking it would (a Claude Code toast takes you to its kitty window).
- **Media keys** do what they say (volume, mute, mic mute, play/pause,
  next/previous), on the lock screen too.
- **A lighter paper for what opens on top.** The launcher, menus, panels and
  caption strip are `bgRaised`: one step (OKLab ΔL ≥ 0.05, checked) lighter
  than the papers, with their own lit lip, so they read as lying over the
  windows. Every ink used on them is checked against it too.
- **Search** (tap SUPER, or SUPER+Space): apps first, then files and folders
  (marked `/`) under `~`, searched live on every keystroke with ripgrep, so a
  file saved a second ago is found (~20 ms for ~26k files). Hidden folders,
  anything a `.gitignore` excludes, and `node_modules` are skipped. Type to
  filter, arrows to choose, Enter to open (folders open in yazi), Shift+Enter
  to show a file in yazi.
- **Live captions** (SUPER+C; `make captions` once, ~650 MB): speech becomes
  text on a card at the bottom of the screen, entirely on this machine.
  SUPER+SHIFT+C switches what they listen to: the computer's audio (calls,
  videos), the room's mic, or both, each speaker on their own tagged line. Words
  the model may still revise are drawn in the secondary ink until the next pause.
  The card is always opaque, clicks pass through it, and a `cc` tag in the bar
  shows they're on. The model (NVIDIA's Nemotron streaming 0.6B, via
  sherpa-onnx) was picked by measurement over two other streaming models: the
  fewest errors on conversational speech, ~0.2× real time on two CPU threads,
  and the last word of a sentence shows about 0.25 s after it's spoken (median).
- **Colors** (Settings → Colors): the palette, edited in `tokens.toml` itself.
  Repaint a swatch with lightness / chroma / hue meters (OKLCH, so equal steps
  look equal) or a hex, or point a role at another swatch. Every check the
  swatch or role takes part in is shown live, before → after, by
  `contrast.py`'s own rules; Enter rewrites that one line of `tokens.toml`,
  regenerates and redeploys. A save that fails a check asks twice. The
  **Alpha** tab sets `[structure] alpha`. Keys: Up/Down choose, Right edits,
  Tab switches tabs; on a swatch Up/Down picks L / C / h / hex and Left/Right
  adjusts (Shift: bigger steps); on a role Left/Right picks the swatch; Enter
  saves, Esc undoes or closes.
- **See-through, if you want it** (`[structure] alpha`, 0.5–1): kitty (and
  yazi inside it), Zed, and the bar's face (its bevel stays solid). VS Code has
  no window transparency, so it stays opaque. Below 1, every text check on
  those surfaces is also run against the surface laid over each color the desk
  can show. The desk is dithered to its ramp colors only, so that worst case
  is exact. The dimmest text (comments, bright ANSI, line numbers) sits just
  above 4.5:1, so it fails at any alpha below 1 until those colors get darker.
- **Each terminal on its own paper** (`[terminal_tint]`): SUPER+Return opens
  kitty on the tint that the fewest open terminals have: plain parchment,
  or pastel mint, blush, sky or lilac (deep versions of the same hues at night).
  Each pastel is an OKLab push of the terminal background, with an alpha a hair
  below the rest. A window keeps its tint across day/night
  (`echo $COZY_TINT`). Every tint is contrast-checked over the desk; the
  see-through ones are lifted a step away from the text to pay for it.
- **One login card** for the lock screen (SUPER+L, 10 minutes idle, before
  sleep; PAM) and the boot greeter (greetd; `make greeter`). Same card, same tokens.
- **GUI apps match.** GTK 3/4 (adw-gtk3 + libadwaita's named colors) and Qt
  (qt6ct, Fusion) take their colors from the editor tokens, follow day/night,
  and use the brand's faces; one Adwaita cursor everywhere. A `gtk.css` of
  your own is moved aside once, never overwritten. Apps already open may
  need a restart to repaint.
- **Files** (SUPER+E): yazi in kitty, text first (`/ @ * !` markers, no icon
  font), its theme and code-preview colors generated from the editor tokens.

## Structure

```
tokens.toml         ← every color: swatches → roles (light/dark) → terminal
templates/          ← mako.config (mako has no include, so it's templated whole)
tools/              ← gen.py (tokens → configs), contrast.py (contrast + surface checks)
                       apply.py (settings → running desktop), wallpaper.py
configs/
  quickshell/
    Theme.qml       ← structure (spacing unit, borders, fonts), role names
    Tokens.qml      ← GENERATED light/dark role colors
    Settings.qml    ← settings.json, live; runs apply.py on change
    Card.qml        ← the low-poly card everything is drawn on
    Background.qml  ← the wallpaper layer
    Audio.qml       ← default-sink volume/mute  (singleton)
    Sys.qml         ← cpu + ram from /proc       (singleton)
    shell.qml       ← entry point
    MothMood.qml    ← what the bar's moth is doing (singleton); moth.js has the rule and the art
    bar/            ← Bar, Workspaces, Clock, BarMeter, Moth
    menus/          ← Launcher, SettingsPanel, ColorPanel (tools/palette.py)
    LoginCard.qml   ← the login card; Lock.qml (PAM) and greeter.qml (greetd) drive it
  hypr/             ← hyprland.lua, colors.lua (GENERATED, both modes), hypridle.conf
  yazi/             ← yazi.toml; theme-{light,dark}.toml, syntax-*.tmTheme (GENERATED)
  kitty/            ← kitty.conf, colors-{light,dark}.conf, tints-{light,dark}/ (GENERATED)
  mako/             ← config-{light,dark} (GENERATED from templates/mako.config)
  cozy-archive/     ← settings.json defaults (GENERATED; installed once)
```

Every app ships both its day and night colors. At runtime, `apply.py` reads
`~/.config/cozy-archive/settings.json` and switches links
(`kitty/colors.conf`, `mako/config`), writes `hypr/settings.lua`, draws the
wallpaper if it isn't cached, and reloads what's running. The settings menu
runs it on every change; Hyprland runs it at login. `make install` and
`make colors` first copy `mode` from `tokens.toml` into `settings.json`, so the
versioned file decides day or night; the menu's toggle lasts until the next install.
(The color picker saves through `install.sh --colors-only` too, but keeps the
menu's day/night.)

## Power

- **Suspend** works out of the box. hypridle locks the screen first.
- **Left alone**, the screen dims at 9 minutes (laptop backlights), locks at
  10, turns off at 11, and the machine suspends at 30. A playing video or a
  call holds all of it off (`configs/hypr/hypridle.conf`).
- **Hibernate** needs swap at least as big as your RAM, which a default Arch
  install doesn't have. Until there is, Settings shows Hibernate dimmed
  and says why. To set it up (a 16 GB machine shown; match your RAM):

  ```sh
  sudo mkswap -U clear --size 16G --file /swapfile   # Btrfs: btrfs filesystem mkswapfile
  sudo swapon /swapfile
  echo '/swapfile none swap defaults 0 0' | sudo tee -a /etc/fstab
  ```

  On UEFI with mkinitcpio's `systemd` hook (Arch's default now), that's all:
  systemd finds the swap to resume from by itself. With the older `udev` hook
  you also need the `resume` hook and a `resume=` kernel parameter (ArchWiki:
  Power management/Suspend and hibernate). Then this should say `"yes"`:
  `busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager CanHibernate`.
- **Bluetooth turns off cleanly before any sleep** and back on after, if it
  was on (`make system` installs `cozy-bluetooth-sleep.service`). Some hearing
  aids and headsets glitch when the computer sleeps with their link up, since
  the radio just stops. Powering the adapter off first makes BlueZ disconnect
  each device properly, as turning Bluetooth off by hand does.

## Login

The lock screen and the boot greeter are one card (`LoginCard.qml`):

- **Lock**: SUPER+L (SUPER+Shift+L with the QWERTY layout), `loginctl lock-session`, 10 minutes idle, or sleep
  (hypridle). PAM checks the password (`quickshell/pam/password.conf`). If
  Quickshell dies while locked, the screen stays covered; unlock from a TTY
  with `loginctl unlock-session`.
- **Greeter**: `make greeter` (sudo) installs the shell to
  `/usr/share/cozy-archive/quickshell`, a bare Hyprland for greetd, and
  `/etc/greetd/config.toml` (backing up the old one). It offers your user and
  starts `start-hyprland`. It also enables greetd, so every boot opens on the
  card instead of a TTY login (Ctrl+Alt+F2 still reaches a TTY; `sudo
  systemctl disable greetd` undoes it). Re-run `make greeter` after changing
  tokens or the card.

## Laptop keyboard

`make keyboard` (sudo, and part of `setup.sh`) runs [kanata](https://github.com/jtroo/kanata)
on the laptop's built-in keyboard from boot (`configs/kanata/laptop.kbd`, as `cozy-kanata.service`):

| Key | Does |
|---|---|
| every letter | Dvorak, so the built-in keyboard behaves like a firmware-Dvorak one |
| Caps, tapped | Esc |
| Caps, held | Ctrl, except Caps + `d h t n` = arrows (vim's h j k l positions) and Caps + `-` = `:` |
| Right Alt | Super (tapped alone, it opens search); Space stays a plain key |

Keep the keyboard setting on `dvorak-native`: kanata already types Dvorak, so Hyprland must not
remap again, and an external QMK/ZMK Dvorak keyboard keeps working beside it. Only the built-in
keyboard is grabbed, and a machine without one skips the step. The Caps Lock light stays off,
since Caps Lock is never sent. If kanata stops, the keyboard is plain QWERTY again; hold Left
Ctrl + Space + Esc to stop it on purpose.

**To change a color, edit `tokens.toml`, then `make` (and `make colors` to
deploy).** Quickshell, Hyprland,
kitty and mako all derive from it; no hex codes are hardcoded anywhere else.
Generated files are committed, so `./install.sh` works on a fresh clone, and
`make check` fails if they've drifted from the tokens.

## The brand beyond the desktop

The same `tokens.toml` also describes Z. Dawood's personal brand on the web and in
editors. `make` writes these next to the desktop configs, `make check` holds them to the
same rules (current with the tokens, and WCAG contrast for the web sheet, the editor UI
and every code color), and the same tokens always give the same bytes.

| Output | What |
|---|---|
| `web/brand.css` | Custom properties for day and night (colors, the bevel's eight faces, the desk as an inlined PNG, structure, type) + the hand-written `templates/web/components.css` |
| `web/theme.js` | The day/night switch (`templates/web/theme.js`) |
| `web/glyphs/leaf.svg` | The low-poly leaf, shaded from `[glyph]` ramps |
| `web/Brand.elm` | The web palette for both modes and the leaf, for Elm sites |
| `editors/zed/cozy-archive.json` | Zed theme family: Cozy Archive Day / Night |
| `editors/vscode/` | VS Code theme extension: Cozy Archive Day / Night |

What is computed rather than listed, so every output gets the same answer:
- **The bevel**: each face is lit by how directly it faces the top-left light (Lambert's
  cosine, as in `Card.qml`), mixed in OKLab between `lit` and `ruleShade`.
- **The desk**: `tools/wallpaper.py` at `[structure] desk_seed` and `desk_size`, shown at `desk_scale`.
- **The leaf**: each face has a light value; a value halfway between two ramp steps becomes a
  2×2 dither of both, like the wallpaper.

Who reads them, in place: `site/` (its build copies `web/` into `dist/`, and `elm.json` lists
`../web`) and `skills/` (the agenda renderer inlines `web/brand.css`).

```sh
make site     # build zdawood.dev and serve it at http://localhost:8000
make skills   # link skills/* into ~/.claude/skills (SKILLS=… to change)
make zed      # → ~/.config/zed/themes (ZED_THEMES=… to change; make install does this if Zed is installed)
make vscode   # → ~/.vscode/extensions/… (VSCODE_EXT=… to change)
```

Hand-written, and read only through generated variables: `templates/web/components.css`
(the sheet, chips, ledger, fold-outs) and `templates/web/theme.js`.

## Dependencies

Hyprland (≥0.57, which reads only the Lua config), Quickshell (>0.3.0),
kitty, mako, Python 3.11+ (stdlib only: wallpaper and settings). On Arch, all
from the official repos (`setup.sh` installs them all): `sudo pacman -S hyprland quickshell kitty mako python yazi file hypridle greetd`,
plus `ripgrep xdg-utils pipewire-pulse` for file search and live captions.
yazi is bound to `SUPER+E`. `make fonts`
fetches the brand's fonts (JetBrains Mono, Newsreader, Kalam, Archivo).

## Install

On Arch (real hardware or a VM), from a clone, as your normal user:

```sh
git clone <this repo> ~/cozy-archive && cd ~/cozy-archive
./setup.sh                  # --no-captions / --no-greeter to skip either
```

`setup.sh` installs the packages, then runs `make install`, `make system`,
`make captions` and `make greeter`, so
the next boot opens on the login card. It installs from the clone and the color
picker edits the clone's `tokens.toml`, so keep the clone where it is. After a
`git pull`, `make install` is usually enough.

Both are safe to re-run. Each install backs up the config folders it replaces,
keeping the oldest backup (your config from before Cozy Archive) and the three
newest. The caption model and sherpa-onnx are pinned in `install.sh`, so they
change only when the repo does, and an interrupted download is cleaned up. The
one setting a re-run resets is day/night, which goes back to `tokens.toml`'s
`mode` (see Day / night).

Without `setup.sh`, the pieces are:

```sh
./install.sh
```

Backs up any existing `~/.config/{hypr,quickshell,kitty,mako}` to `*.bak-<timestamp>`
before copying. If Departure Mono is in `~/.local/share/fonts`, it's copied into
the Quickshell config; otherwise the installer prints how to fetch it. Then log
into Hyprland.

## Tokens and checks

```sh
make           # regenerate configs/ from tokens.toml
make check     # generated files are current + WCAG contrast of every text color
make preview   # truecolor sample of the terminal palette on its own background
make hooks     # once per clone: run `make check` before every commit
make colors    # make + redeploy just the color files, reload running apps
make install   # make + full ./install.sh
```

Contrast rules live in `tools/contrast.py` as data (`fg on bg ≥ ratio, why`),
checked against the terminal colors and both role sets. Tweak colors freely;
the check only says whether the result is still readable.

## Day / night

Set `mode = "dark"` (or `"light"`) at the top of `tokens.toml`, then:

```sh
make colors    # regenerate + redeploy only the color files, reload running apps
```

Quickshell, Hyprland, kitty and mako all switch together. `make colors` touches
only generated files, so it never backs anything up or overwrites hand edits to
your installed configs. `make check` verifies both modes regardless of which one
is active.

## Status

See [ROADMAP.md](ROADMAP.md) for what's built and what a daily driver still needs.

## License

GPL-3.0 — see [LICENSE](LICENSE).
