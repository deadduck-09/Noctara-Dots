---
title: Niri
aliases:
  - Niri Config
tags:
  - noctara
  - compositor
  - niri
---
# Niri

Niri is the signature edition: a scrolling, column-based compositor configured to be a complete daily desktop around Noctalia. The configuration is split into focused KDL modules under `configs/niri/modules/`, two helpers combat-fitted for Focus Mode, and a generated color include.

## Structure

`configs/niri/config.kdl` is almost entirely includes. Ordering matters for things like window rules and layers; the core modules come first, then behavior, then:

```kdl
include "bin/focus.kdl"
include "noctalia.kdl"
```

| File                       | What it controls                                                                                                                                                                                                                 |
| -------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `config.kdl`               | Module includes, then `bin/focus.kdl` and `noctalia.kdl`                                                                                                                                                                         |
| `modules/input.kdl`        | Keyboard map (system default), numlock, touchpad tap/DWT/natural scroll, mouse, warp-to-focus, focus-follows-mouse, hot corners off                                                                                              |
| `modules/monitors.kdl`     | `eDP-1` at `1366x768@60.004`, scale 1, normal transform, origin `0x0`                                                                                                                                                            |
| `modules/env.kdl`          | `QT_QPA_PLATFORMTHEME=qt6ct`, Bibata-Original-Classic cursor (24px), skip hotkey overlay at startup, `prefer-no-csd`, screenshot path pattern, XDG activation compatibility, lid-close → `noctalia msg session lock-and-suspend` |
| `modules/autostarts.kdl`   | Noctalia, polkit agent, D-Bus/systemd env, `mpd-mpris`, Focus Mode reset, `xwayland-satellite`, `apps.sh`, `tiling.sh`, Quickshell wallclock                                                                                     |
| `modules/animations.kdl`   | Springs for workspace/window movement, 200/175 ms ease-out-quad open/close, overview/notification timing, slowdown 1.0                                                                                                           |
| `modules/decorations.kdl`  | Blur (2 passes, offset 3.0, noise 0.03), recent-windows (Alt+Tab) highlight and preview sizing                                                                                                                                   |
| `modules/layer-rules.kdl`  | Noctalia backdrop layer placement, Noctalia surface layer effects, blurred window switcher                                                                                                                                       |
| `modules/layout.kdl`       | Gaps 6, always center single column, preset column widths 0.5 / 0.66667 / 1.0, default 0.5, border on width 2, focus ring off, soft shadow                                                                                       |
| `modules/keybinds.kdl`     | Full keymap. See [Keybindings](5-reference/1_keybindings)                                                                                                                                                                        |
| `modules/window-rules.kdl` | Rounded-corner geometry 0 with clip, window opacity 0.975, WezTerm workaround, full blur for windows, Firefox PiP floating, commented password-manager capture block, Helium xray blur, Noctalia settings floating 850×700       |
| `bin/focus.kdl`            | The active Focus Mode include. Normally just `// Focus Mode Inactive`; replaced when Focus Mode turns on                                                                                                                         |
| `bin/focus-rules.kdl`      | The strict Focus Mode ruleset (animations/blur/shadow off, narrower gaps, opacity 1.0)                                                                                                                                           |
| `noctalia.kdl`             | Generated border/focus/tab/insert-hint/recent-window colors from Noctalia (green palette snapshot)                                                                                                                               |

> [!NOTE] **Blur requires a recent Niri**
> 
> `modules/decorations.kdl` uses the `blur { … }` node and notes that blur was introduced in Niri 26.04. On older builds, either upgrade or comment out the blur block; otherwise Niri will complain about an unknown node on startup.

## Layout and feel

Niri behaves as a horizontal strip of columns. The shipped layout:

- Gaps of 6 pixels around and between windows.
- One column is always centered, and a single column is always centered rather than left-aligned.
- `Super+R` / `Super+Shift+R` cycle preset column widths (0.5, 0.66667, 1.0).
- `Super+F` maximizes the focused column, `Super+Shift+F` makes the window fullscreen, `Super+Ctrl+F` expands to available width.
- Borders are on (`width 2`), the focus ring is off, and shadows have softness 30 / spread 5 / y-offset 5.
- Blur on windows is live (not xray) by default; Helium uses xray blur and opens unmaximized so the tiling helper can decide its width.

Window opacity is set to `0.975` with square geometry (`geometry-corner-radius 0`, clipped). Noctalia's layer rules keep bar/panels crisp and blur the window switcher. The `noctalia-backdrop*` namespace is placed within the backdrop so Noctalia's overview wallpaper feature can work when enabled.

## Startup sequence

`modules/autostarts.kdl` spawns, in order:

1. `noctalia`
2. `/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1`
3. `dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP`
4. `systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP`
5. `mpd-mpris`
6. `~/.config/niri/bin/toggle-focus.sh --reset`: clears any Focus Mode state left behind from the previous session
7. `xwayland-satellite`: XWayland support without running Xwayland inside Niri
8. `~/.config/niri/bin/apps.sh`
9. `~/.config/niri/bin/tiling.sh`
10. Quickshell wallclock via `sh -c 'PATH=$HOME/.local/bin:$PATH exec qs -p $HOME/.config/quickshell/wallclock'`

> [!WARNING] **Three tiling listeners start at once**
> 
> `apps.sh` is a compact copy of the tiling helper concatenated with itself: its second `#!/usr/bin/env bash` line lands mid-file as a comment, and a second copy of the loop runs after the first `done`. Together with `tiling.sh`, that means three `niri msg --json event-stream` listeners react to every window event and may all call `set-window-width` with the same values. It works, but it is redundant. Keep `tiling.sh` and remove the `apps.sh` line from `modules/autostarts.kdl` if you want a quieter process list. See Windows open at the wrong width in Troubleshooting.

## Single-window tiling helper

Both scripts use `niri msg --json event-stream` plus `jq` to watch window open/change/close events. Per workspace, they count non-floating windows:

- When the count becomes **1**, that window is set to 100% width.
- When the count changes from **1 to 2**, both windows are set to 50% width.
- Beyond two windows, normal Niri preset widths take over.

The intent is a pragmatic one-window-fullscreen feel without giving up Niri's column layout for the second window. They only handle visible tiling state via workspace IDs and ignore floating windows.

## Focus Mode

`Super+Alt+F` runs `~/.config/niri/bin/toggle-focus.sh`, which swaps `bin/focus.kdl` for `bin/focus-rules.kdl` and coordinates `/etc/hosts`, Noctalia state, wallpaper, and kitty opacity. It is documented separately in [Niri Focus Mode](2-desktop/4_niri/niri-focus-mode.md) because it touches more moving parts than any other Niri feature.

## Keybinding highlights

Niri-specific behaviors worth knowing:

| Keybind                                     | Action                                                                           |
| ------------------------------------------- | -------------------------------------------------------------------------------- |
| `Alt+H/J/K/L`                               | Focus columns/windows                                                            |
| `Alt+Shift+H/J/K/L` or `Super+Shift+Arrows` | Move columns/windows                                                             |
| `Super+Shift+M`                             | Open the manga reader panel (`deadduck-09/manga:reader`)                         |
| `Super+Shift+N`                             | Open the Novel reader (`gigi/novel:reader`)                                      |
| `Super+Period`                              | Open the bundled Gifi picker                                                     |
| `Super+Comma`                               | Open `noctara-walls` instead of Noctalia's built-in wallpaper panel              |
| `Super+Shift+Comma`                         | Open the mpvpaper video wallpaper picker                                         |
| `Super+Alt+N`                               | Run the Noctalia layout preset menu                                              |
| `Super+Alt+K`                               | Run `keyclack-menu`                                                              |
| `Super+Shift+Slash`                         | Open Niri's hotkey overlay (`skip-at-startup` keeps it from popping up on login) |

## First-boot adjustments

- **Monitor:** edit `modules/monitors.kdl`.
- **Cursor:** `Bibata-Original-Classic` must be installed; otherwise you get the traditional "did a font fallback just happen?" look.
- **Helium:** if you do not use Helium, change the browser spawn in `modules/keybinds.kdl` and remove its window rule.
- **Focus Mode sudo:** `toggle-focus.sh` calls `sudo apply-hosts.sh`; you need sudo rights or a working polkit prompt. See Focus Mode permissions.

## Related notes

- [Niri Focus Mode](2-desktop/4_niri/niri-focus-mode.md)

---

| ← Previous                         |                                  Next → |
| :--------------------------------- | --------------------------------------: |
| [**Umbriel**](2-desktop/5_umbriel) | [**Hyprland**](2-desktop/2_hyprland.md) |

---