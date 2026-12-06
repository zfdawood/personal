#!/usr/bin/env bash
# Screenshots for Cozy Archive: saved to ~/Pictures/Screenshots and copied to
# the clipboard, so you can paste one straight away or find it later.
#   screenshot.sh region   drag out a rectangle (Esc cancels, saving nothing)
#   screenshot.sh screen   the whole monitor the focused window is on
# Bound to Print / SHIFT+Print and SUPER+S / SUPER+SHIFT+S in hyprland.lua.
set -euo pipefail

dir="${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots"
# Sortable, so the folder lists oldest to newest; milliseconds keep two shots
# taken in the same second apart.
file="$dir/$(date +%Y-%m-%d_%H-%M-%S.%3N).png"
mkdir -p "$dir"

case "${1:-region}" in
    region)
        # slurp exits non-zero when you press Esc: that's a cancel, not an error.
        geometry="$(slurp -d)" || exit 0
        grim -g "$geometry" "$file"
        ;;
    screen)
        output="$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name')"
        grim -o "$output" "$file"
        ;;
    *)
        echo "usage: screenshot.sh region|screen" >&2
        exit 2
        ;;
esac

wl-copy --type image/png < "$file"
notify-send --app-name=screenshot "Screenshot copied" "Saved as ${file/#$HOME/\~}" || true
