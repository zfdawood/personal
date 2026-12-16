#!/usr/bin/env bash
# SUPER+Return: a kitty window on the paper tint ([terminal_tint] in
# tokens.toml) that the fewest open kitty windows have, so terminals side by
# side are told apart by their paper. Ties go to the earlier tint in
# ~/.config/kitty/tints, so a lone terminal gets the first, plain one.
# Bound in hyprland.lua; installed to ~/.local/share/cozy-archive by install.sh.
#
# The tint travels as COZY_TINT in kitty's environment: colors.conf includes
# tints-<mode>/${COZY_TINT}.conf, and kitty expands it again on every reload,
# so a day/night switch keeps each window's tint. A shell inside the window
# inherits it too: `echo $COZY_TINT` says which paper you're on.
set -uo pipefail

conf="${XDG_CONFIG_HOME:-$HOME/.config}/kitty"
names=()
[[ -r $conf/tints ]] && mapfile -t names < <(grep -v '^#' "$conf/tints")

# Each kitty window is its own process (no single_instance), and its
# environment is fixed at exec, so /proc/<pid>/environ says which tint it has.
# A kitty started without one (yazi, or one opened before this script) shows
# the plain paper, so it counts as the first tint.
declare -A used=()
for pid in $(pgrep -x kitty); do
    tint=$(tr '\0' '\n' < "/proc/$pid/environ" 2>/dev/null | sed -n 's/^COZY_TINT=//p')
    tint=${tint:-${names[0]:-}}
    [[ -n $tint ]] && used[$tint]=$(( ${used[$tint]:-0} + 1 ))
done

pick="" best=-1
for name in "${names[@]}"; do
    count=${used[$name]:-0}
    if (( best < 0 || count < best )); then
        best=$count pick=$name
    fi
done

# No tint list (an old install): plain kitty, same as before.
[[ -n $pick ]] && export COZY_TINT="$pick"
exec kitty "$@"
