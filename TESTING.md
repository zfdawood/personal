# Before trusting the vim keys and the tiling switch

Written on a work machine with no Hyprland, Quickshell, Lua or Qt tools, so
none of this has run yet. What *was* checked there: the Lua parses
(`luaparser`), the generated keymaps are valid JSON, `install.sh` passes
`bash -n`, and `apply.py` was run against a scratch `$HOME` (it links the
right keymap, leaves a hand-written one alone, and writes `layout` to
`hypr/settings.lua`). Do this in the VM first, then on the real machine.

## 0. Build

- [ ] `make check` passes. On the work machine it fails on `web/brand.css`
      even on a clean checkout (the embedded desk PNG comes out different
      there, probably zlib). If it fails here too, it's that, not these changes.
- [ ] `make install`, log into Hyprland, and see that nothing errors:
      `hyprctl configerrors` is empty and `quickshell` logs no QML errors
      (run `quickshell` from a terminal to see them).

## 1. Hyprland binds (the guessed ones first)

Each of these came from the 0.57 wiki without a live session to try it on.
Try them in dwindle, with two or three kitty windows open.

- [ ] SUPER+CTRL+dir puts the window into a group (`window.move({ into_group = "left" })`:
      it may want `"l"` instead of `"left"`)
- [ ] SUPER+U takes it out again; SUPER+`[` `]` flips between a group's tabs
- [ ] SUPER+arrows resize, and holding one keeps resizing (`{ repeating = true }`,
      `resize({ x, y, relative = true })`)
- [ ] SUPER+SHIFT+`[` `]` cycles focus both ways (`cycle_next({ next = false })`)
- [ ] With two screens: SUPER+A / SUPER+O (QWERTY: A / S) focus the left / right
      screen, and with SHIFT move the window there (`monitor = "l"` / `"r"`)
- [ ] SUPER+F maximizes and keeps the bar; SUPER+SHIFT+F is real fullscreen
- [ ] SUPER+SHIFT+dir moves windows, SUPER+dir focuses (these worked before)
- [ ] SUPER+CTRL+R reloads Hyprland

## 2. Keyboard setting (SUPER+comma → Keyboard)

- [ ] Dvorak keyboard: SUPER+D H T N move focus; nothing is remapped twice
- [ ] Dvorak (software): typing comes out Dvorak, and SUPER+D H T N still work
- [ ] QWERTY: SUPER+H J K L
- [ ] In the settings menu the same letters move around like the arrows,
      and the hint at the bottom names the right four
- [ ] In the launcher, CTRL + down/up letter moves the selection (Dvorak
      CTRL+H/T, QWERTY CTRL+J/K) and doesn't eat a character from the search

## 3. Tiling switch in the bar

- [ ] The thumbnail and name show up to the right of the workspaces and fit
      the bar
- [ ] Click opens the menu one gap below the bar, its thumbnails lined up under
      the bar's. If it lands somewhere odd, the `anchor.*` lines in
      `bar/Tiling.qml` are the place to look
- [ ] Clicking a layout switches to it and closes the menu
- [ ] Clicking anywhere else closes it; clicking the switch again closes it
      (HyprlandFocusGrab)
- [ ] Up/down (arrows or the direction letters), Enter, Esc work in the menu
      (only if the menu gets keyboard focus; mouse is fine if it doesn't)
- [ ] The description text isn't cut off (`elide`); if it is, widen
      `implicitWidth` in `Tiling.qml`
- [ ] SUPER+Tab / SUPER+SHIFT+Tab step through the layouts and the bar follows
- [ ] Each layout really tiles: dwindle, master, scrolling, monocle. If one
      of them is not a valid `general.layout` value, Hyprland will say so
- [ ] Per layout: SUPER+X flips (dwindle `togglesplit`, master `orientationnext`),
      SUPER+SHIFT+Return promotes (dwindle `movetoroot`, master `swapwithmaster
      master`, scrolling `promote`), and in monocle SUPER+SHIFT+`[` `]` flips
      through the windows
- [ ] The layout survives logging out and back in (it's in settings.json)

## 4. Editors

The link only appears if the editor's config folder exists, so open each
editor once before `make install` (or run `python3 ~/.local/share/cozy-archive/apply.py` after).

- [ ] `~/.config/zed/keymap.json` and `~/.config/Code/User/keybindings.json` are
      links into `~/.local/share/cozy-archive/keymaps/`, and switching the
      keyboard in settings repoints them
- [ ] An existing keymap file you wrote is left alone (back it up first anyway)
- [ ] Zed: ALT+dir focus panes, ALT+SHIFT+dir moves a tab (making a split),
      ALT+CTRL+dir splits, ALT+`[` `]` tabs, ALT+F zoom, ALT+Q close
- [ ] Zed: ALT keys still reach the shell in the terminal (alt-d, alt-f)
- [ ] Zed: Tab still accepts edit predictions (ALT+`[` `]` and ALT+J/K/L no longer do)
- [ ] VS Code: the same keys, plus ALT+X flips the group layout
- [ ] VS Code: ALT+F / ALT+Q / ALT+X do the binding, not open a menu-bar menu
      (if they open a menu, turn off `window.enableMenuBarMnemonics`)
- [ ] With vim mode on in either editor, nothing above gets in its way

## 5. Smaller things

- [ ] `make colors` works again (it was copying from `configs/configs/…`) and
      also deploys `hypr/keys.lua` and `quickshell/Keys.qml`
- [ ] Nothing else lost a key: SUPER+Return, Q, E, V, Space, comma, 1–5, M
