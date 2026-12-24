# Roadmap

What a CLI-first daily driver needs from the desktop, and where Cozy Archive
stands. Not a full DE: the bar should tell you what you'd otherwise have to
open a terminal to find out, keys should do what laptop keys do, and the
session should lock, sleep, and shut down properly. A CLI tool is a perfectly
good answer wherever one is listed.

`[x]` done · `[~]` partial · `[ ]` not started

> **Not yet verified in a live session:** the Quickshell/Hyprland changes since
> the first build (token-driven `Tokens.qml`, per-monitor workspaces, CPU
> fix). Boot the VM before building on them.

## Tier 1: before daily-driving it

Things whose absence you'd notice on day one.

### Session & power
- [~] **Lock screen**: Quickshell's login card (Lock.qml, PAM) on SUPER+L.
      Tested offscreen against stubs; not yet in a live session
- [~] **Idle handling**: `hypridle` dims at 9 minutes (laptops), locks at 10
      and before sleep, turns screens off at 11, suspends at 30.
      Not yet tried in a live session
- [~] **Power menu**: the Session and Power rows of the settings menu (SUPER+M
      opens it there): lock, log out, suspend, hibernate when swap allows,
      restart, shut down.
      Not yet tried in a live session
- [~] **Bluetooth before sleep**: cozy-bluetooth-sleep.service powers the
      adapter off before suspend/hibernate, back on after (hearing aids
      glitch otherwise). Logic tested against a stub; not yet on hardware
- [~] **Polkit agent**: `hyprpolkitagent`, started with the session;
      without one, GUI password prompts (mounting, `pkexec`, some installers)
      silently fail. Not yet tried in a live session
- [~] **Portals**: `xdg-desktop-portal-hyprland` + `-gtk` for screen sharing
      and file pickers (browser video calls need this). Installed by setup.sh;
      screen sharing not yet tried in a live session

### Bar: status at a glance
- [x] Workspaces (numbered squares, per-monitor active)
- [x] Clock
- [x] CPU / RAM meters
- [x] Volume meter (display only)
- [~] **Battery**: `bat` / `chg` meter (Power.qml, UPower), warning color at
      15%, a notification at 10%; hidden on machines without one.
      Not yet tried in a live session
- [~] **Network**: `wifi` with signal / `eth` / `offline` meter (Net.qml,
      Quickshell.Networking); warning color when NetworkManager's
      connectivity check says the internet isn't reachable (only if that
      check is on; Arch ships it off). Click for the Wi-Fi rows.
      Not yet tried in a live session
- [x] **Status dot**: it's a moth (bar/Moth.qml). Frets at a low battery or no
      network, naps when idle, flutters when the cpu is busy. Failed systemd
      units don't worry it yet

### Keys that should just work
- [~] **Volume keys**: `XF86Audio{Raise,Lower}Volume`, `XF86AudioMute`,
      `XF86AudioMicMute` → `wpctl`, working on the lock screen too.
      Not yet tried in a live session
- [ ] **Brightness keys**: `brightnessctl` (laptop)
- [~] **Media keys**: play/pause/next/previous → `playerctl`.
      Not yet tried in a live session
- [~] **Screenshots**: `tools/screenshot.sh` (`grim` + `slurp` + `wl-copy`):
      Print / SUPER+S for a region, SHIFT+Print / SUPER+SHIFT+S for the
      monitor, saved to ~/Pictures/Screenshots and copied. Tested against
      stubs; not yet in a live session
- [x] **Clipboard**: `wl-clipboard` installed by setup.sh, so CLI tools can
      copy/paste on Wayland (`wl-copy` / `wl-paste`)

### Theming gaps you'll hit immediately
- [~] **GTK / Qt apps**: tools/gui.py renders libadwaita named colors
      (gtk.css, for GTK 4 and adw-gtk3) and a qt6ct palette from the editor
      tokens; apply.py switches them with day/night and sets fonts through
      gsettings and qt6ct.conf. Colors only: GTK's rounded corners stay.
      Not yet tried in a live session
- [~] **Cursor theme**: Adwaita at 24 for Hyprland (`XCURSOR_*`,
      `HYPRCURSOR_SIZE`) and GTK (gsettings). Not yet tried in a live session
- [x] **Launcher**: Quickshell, on the same low-poly cards (SUPER+Space)
- [~] **Search**: files and folders (live, ripgrep) in the launcher, and tap SUPER to open it.
      Not yet tried in a live session
- [~] **Live captions**: CaptionStrip.qml + tools/captions.py (SUPER+C).
      The recognizer is tested on the host; the strip not yet in a live session

## Tier 2: soon after

Rough edges that become annoying within a week.

- [ ] **OSD popups** for volume / brightness changes (Quickshell)
- [ ] **Do-not-disturb** toggle: `makoctl mode -t do-not-disturb` on a key,
      shown in the bar
- [ ] **Notification history**: `makoctl history` / restore-last on a key;
      a full notification-center panel is optional
- [ ] **Runtime day/night toggle**: a key (or sunset timer) that flips mode
      without editing `tokens.toml`
- [ ] **Night light**: `hyprsunset`; pairs naturally with night mode
- [ ] **Monitor config**: real `monitor=` lines + workspace-to-monitor rules
      (currently `preferred,auto`)
- [ ] **Bar interactions**: scroll on the volume meter to adjust, click to mute
- [ ] **System tray**: `Quickshell.Services.SystemTray`, for apps that live
      there (chat clients, Steam, VPNs)
- [x] **File manager**: yazi in kitty on `SUPER+E`, themed from the editor
      tokens (GTK file pickers are still the "GTK / Qt apps" item)
- [x] **Palette editing**: Settings → Colors writes tokens.toml, checked live
- [ ] **Caption model choice**, for weaker machines: Nemotron 0.6B needs
      ~1 GB RAM and ran at 0.17× real time on 2 threads of a Ryzen 5 3600, so a
      CPU much slower than that falls behind. Offer the two smaller streaming
      models measured alongside it (fast-conformer 480ms int8: 22.7%
      conversational WER, 0.07×; Kroko 2025-08-06: 20.3%, 0.03×; Nemotron
      17.6%) as a setting read by `make captions` and captions.py. CPU-only
      throughout, so no GPU of any brand is needed.
- [ ] **Departure Mono**: fetch automatically in `install.sh` instead of
      printing instructions

## Tier 3: optional

- [ ] Calendar popup on clock click
- [ ] Now-playing (MPRIS) in the bar
- [~] Wi-Fi and Bluetooth management: the settings menu's last two sections
      (SUPER+W opens it there).
      Not yet tried in a live session; a bar status for either is still to do
- [ ] Clipboard history (`cliphist`)
- [ ] Screen recording (`wf-recorder`)
- [ ] Color picker (`hyprpicker`), handy for palette work
- [ ] Removable-media automount (`udiskie`)
- [x] Wallpaper: generated (`tools/wallpaper.py`), reroll from settings
- [~] Display manager: greetd + the login card (`make greeter`); not yet
      booted in the VM
- [ ] Keyboard-layout indicator (only matters with multiple layouts)
- [ ] Colorblind-safe role set in `tokens.toml` (components already ask for
      `warning` / `good`, not specific hues)
- [ ] **Canvas mode, after [driftwm](https://github.com/malbiruk/driftwm)**:
      windows at native size on an endless 2D canvas, the screen a camera
      that pans (with momentum) and zooms over it, the background moving
      with it. driftwm is its own Smithay compositor, not a Hyprland layout,
      so this means a second session to pick at the greeter, not a toggle.
      Carries over as is: kitty, mako, yazi, hypridle and the lock card (via
      logind). Needs work: the bar's workspaces read Hyprland's IPC (hide them
      or show a canvas position from `driftwm msg`); keybinds go into
      driftwm's config.toml; the wallpaper could be its tiled canvas
      background, keeping the 4× pixel grid. Try a nested driftwm in the VM
      first

## Done

- [x] Hyprland: square, 2px amber borders, no blur/shadow, crisp animations,
      vim-position focus (QWERTY / Dvorak / firmware-Dvorak switch in hyprland.lua) + arrows, workspaces 1–5
- [x] Quickshell bar: workspaces, clock, CPU/RAM/volume meters, status dot
- [x] kitty, mako themed
- [x] Design tokens: `tokens.toml` → Quickshell, Hyprland, kitty, mako
- [x] Day / night palettes with one switch (`mode`) + `make colors`
- [x] WCAG contrast checks on every text color, both modes, as a pre-commit hook
- [x] Installer with backups, symlink-safe; colors-only redeploy
