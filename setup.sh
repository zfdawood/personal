#!/usr/bin/env bash
# Set up Cozy Archive on Arch, on real hardware or in a VM. Run it from a clone,
# as your normal user (not root), after a base install:
#   git clone <this repo> ~/cozy-archive && cd ~/cozy-archive && ./setup.sh
#   ./setup.sh --no-captions     skip the speech model (~650 MB, ~1 GB RAM when on)
#   ./setup.sh --no-greeter      keep the TTY login instead of the login card at boot
# It installs from this clone and remembers where the clone is (the color picker
# edits its tokens.toml), so keep it where it is. Safe to re-run. After a `git
# pull`, `make install` is usually enough; re-run this when it adds packages.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
captions=1 greeter=1
for arg in "$@"; do
    case "$arg" in
        --no-captions) captions=0 ;;
        --no-greeter)  greeter=0 ;;
        *) echo "unknown option: $arg (see the top of setup.sh)" >&2; exit 2 ;;
    esac
done
c() { printf '\033[38;2;201;123;61m::\033[0m %s\n' "$*"; }

if ((EUID == 0)); then
    echo "Run setup.sh as your normal user; it asks for sudo when it needs it." >&2
    exit 1
fi
command -v pacman >/dev/null || { echo "setup.sh is for Arch (pacman not found)." >&2; exit 1; }

# ── 1. Packages (Quickshell is in [extra] now; no AUR build needed) ───────
# chromium is for calls: Teams has no Linux app, and its web app and Zoom's
# share the screen through xdg-desktop-portal-hyprland.
c "Updating + installing packages (needs sudo)…"
sudo pacman -Syu --needed --noconfirm \
    hyprland quickshell kitty mako python yazi file hypridle greetd \
    git jq socat make curl bzip2 \
    qt6-base qt6-declarative qt6-svg qt6-wayland \
    ttf-jetbrains-mono noto-fonts \
    pipewire wireplumber pipewire-pulse \
    ripgrep xdg-utils htop \
    networkmanager bluez bluez-utils polkit hyprpolkitagent \
    xdg-desktop-portal-hyprland xdg-desktop-portal-gtk \
    wl-clipboard grim slurp libnotify playerctl \
    chromium firefox zed \
    gnome-keyring \
    upower brightnessctl \
    adw-gtk-theme qt6ct adwaita-cursors dconf

# ── 2. The desktop ────────────────────────────────────────────────────────
# Configs, the brand's fonts, the editor themes for editors it finds.
c "Installing the desktop from $REPO"
make -C "$REPO" install

# ── 3. System services ────────────────────────────────────────────────────
# Bluetooth off cleanly before sleep (hearing aids), BlueZ, NetworkManager.
c "Installing system services"
make -C "$REPO" system

# ── 3b. Laptop keyboard ──────────────────────────────────────────────────
# kanata on the built-in keyboard (skipped on a desktop): Dvorak, Caps =
# Esc/Ctrl, Right Alt = Super, from boot so the login card gets it too.
c "Setting up the laptop keyboard"
make -C "$REPO" keyboard

# ── 4. Live captions ──────────────────────────────────────────────────────
if ((captions)); then
    c "Installing live captions"
    make -C "$REPO" captions
fi

# ── 5. Login card at boot ─────────────────────────────────────────────────
# Installs the greeter and enables greetd: the next boot opens on the login card.
if ((greeter)); then
    c "Installing the boot greeter"
    make -C "$REPO" greeter
fi

cat <<EOF

  ┌─ next ────────────────────────────────────────────────┐
$( if ((greeter)); then
    echo "  │  Reboot to log in on the card, or start it now:        │"
  else
    echo "  │  Start the desktop from this TTY:                      │"
  fi )
  │      start-hyprland                                    │
  │  SUPER+Return = kitty      tap SUPER = search          │
  │  SUPER+comma = settings    SUPER+Q = close window      │
  │  SUPER+E = files (yazi)    SUPER+L = lock              │
  │  SUPER+C = live captions   SUPER+SHIFT+C = source      │
  │  SUPER+period = day/night  SUPER+M = power, W = Wi-Fi  │
  │  Print / SUPER+S = screenshot (SHIFT: whole monitor)   │
  └────────────────────────────────────────────────────────┘
EOF
