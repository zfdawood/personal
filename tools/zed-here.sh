#!/usr/bin/env bash
# SUPER+Z: open Zed. With a kitty window focused, open it on the folder that
# window's shell is in; with anything else focused, just open Zed.
# Bound in hyprland.lua.
set -uo pipefail

dir=""
read -r class pid < <(hyprctl activewindow -j | jq -r '"\(.class) \(.pid)"')

if [[ $class == kitty ]]; then
    # Each kitty window is its own process (no single_instance). Its children
    # are the shell plus `kitten` helpers that sit in $HOME, so skip those and
    # read the shell's working directory from /proc.
    for child in $(pgrep -P "$pid"); do
        [[ $(cat "/proc/$child/comm" 2>/dev/null) == kitten ]] && continue
        dir="$(readlink "/proc/$child/cwd")"
    done
fi

# Arch's zed package installs the binary as `zeditor`.
exec zeditor ${dir:+"$dir"}
