#!/usr/bin/env bash
# Warm Terminal / Cozy Archive — installer
# Copies configs into ~/.config, backing up anything already there, and the
# runtime scripts (apply.py, wallpaper.py) into ~/.local/share/cozy-archive.
#   ./install.sh                full install (backs up existing config dirs)
#   ./install.sh --fonts        fetch the brand's fonts (also part of a full install)
#   ./install.sh --system       system services (sudo): Bluetooth off cleanly before
#                               sleep, BlueZ, and NetworkManager if nothing else
#                               manages the network
#   ./install.sh --keyboard     the laptop's built-in keyboard (sudo): kanata, from
#                               boot; skipped on a machine without one
#   ./install.sh --swap         a 32 GiB swapfile behind zram, and hibernation into
#                               it (sudo; rebuilds the boot image; SWAP_GIB=n to resize)
#   ./install.sh --captions     live captions: a Python venv with sherpa-onnx and
#                               the speech model (~650 MB download, ~1 GB of RAM
#                               while captions are on); not part of a full install
#   ./install.sh --colors-only  redeploy just the generated color files after
#                               editing tokens.toml (no backups: these files are
#                               never hand-edited)
# Your settings (~/.config/cozy-archive/settings.json: keyboard, clock,
# wallpaper seed) are never overwritten; change them from SUPER+comma. `mode`
# is the exception: every install sets it from tokens.toml (see sync_mode).
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$REPO/configs"
DEST="${XDG_CONFIG_HOME:-$HOME/.config}"
SHARE="${XDG_DATA_HOME:-$HOME/.local/share}/cozy-archive"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/cozy-archive"
STAMP="$(date +%Y%m%d-%H%M%S)"

say() { printf '\033[38;2;201;123;61m::\033[0m %s\n' "$*"; }

# The runtime scripts and the tokens the wallpaper is painted from.
install_share() {
    mkdir -p "$SHARE"
    cp "$REPO/tools/apply.py" "$REPO/tools/wallpaper.py" "$REPO/tools/tokens.py" "$REPO/tools/captions.py" "$REPO/tools/screenshot.sh" "$REPO/tools/zed-here.sh" "$REPO/tools/kitty-tinted.sh" "$REPO/tools/notify-focus.py" "$REPO/tokens.toml" "$SHARE/"
    # Where tokens.toml lives, for the settings menu's color picker, which edits
    # it in place (tools/palette.py) rather than a copy.
    printf '%s\n' "$REPO" > "$SHARE/repo"
}

# GTK apps' colors (tools/gui.py). Not a whole-folder install like the others:
# gtk-3.0 and gtk-4.0 also hold things that aren't ours (file-chooser
# bookmarks, settings.ini), so only the color files go in, and apply.py links
# gtk.css to the current mode's. A gtk.css of your own is moved aside, once.
install_gtk() {
    local v
    mkdir -p "$DEST/gtk-4.0" "$DEST/gtk-3.0"
    cp "$SRC"/gtk-4.0/colors-*.css "$DEST/gtk-4.0/"
    for v in gtk-3.0 gtk-4.0; do
        if [[ -e "$DEST/$v/gtk.css" && ! -L "$DEST/$v/gtk.css" ]]; then
            say "Backing up your $DEST/$v/gtk.css -> gtk.css.bak-$STAMP"
            mv "$DEST/$v/gtk.css" "$DEST/$v/gtk.css.bak-$STAMP"
        fi
    done
}

# tokens.toml's `mode` wins on every install: copy it into settings.json so the
# desktop follows the versioned file. The settings menu still flips day/night
# live; the next install puts it back to what tokens.toml says. The other
# settings (keyboard, clock, wallpaper seed) belong to the menu and are kept.
sync_mode() {
    local settings="$DEST/cozy-archive/settings.json"
    [[ -f "$settings" ]] || return 0
    python3 - "$REPO" "$settings" <<'PY'
import json, sys
from pathlib import Path
repo, settings = Path(sys.argv[1]), Path(sys.argv[2])
sys.path.insert(0, str(repo / "tools"))
import tokens
mode = tokens.parse((repo / "tokens.toml").read_text()).mode
s = json.loads(settings.read_text())
if s.get("mode") != mode:
    s["mode"] = mode
    settings.write_text(json.dumps(s, indent=2) + "\n")
    print(f"\033[38;2;201;123;61m::\033[0m Mode set to {mode} (from tokens.toml)")
PY
}

# Link the day/night files for the current settings, draw the wallpaper, and
# (inside a running session) reload kitty, mako and Hyprland. Quickshell
# reloads on its own.
apply_settings() {
    if command -v python3 >/dev/null 2>&1; then
        if pgrep -x Hyprland >/dev/null 2>&1; then python3 "$SHARE/apply.py"
        else python3 "$SHARE/apply.py" --startup; fi
    else
        say "python3 not found: install it (sudo pacman -S python) for the wallpaper and settings menu."
    fi
}

# The brand's faces (tokens.toml [type]), from Google Fonts' GitHub, into
# ~/.local/share/fonts/cozy-archive. Families fontconfig already has are skipped.
install_fonts() {
    local dir="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/cozy-archive"
    local base="https://raw.githubusercontent.com/google/fonts/main/ofl"
    local -A files=(
        ["JetBrains Mono"]="jetbrainsmono/JetBrainsMono%5Bwght%5D.ttf jetbrainsmono/JetBrainsMono-Italic%5Bwght%5D.ttf"
        ["Newsreader"]="newsreader/Newsreader%5Bopsz,wght%5D.ttf newsreader/Newsreader-Italic%5Bopsz,wght%5D.ttf"
        ["Kalam"]="kalam/Kalam-Regular.ttf kalam/Kalam-Bold.ttf"
        ["Archivo"]="archivo/Archivo%5Bwdth,wght%5D.ttf"
    )
    local family f name fetched=0
    for family in "${!files[@]}"; do
        if fc-list : family | grep -qiF "$family"; then continue; fi
        mkdir -p "$dir"
        for f in ${files[$family]}; do
            name="${f##*/}"; name="${name//%5B/[}"; name="${name//%5D/]}"
            if curl -fsSL -o "$dir/$name.tmp" "$base/$f"; then
                mv "$dir/$name.tmp" "$dir/$name"
            else
                rm -f "$dir/$name.tmp"; say "Couldn't fetch $family ($f): offline? Re-run 'make fonts' later."
                continue 2
            fi
        done
        say "Installed $family"; fetched=1
    done
    if ((fetched)); then fc-cache -f "$dir" >/dev/null; fi
}

# The boot greeter (configs/quickshell/greeter.qml): the lock screen's login
# card, shown by greetd before anyone is logged in. Needs sudo, because the
# greeter runs as greetd's `greeter` user and can't read your home:
#   /usr/share/cozy-archive/quickshell/   the shell (greeter.qml + the shared cards),
#                                         greeter.json (you, start-hyprland) and its desk
#   /usr/local/share/fonts/cozy-archive/  the brand's fonts
#   /etc/greetd/cozy-archive.lua          a bare Hyprland that runs the greeter
#   /etc/greetd/config.toml               points greetd at it (the old one is kept as .bak-<stamp>)
#   /etc/pam.d/greetd                     greetd's login stack + gnome-keyring, so logging in
#                                         unlocks the keyring (the old one is kept in /etc/greetd)
# Re-run after changing tokens or the cards. It also enables greetd, so every
# boot lands on the login card instead of a TTY login. If the greeter ever
# fails to come up, Ctrl+Alt+F2 still gives a TTY; `sudo systemctl disable
# greetd` goes back to the plain login.
install_greeter() {
    local sys_share=/usr/share/cozy-archive sys_fonts=/usr/local/share/fonts/cozy-archive
    local stage; stage="$(mktemp -d)"
    trap 'rm -rf "$stage"' RETURN
    if ! command -v greetd >/dev/null 2>&1; then
        say "greetd isn't installed: sudo pacman -S greetd, then run 'make greeter' again."
        return 1
    fi

    # Who to offer, what to start, the desk, and the greeter's Hyprland, all
    # from tokens.toml and your settings.json (mode, keyboard, wallpaper seed).
    cp -r "$SRC/quickshell" "$stage/quickshell"
    python3 - "$REPO" "$DEST/cozy-archive/settings.json" "$stage" "$USER" <<'PY'
import json, sys
from pathlib import Path
repo, settings, stage, user = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3]), sys.argv[4]
sys.path.insert(0, str(repo / "tools"))
import tokens, wallpaper
t = tokens.load(repo / "tokens.toml")
try:
    s = json.loads(settings.read_text())
except (OSError, ValueError):
    s = {}
seed = int(s.get("wallpaperSeed", 1))
variant = "dvorak" if s.get("keyboard") == "dvorak" else ""    # dvorak-native: the keyboard does it
desk = t.roles[t.mode]["desk"][1:].lower()

qs = stage / "quickshell"
(qs / "greeter.json").write_text(json.dumps({"user": user, "session": "start-hyprland"}, indent=2) + "\n")
# 960×540 at 4× covers a 4K screen; smaller screens show its top-left.
(qs / "greeter-wallpaper.png").write_bytes(wallpaper.draw(t.mode, seed, 960, 540, repo / "tokens.toml"))
(stage / "cozy-archive.lua").write_text(f'''-- Written by `make greeter` (install.sh --greeter); re-run it, don't edit here.
-- A bare Hyprland for greetd's greeter user: it shows the Cozy Archive login
-- card (greeter.qml) and exits once greetd has the session, which starts it.
hl.on("hyprland.start", function()
    hl.exec_cmd("quickshell -p /usr/share/cozy-archive/quickshell/greeter.qml; pkill -u \\"$(id -u)\\" -x Hyprland")
end)
hl.config({{
    animations = {{ enabled = false }},
    misc  = {{ disable_hyprland_logo = true, disable_splash_rendering = true, background_color = 0xff{desk} }},
    input = {{ kb_layout = "us", kb_variant = "{variant}" }},
}})
''')
PY
    cat > "$stage/config.toml" <<'EOF'
# Written by cozy-archive's `make greeter`.
[terminal]
vt = 1

[default_session]
# Through start-hyprland (Hyprland's launcher and crash watchdog), which newer
# Hyprland expects and warns without; arguments after -- go to Hyprland.
command = "start-hyprland -- --config /etc/greetd/cozy-archive.lua"
user = "greeter"
EOF
    # greetd's own PAM stack (as the greetd package ships it) plus
    # gnome-keyring: the auth line keeps the password you log in with, the
    # session line starts the keyring and unlocks it with that password, so
    # apps (Zed's sign-in, …) can keep secrets without a second prompt. Both
    # `optional`: if the module is missing or fails, login still goes through.
    # Arch wiki, GNOME/Keyring § "Using a display manager".
    cat > "$stage/pam-greetd" <<'EOF'
#%PAM-1.0
# Written by cozy-archive's `make greeter` (install.sh --greeter).

auth       required     pam_securetty.so
auth       requisite    pam_nologin.so
auth       include      system-local-login
auth       optional     pam_gnome_keyring.so
account    include      system-local-login
session    include      system-local-login
session    optional     pam_gnome_keyring.so auto_start
EOF

    say "Installing the greeter (sudo)…"
    sudo install -d "$sys_share" /etc/greetd
    sudo rm -rf "$sys_share/quickshell"
    sudo cp -r "$stage/quickshell" "$sys_share/quickshell"
    sudo chmod -R a+rX "$sys_share"
    sudo install -m 644 "$stage/cozy-archive.lua" /etc/greetd/cozy-archive.lua
    if [[ -f /etc/greetd/config.toml ]] && ! sudo cmp -s "$stage/config.toml" /etc/greetd/config.toml; then
        sudo cp /etc/greetd/config.toml "/etc/greetd/config.toml.bak-$STAMP"
        say "Kept the old /etc/greetd/config.toml as config.toml.bak-$STAMP"
    fi
    sudo install -m 644 "$stage/config.toml" /etc/greetd/config.toml
    if [[ -f /etc/pam.d/greetd ]] && ! sudo cmp -s "$stage/pam-greetd" /etc/pam.d/greetd; then
        sudo cp /etc/pam.d/greetd "/etc/greetd/pam.d-greetd.bak-$STAMP"
        say "Kept the old /etc/pam.d/greetd as /etc/greetd/pam.d-greetd.bak-$STAMP"
    fi
    sudo install -m 644 "$stage/pam-greetd" /etc/pam.d/greetd

    local user_fonts="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/cozy-archive"
    if [[ -d "$user_fonts" ]]; then
        sudo install -d "$sys_fonts"
        sudo cp "$user_fonts"/* "$sys_fonts/"
        sudo chmod -R a+rX "$sys_fonts"
        sudo fc-cache -f "$sys_fonts" >/dev/null
    else
        say "No brand fonts in $user_fonts yet: run 'make fonts', then 'make greeter' again."
    fi

    # greetd takes tty1 (its unit conflicts with getty@tty1) from the next boot.
    if sudo systemctl enable greetd; then
        say "Greeter installed and enabled: the next boot opens on the login card."
    else
        say "Greeter installed, but enabling greetd failed. Is another display manager"
        printf '   enabled? (systemctl status display-manager) Then: sudo systemctl enable greetd\n'
    fi
    printf '   preview it now, inside the desktop: quickshell -p %s/quickshell/greeter.qml\n' "$sys_share"
    printf '   if it ever fails to start: Ctrl+Alt+F2 for a TTY, then sudo systemctl disable greetd\n'
}

# Live captions (tools/captions.py, SUPER+C): a venv with sherpa-onnx, and the
# model, in ~/.local/share/cozy-archive/captions. Kept out of a full install for
# its size. Re-running skips what's already there. The model is NVIDIA's
# Nemotron streaming 0.6B, int8 (see captions.py for why this one).
# Both pinned, so a re-run changes captions only when the repo does. Changing
# CAPTIONS_MODEL makes the next run replace the installed model (model/.name
# records which one it is); the sherpa-onnx pin is the version benchmarked.
CAPTIONS_MODEL=sherpa-onnx-nemotron-speech-streaming-en-0.6b-int8-2026-01-14
CAPTIONS_SHERPA=2.0.3
install_captions() {
    local dir="$SHARE/captions"
    install_share
    mkdir -p "$dir"
    if ! command -v pw-record >/dev/null 2>&1; then
        say "pw-record not found: sudo pacman -S pipewire (captions record through it)."
    fi
    if [[ ! -x "$dir/venv/bin/python" ]]; then
        say "Making a Python venv for captions"
        python3 -m venv "$dir/venv"
    fi
    say "Installing sherpa-onnx $CAPTIONS_SHERPA"
    "$dir/venv/bin/pip" install --quiet "sherpa-onnx==$CAPTIONS_SHERPA" numpy
    # Partial downloads from an interrupted run (this run cleans up its own).
    rm -rf "$dir"/.model-*
    local have; have="$(cat "$dir/model/.name" 2>/dev/null || true)"
    if [[ "$have" != "$CAPTIONS_MODEL" || ! -f "$dir/model/tokens.txt" ]]; then
        if [[ -n "$have" ]]; then say "Replacing the speech model ($have → $CAPTIONS_MODEL, ~650 MB)"
        else say "Downloading the speech model (~650 MB)"; fi
        # Global, not local: the EXIT trap runs after this function has returned.
        CAPTIONS_TMP="$(mktemp -d "$dir/.model-XXXXXX")"
        trap 'rm -rf "${CAPTIONS_TMP:-}"' EXIT
        curl -fL --progress-bar \
            "https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/$CAPTIONS_MODEL.tar.bz2" \
            | tar xj -C "$CAPTIONS_TMP"
        printf '%s\n' "$CAPTIONS_MODEL" > "$CAPTIONS_TMP/$CAPTIONS_MODEL/.name"
        rm -rf "$dir/model"
        mv "$CAPTIONS_TMP/$CAPTIONS_MODEL" "$dir/model"
    fi
    say "Captions installed. SUPER+C turns them on; SUPER+SHIFT+C picks computer / room / both."
}

# System services, for the Connections panel and the power menu (needs sudo):
#   cozy-bluetooth-sleep   Bluetooth off cleanly before suspend/hibernate, back
#                          on after (hearing aids glitch if the link just stops)
#   bluetooth              BlueZ, which Quickshell.Bluetooth talks to
#   NetworkManager         what Quickshell.Networking talks to; enabled only if
#                          no other network service is, because swapping it in
#                          mid-setup could drop the connection setup is using
install_system() {
    say "Installing the Bluetooth sleep hook (sudo)…"
    sudo install -D -m 755 "$SRC/system/cozy-bluetooth-sleep" /usr/local/libexec/cozy-bluetooth-sleep
    sudo install -D -m 644 "$SRC/system/cozy-bluetooth-sleep.service" /etc/systemd/system/cozy-bluetooth-sleep.service
    sudo systemctl daemon-reload
    sudo systemctl enable cozy-bluetooth-sleep.service

    if systemctl list-unit-files bluetooth.service >/dev/null 2>&1; then
        sudo systemctl enable --now bluetooth.service
    else
        say "BlueZ isn't installed: sudo pacman -S bluez bluez-utils, then make system again."
    fi

    local other="" u
    for u in systemd-networkd iwd dhcpcd netctl connman; do
        systemctl is-enabled --quiet "$u.service" 2>/dev/null && other="$u"
    done
    if systemctl is-enabled --quiet NetworkManager.service 2>/dev/null; then
        :
    elif [[ -n "$other" ]]; then
        say "The network is managed by $other, so NetworkManager stays off and the"
        printf '   Connections panel shows no Wi-Fi. To switch (from a TTY, not over SSH):\n'
        printf '   sudo systemctl disable --now %s && sudo systemctl enable --now NetworkManager\n' "$other"
    elif systemctl list-unit-files NetworkManager.service >/dev/null 2>&1; then
        sudo systemctl enable --now NetworkManager.service
    else
        say "NetworkManager isn't installed: sudo pacman -S networkmanager, then make system again."
    fi
    say "System services installed."
}

# The laptop's built-in keyboard (configs/kanata/laptop.kbd, needs sudo): Dvorak,
# Caps as Esc/Ctrl with arrows, Right Alt as Super. kanata isn't in Arch's
# repos, so the release is pinned and checked against its sha256 (from the
# release's sha256sums); bump both together. It's the build without the `cmd`
# action, so the config can't run commands. Machines without a built-in PS/2
# keyboard (a desktop) skip all of this: an external keyboard is never touched.
KANATA_VERSION=1.12.0
KANATA_SHA256=0bedd91567c5d7c54679061baadc37e4f83fb71750003999bc1d11f2c9754f36
KANATA_DEV=/dev/input/by-path/platform-i8042-serio-0-event-kbd
install_keyboard() {
    if [[ ! -e "$KANATA_DEV" ]]; then
        say "No built-in laptop keyboard ($KANATA_DEV): nothing to remap, skipped."
        return 0
    fi
    if [[ "$(/usr/local/bin/kanata --version 2>/dev/null)" != *"$KANATA_VERSION"* ]]; then
        say "Downloading kanata $KANATA_VERSION"
        # Global, not local: the EXIT trap runs after this function has returned.
        KANATA_TMP="$(mktemp -d)"
        trap 'rm -rf "${KANATA_TMP:-}"' EXIT
        curl -fsSL -o "$KANATA_TMP/kanata.zip" \
            "https://github.com/jtroo/kanata/releases/download/v$KANATA_VERSION/linux-binaries-x64.zip"
        if ! echo "$KANATA_SHA256  $KANATA_TMP/kanata.zip" | sha256sum -c --quiet -; then
            say "The kanata download doesn't match its pinned sha256: not installed." >&2
            return 1
        fi
        python3 -I -m zipfile -e "$KANATA_TMP/kanata.zip" "$KANATA_TMP/x"
        sudo install -m 755 "$KANATA_TMP/x/kanata_linux_x64" /usr/local/bin/kanata
    fi
    # A config kanata rejects would leave the keyboard plain QWERTY: stop here instead.
    /usr/local/bin/kanata --check --cfg "$SRC/kanata/laptop.kbd" >/dev/null

    say "Installing the laptop keyboard service (sudo)…"
    getent group uinput >/dev/null || sudo groupadd --system uinput
    sudo install -D -m 644 "$SRC/system/99-cozy-uinput.rules" /etc/udev/rules.d/99-cozy-uinput.rules
    echo uinput | sudo tee /etc/modules-load.d/cozy-uinput.conf >/dev/null
    sudo modprobe uinput
    sudo udevadm control --reload-rules
    sudo udevadm trigger --name-match=uinput
    sudo install -D -m 644 "$SRC/kanata/laptop.kbd" /etc/cozy-archive/laptop.kbd
    sudo install -D -m 644 "$SRC/system/cozy-kanata.service" /etc/systemd/system/cozy-kanata.service
    sudo systemctl daemon-reload
    sudo systemctl enable cozy-kanata.service
    sudo systemctl restart cozy-kanata.service
    say "Laptop keyboard on: Dvorak, Caps = Esc/Ctrl (+ d h t n arrows, - colon), Right Alt = Super."
    printf '   Keep the keyboard setting (SUPER+comma) on "dvorak-native": kanata already types Dvorak.\n'
    printf '   If it misbehaves: hold Left Ctrl+Space+Esc, or sudo systemctl disable --now cozy-kanata\n'
}

# Disk swap and hibernation (needs sudo). The zram swap (zram-generator, 4 GiB,
# priority 100) stays first; this adds a swapfile on the root disk at the
# default lower priority, so it only fills once zram is full. It's also where
# `systemctl hibernate` writes the RAM image, which is why it's sized at or
# above RAM (32 GiB for the laptop's 30). Resuming needs the kernel to find the
# image before any filesystem is mounted, so the command line names the
# partition (resume=UUID=) and the file's first physical block on it
# (resume_offset=, in 4 KiB pages; equal to ext4 blocks here). Recreating or
# moving the swapfile changes that offset: rerun this after doing either.
# ext4 only: btrfs needs a nocow subvolume and a different offset tool.
SWAP_FILE=/swapfile
SWAP_GIB="${SWAP_GIB:-32}"
install_swap() {
    if [[ "$(findmnt -no FSTYPE -T /)" != ext4 ]]; then
        say "The root filesystem isn't ext4: swapfile not set up (see the comment above install_swap)." >&2
        return 1
    fi
    if [[ "$(stat -fc %S /)" != "$(getconf PAGESIZE)" ]]; then
        say "Filesystem block size isn't the page size, so resume_offset would need converting: stopped." >&2
        return 1
    fi

    if [[ -e "$SWAP_FILE" ]]; then
        local have
        have=$(( $(stat -c %s "$SWAP_FILE") / 1024**3 ))
        if (( have != SWAP_GIB )); then
            say "$SWAP_FILE already exists at $have GiB, not $SWAP_GIB. To resize it:" >&2
            printf '   sudo swapoff %s && sudo rm %s, then make swap again.\n' "$SWAP_FILE" "$SWAP_FILE" >&2
            return 1
        fi
        say "$SWAP_FILE already exists ($have GiB): keeping it."
    else
        local free_gib
        free_gib=$(( $(df --output=avail -B1 / | tail -1) / 1024**3 ))
        if (( free_gib < SWAP_GIB + 20 )); then
            say "Only $free_gib GiB free on /: not taking $SWAP_GIB for swap." >&2
            return 1
        fi
        say "Creating a $SWAP_GIB GiB swapfile at $SWAP_FILE (sudo)…"
        # mkswap --file allocates the blocks (no holes, which swap can't use) and sets mode 600.
        sudo mkswap --file "$SWAP_FILE" --size "${SWAP_GIB}G"
    fi
    swapon --show=NAME --noheadings | grep -qx "$SWAP_FILE" || sudo swapon "$SWAP_FILE"
    if ! grep -qE "^[[:space:]]*$SWAP_FILE[[:space:]]" /etc/fstab; then
        sudo cp /etc/fstab "/etc/fstab.bak-$STAMP"
        printf '%s none swap defaults 0 0\n' "$SWAP_FILE" | sudo tee -a /etc/fstab >/dev/null
        say "Added $SWAP_FILE to /etc/fstab (old copy: /etc/fstab.bak-$STAMP)."
    fi

    # Hibernation: point the kernel at the swapfile, then rebuild the UKI, which
    # carries both /etc/kernel/cmdline and the initramfs.
    local uuid offset
    uuid="$(findmnt -no UUID -T "$SWAP_FILE")"
    offset="$(sudo filefrag -v "$SWAP_FILE" | awk '$1 == "0:" { sub(/\.\.$/, "", $4); print $4 }')"
    if [[ -z "$uuid" || ! "$offset" =~ ^[0-9]+$ ]]; then
        say "Couldn't read the swapfile's partition UUID or offset: swap is on, hibernation not set up." >&2
        return 1
    fi
    local want="resume=UUID=$uuid resume_offset=$offset"
    if [[ " $(cat /etc/kernel/cmdline) " != *" $want "* ]]; then
        sudo cp /etc/kernel/cmdline "/etc/kernel/cmdline.bak-$STAMP"
        # Drop any older resume= / resume_offset=, then append the current pair.
        sudo sed -i -E 's/(^| )resume(_offset)?=[^ ]*//g; s/$/ '"$want"'/' /etc/kernel/cmdline
        say "Kernel command line now: $(cat /etc/kernel/cmdline)"
    fi
    sudo install -D -m 644 "$SRC/system/cozy-resume.conf" /etc/mkinitcpio.conf.d/cozy-resume.conf
    say "Rebuilding the boot image (mkinitcpio -P). Don't close this terminal until it finishes."
    sudo mkinitcpio -P
    say "Swap: $(swapon --show=NAME,SIZE,PRIO --noheadings | tr -s ' ' | paste -sd ';')"
    printf '   Hibernate works after a reboot: then Hibernate in the power menu (SUPER+comma) lights up.\n'
    printf '   Check: grep -o "resume[^ ]*" /proc/cmdline   and   busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager CanHibernate\n'
}

if [[ "${1:-}" == "--swap" ]]; then
    install_swap
    exit $?
fi

if [[ "${1:-}" == "--system" ]]; then
    install_system
    exit $?
fi

if [[ "${1:-}" == "--keyboard" ]]; then
    install_keyboard
    exit $?
fi

if [[ "${1:-}" == "--captions" ]]; then
    install_captions
    exit $?
fi

if [[ "${1:-}" == "--fonts" ]]; then
    install_fonts
    exit 0
fi

if [[ "${1:-}" == "--greeter" ]]; then
    install_greeter
    exit $?
fi

if [[ "${1:-}" == "--colors-only" ]]; then
    # Apps added since the last full install get their directory here.
    [[ -d "$DEST/hypr" && ! -d "$DEST/yazi" ]] && cp -r "$SRC/yazi" "$DEST/yazi" && say "Installed yazi"
    [[ -d "$DEST/hypr" && ! -d "$DEST/qt6ct" ]] && cp -r "$SRC/qt6ct" "$DEST/qt6ct" && say "Installed qt6ct"
    [[ -d "$DEST/hypr" ]] && install_gtk
    # gen.py --list is relative to the repo: configs/… is the desktop (deployed
    # here); web/ and editors/ are read in place or copied by `make zed`/`vscode`.
    while IFS= read -r path; do
        [[ "$path" == configs/* ]] || continue
        rel="${path#configs/}"
        [[ "$rel" == cozy-archive/* ]] && continue      # settings: never overwrite
        # The app's own folder must exist (a full install made it); folders
        # inside it (kitty/tints-light/) are made here as the tokens add them.
        if [[ ! -d "$DEST/${rel%%/*}" ]]; then
            say "No $DEST/${rel%%/*} — run a full ./install.sh first." >&2
            exit 1
        fi
        mkdir -p "$DEST/$(dirname "$rel")"
        cp "$SRC/$rel" "$DEST/$rel"
        say "Updated $rel"
    done < <(python3 "$REPO/tools/gen.py" --list)
    install_share
    rm -rf "$CACHE/wallpapers"        # repaint with the new colors
    # The color picker saves through here, and keeps the menu's day/night.
    [[ -n "${COZY_KEEP_MODE:-}" ]] || sync_mode
    apply_settings
    say "Colors applied."
    exit 0
fi

# ── Dependency check (informational — won't abort) ──────────────────────────
say "Checking dependencies…"
deps=(Hyprland kitty mako python3 hypridle)
missing=()
for d in "${deps[@]}"; do
    command -v "$d" >/dev/null 2>&1 || missing+=("$d")
done
# Quickshell ships as `quickshell` and/or `qs` depending on the package.
command -v quickshell >/dev/null 2>&1 || command -v qs >/dev/null 2>&1 || missing+=(quickshell)
if ((${#missing[@]})); then
    printf '   missing: %s\n' "${missing[*]}"
    printf '   Arch: sudo pacman -S hyprland quickshell kitty mako python hypridle\n'
fi

# ── Deploy each config dir, with backup ─────────────────────────────────────
# Every install backs up what it replaces, so re-runs would pile up backups.
# Keep the oldest of each (what was there before Cozy Archive, if anything)
# and the newest KEEP_BACKUPS; the ones in between are removed. Only names
# this script makes (<dir>.bak-YYYYMMDD-HHMMSS) are ever touched.
KEEP_BACKUPS=3
prune_backups() {
    local target="$1" b
    local -a all=()
    # The glob expands in name order, which for these stamps is time order.
    for b in "$target".bak-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]; do
        [[ -e "$b" || -L "$b" ]] && all+=("$b")
    done
    local drop=$(( ${#all[@]} - KEEP_BACKUPS - 1 ))
    (( drop > 0 )) || return 0
    for b in "${all[@]:1:drop}"; do rm -rf -- "$b"; done   # a symlink: just the link
    say "Removed $drop old backups of $target (kept the first and the newest $KEEP_BACKUPS)"
}

for dir in hypr quickshell kitty mako yazi qt6ct; do
    target="$DEST/$dir"
    # Symlinks (e.g. stow-managed dotfiles) are moved aside too, not deleted.
    if [[ -e "$target" || -L "$target" ]]; then
        say "Backing up existing $target -> $target.bak-$STAMP"
        mv "$target" "$target.bak-$STAMP"
        prune_backups "$target"
    fi
    mkdir -p "$DEST"
    say "Installing $dir"
    cp -r "$SRC/$dir" "$target"
done

install_gtk

# ── Settings: created once, then yours ──────────────────────────────────────
if [[ ! -f "$DEST/cozy-archive/settings.json" ]]; then
    mkdir -p "$DEST/cozy-archive"
    cp "$SRC/cozy-archive/settings.json" "$DEST/cozy-archive/settings.json"
    say "Created $DEST/cozy-archive/settings.json (change it from SUPER+comma)"
fi
install_share
sync_mode

install_fonts

apply_settings
say "Done. Log into Hyprland (or run 'start-hyprland' from a TTY) to see it."
