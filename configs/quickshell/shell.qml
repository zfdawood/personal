//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic

import Quickshell
import "bar" as Bar
import "menus" as Overlay

// Entry point. Everything visual lives in components that read the Theme
// singleton, so the whole desktop restyles from one file.
//   Background   the desk wallpaper (one per screen)
//   Bar          the top bar (one per screen)
//   Launcher     SUPER+Space
//   SettingsPanel SUPER+comma, or click the clock: settings, power, Wi-Fi,
//                Bluetooth (SUPER+M opens it at power, SUPER+W at Wi-Fi)
//   ColorPanel   Settings → Colors: edits tokens.toml (tools/palette.py)
//   Lock         SUPER+L, idle, before sleep (the login card, on PAM)
//   CaptionStrip SUPER+C: live captions (Captions.qml runs tools/captions.py)
//   (greeter.qml is a second entry point: the same card at boot, on greetd)
Scope {
    id: root
    Background {}
    Bar.Bar {}
    Overlay.Launcher {}
    Overlay.SettingsPanel {}
    Overlay.ColorPanel {}
    Lock {}
    CaptionStrip {}
}
