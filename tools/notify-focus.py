#!/usr/bin/env python3
"""SUPER+G: go to the app behind the topmost notification, as if you'd
clicked it: a Claude Code toast lands on its kitty window, a Slack toast from
Firefox on the Slack tab. Bound in hyprland.lua.

The topmost toast is the first one `makoctl list` gives (mako lists them in
display order, newest first). Then:

- It has a "default" action (kitty, Firefox, most apps): invoke it, which is
  what a click does. mako tells the app over D-Bus (ActionInvoked) and closes
  the toast. The app does its part: Firefox fires the page's notification
  click, whose default is to switch to that tab; kitty picks its window. Then
  the app asks Hyprland to activate the window (xdg-activation). kitty may
  take focus when it asks (the kitty-focus-on-activate rule); any other app's
  request only marks the window urgent.
  So we watch Hyprland's event socket (socket2) for WAIT seconds and focus,
  in order of trust: the window marked urgent; or, if the app focused itself,
  nothing more; or the one window of that app whose title changed (switching
  tabs retitles a Firefox window, so this finds the right one of several
  even if Firefox never asks).
- No default action, or none of that happened: focus the window whose class
  matches the toast's desktop entry or app name (the one used most recently
  if there are several), and dismiss the toast if it's still up.

No toast, or no window to go to: nothing happens. Each run's events and
choice go to $XDG_RUNTIME_DIR/notify-focus.log (overwritten; tmpfs).
"""
import json
import os
import socket
import subprocess
import time

WAIT = 0.8  # seconds to watch for the app's response before falling back

log_lines = []


def log(msg):
    log_lines.append(f"{time.monotonic():.3f} {msg}")


def run(*cmd):
    return subprocess.run(cmd, capture_output=True, text=True).stdout


def focus(address, why):
    log(f"focus {address} ({why})")
    run("hyprctl", "dispatch", f'hl.dsp.focus({{ window = "address:{address}" }})')


def app_names(note):
    return {n.lower() for n in (note.get("desktop_entry"), note.get("app_name")) if n}


def app_windows(note):
    """The toast's app's windows, most recently focused first."""
    names = app_names(note)
    windows = [w for w in json.loads(run("hyprctl", "-j", "clients") or "[]")
               if w["class"].lower() in names]
    return sorted(windows, key=lambda w: w["focusHistoryID"])


def events():
    """Hyprland's event socket (socket2): one 'name>>data' line per event.
    Connected before we act, because it doesn't replay what you missed."""
    path = os.path.join(os.environ["XDG_RUNTIME_DIR"], "hypr",
                        os.environ["HYPRLAND_INSTANCE_SIGNATURE"], ".socket2.sock")
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.connect(path)
    return s


def watch(sock, note, windows):
    """After invoking: (address, why) of the window to focus, ("", why) if
    the app already focused itself, or None if it gave no sign."""
    names = app_names(note)
    ours = {w["address"] for w in windows}
    retitled = []
    deadline = time.monotonic() + WAIT
    buf = b""
    while (left := deadline - time.monotonic()) > 0:
        sock.settimeout(left)
        try:
            chunk = sock.recv(4096)
        except socket.timeout:
            break
        if not chunk:
            break
        buf += chunk
        *lines, buf = buf.split(b"\n")
        for line in lines:
            name, _, data = line.decode(errors="replace").partition(">>")
            log(f"event {name}>>{data[:80]}")
            # socket2 gives addresses as bare hex; hyprctl wants 0x.
            if name == "urgent":
                return "0x" + data, "urgent"
            if name == "activewindow" and data.partition(",")[0].lower() in names:
                return "", "focused itself"
            if name == "windowtitlev2":
                addr = "0x" + data.partition(",")[0]
                if addr in ours and addr not in retitled:
                    retitled.append(addr)
    # Several retitled (kitty windows' titles tick on their own) is no sign.
    if len(retitled) == 1:
        return retitled[0], "retitled"
    return None


def main():
    notes = json.loads(run("makoctl", "list", "-j") or "[]")
    if not notes:
        log("no toast")
        return
    note = notes[0]
    log(f"toast {note['id']} app={note.get('app_name')} entry={note.get('desktop_entry')} "
        f"actions={list(note.get('actions', {}))} summary={note.get('summary')!r}")
    windows = app_windows(note)

    if "default" in note.get("actions", {}):
        with events() as sock:
            run("makoctl", "invoke", "-n", str(note["id"]))
            got = watch(sock, note, windows)
        if got:
            addr, why = got
            if addr:
                focus(addr, why)
            else:
                log(why)
            return
        log("no sign from the app")
    run("makoctl", "dismiss", "-n", str(note["id"]))   # a no-op if invoke closed it

    if windows:
        focus(windows[0]["address"], "most recent of its class")
    else:
        log("no window for it")


if __name__ == "__main__":
    try:
        main()
    finally:
        path = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "notify-focus.log")
        with open(path, "w") as f:
            f.write("\n".join(log_lines) + "\n")
