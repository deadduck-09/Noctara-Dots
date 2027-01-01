---
title: Keybindings
aliases:
  - Keybinds
  - Shortcuts
tags:
  - noctara
  - reference
---
# Keybindings

One desktop language, four dialects. The tables below collect the bindings from all four compositors so you can see where they agree and where muscle memory will betray you.

Conventions used here:

- **Super** is the Windows/Command key. Umbriel calls it `Mod`; its keybind file uses `Mod+…`, which defaults to Super.
- `Ctrl` and `Alt` mean exactly that.
- "—" means the binding does not exist in that edition.
- Screenshots write to `~/Pictures/Screenshots` on all four (Hyprland via `HYPRSHOT_DIR`, the others in their config).
- Hardware/media/brightness keys work while the screen is locked on all four.

> [!tip] In-a-hurry version
> `Super+T` terminal, `Super+B` browser, `Super+D` control center, `Alt+Space` launcher, `Super+Q` close, `Super+Tab` overview (except Hyprland, where it is unbound), `Super+L` lock, `Super+Comma` wallpapers, `Super+Period` emoji/Gifi, `Super+V` clipboard, `Super+Escape` session, `Ctrl+Alt+Delete` quit.

## Noctalia and shell

| Action                 | Niri                                             | Hyprland                              | MangoWM                                  | Umbriel                                        |
| ---------------------- | ------------------------------------------------ | ------------------------------------- | ---------------------------------------- | ---------------------------------------------- |
| Lock screen            | `Super+L`                                        | `Super+L`                             | `Super+L`                                | `Mod+L`                                        |
| Wallpaper picker       | `Super+Comma` → `noctara-walls`                  | `Super+Comma` → `noctara-walls`       | `Super+Comma` → Noctalia wallpaper panel | `Mod+Comma` → `noctara-walls`                  |
| Gifi / emoji picker    | `Super+Period` → `local/gifi:search`             | `Super+Period` → `local/gifi:search`  | `Super+Period` → launcher with `/emo `   | `Mod+Period` → `local/gifi:search`             |
| Clipboard history      | `Super+V`                                        | `Super+V`                             | `Super+V`                                | `Mod+V`                                        |
| Control center         | `Super+D`                                        | `Super+D`                             | `Super+D`                                | `Mod+D`                                        |
| Notifications          | `Super+N`                                        | `Super+N`                             | `Super+N`                                | `Mod+N`                                        |
| Session menu           | `Super+Escape`                                   | `Super+Escape`                        | `Super+Escape`                           | `Mod+Escape`                                   |
| Settings               | `Super+Alt+I`                                    | `Super+Alt+I`                         | `Super+Alt+I`                            | `Mod+Alt+I`                                    |
| App launcher           | `Alt+Space`                                      | `Alt+Space`                           | `Alt+Space`                              | `Alt+Space`                                    |
| Window switcher        | `Alt+Tab` → Noctalia                             | `Alt+Tab` → Noctalia                  | `Alt+Tab` → Noctalia                     | `Alt+Tab` → Umbriel built-in hold switcher     |
| Niri Focus Mode        | `Super+Alt+F`                                    | —                                     | —                                        | —                                              |
| Layout presets         | `Super+Alt+N`                                    | `Super+Alt+N`                         | —                                        | `Mod+Alt+N`                                    |
| Keyclack menu          | `Super+Alt+K`                                    | —                                     | —                                        | `Mod+Alt+K`                                    |
| Manga reader           | `Super+Shift+M` → `deadduck-09/manga:reader`     | `Super+Shift+M` → `gigi/manga:reader` | —                                        | `Mod+Shift+M` → `deadduck-09/manga:reader`     |
| Novel reader           | `Super+Shift+N` → `gigi/novel:reader`            | `Super+Shift+N` → `gigi/novel:reader` | —                                        | `Mod+Shift+N` → `gigi/novel:reader`            |

## Applications

| Action | Niri | Hyprland | MangoWM | Umbriel |
| --- | --- | --- | --- | --- |
| Terminal (kitty) | `Super+T` | `Super+T` | `Super+T` | `Mod+T` |
| Browser | `Super+B` → `helium-browser --profile-directory=Default` | `Super+B` → `helium-browser` | `Super+B` → `helium-browser` | `Mod+B` → `helium-browser --profile-directory=Default` |
| File manager | `Super+E` → `luciole` | `Super+E` → `luciole` | `Super+E` → `thunar` | `Mod+E` → `luciole` |
| Music | `Super+M` → `sonora` | `Super+M` → `sonora` | `Super+M` → `spotify` | `Mod+M` → toggle `music` scratchpad (spawns Sonora) |
| Notes (Obsidian) | `Super+O` | `Super+O` | `Super+O` | `Mod+O` |
| Code (VSCodium) | `Super+C` | `Super+C` | `Super+C` | `Mod+C` |

## Window management

| Action | Niri | Hyprland | MangoWM | Umbriel |
| --- | --- | --- | --- | --- |
| Close window | `Super+Q` | `Super+Q` | `Super+Q` | `Mod+Q` |
| Overview | `Super+Tab` | — | `Super+Tab` | `Mod+Tab` |
| Toggle floating | `Ctrl+Super+V` | `Ctrl+Super+V` | `Super+Ctrl+V` | `Ctrl+Mod+V` |
| Fullscreen | `Super+Shift+F` | `Super+F` | `Super+F` | `Mod+Shift+F` |
| Maximize | `Super+F` (column) | — | — | `Mod+F` |
| Windowed fullscreen | — | — | — | `Mod+Ctrl+F` |
| Pseudo / pin | — | `Super+P` (pseudo) | — | `Mod+P` (pinned) |
| Toggle split | — | `Super+J` | — | `Ctrl+Alt+T` (dwindle only) |
| Center column | `Super+Shift+C` | — | — | `Mod+Shift+C` |
| Center visible columns | `Super+Ctrl+C` | — | — | — |

### Focus

| Action | Niri | Hyprland | MangoWM | Umbriel |
| --- | --- | --- | --- | --- |
| Directional focus | `Alt+H/J/K/L` | `Alt+H/J/K/L` | `Super+Arrows` | `Mod+Arrows` or `Alt+H/J/K/L` |
| Next window | — | — | — | `Mod+F1` |
| First / last column | `Super+Home` / `Super+End` | — | — | `Mod+Home` / `Mod+End` |
| Next / previous tab in column | — | — | — | `Mod+Alt+Right` / `Mod+Alt+Left` |

### Move and resize

| Action | Niri | Hyprland | MangoWM | Umbriel |
| --- | --- | --- | --- | --- |
| Move directionally | `Alt+Shift+H/J/K/L` or `Super+Shift+Arrows` | `Alt+Shift+H/J/K/L` | `Super+Shift+Arrows` or `Super+Shift+H/J/K/L` | `Mod+Shift+Arrows` or `Alt+Shift+H/J/K/L` |
| Move column to first / last | `Super+Ctrl+Home` / `Super+Ctrl+End` | — | — | `Ctrl+Mod+Home` / `Ctrl+Mod+End` |
| Consume / expel window | `Super+BracketLeft` / `Super+BracketRight` | — | — | `Alt+BracketLeft` / `Alt+BracketRight` |
| Consume into / expel from column | `Super+Ctrl+Comma` / `Super+Ctrl+Period` | — | — | `Mod+Ctrl+Comma` / `Mod+Ctrl+Period` |
| Cycle column width preset | `Super+R` forward, `Super+Shift+R` back | — | — | `Mod+R` forward, `Mod+Shift+R` back |
| Cycle window height preset | `Super+Ctrl+Shift+R` | — | — | `Mod+Ctrl+Shift+R` |
| Reset window height | `Super+Ctrl+R` | — | — | — |
| Width ±10% | `Super+Minus` / `Super+Equal` | — | — | `Mod+Minus` / `Mod+Equal` |
| Height ±10% | `Super+Shift+Minus` / `Super+Shift+Equal` | — | — | `Mod+Shift+Minus` / `Mod+Shift+Equal` |
| Secondary extent ±0.02 | — | — | — | `Mod+Ctrl+Minus` / `Mod+Ctrl+Equal` |
| Expand to available width | `Super+Ctrl+F` | — | — | — |

## Workspaces and monitors

| Action | Niri | Hyprland | MangoWM | Umbriel |
| --- | --- | --- | --- | --- |
| Switch workspace 1–9 | `Super+1` … `Super+9` | `Super+1` … `Super+9` | `Super+1` … `Super+9` (tags) | `Mod+1` … `Mod+9` |
| Move window to workspace 1–9 | `Super+Shift+1` … `9` | `Super+Shift+1` … `9` | `Super+Shift+1` … `9` (tag) | `Mod+Shift+1` … `9` |
| Workspace up / down | `Super+Page_Up/Down`, `Super+I/U` | `Super+WheelUp/Down` | — | `Mod+Page_Up/Down`, `Mod+I/U`, `Mod+WheelUp/Down` |
| Move window workspace up / down | `Super+Ctrl+Page_Up/Down`, `Super+Ctrl+I/U` | — | — | `Mod+Ctrl+Page_Up/Down`, `Mod+Ctrl+I/U`, `Mod+Ctrl+WheelUp/Down` |
| Reorder workspaces | `Super+Shift+Page_Up/Down`, `Super+Shift+I/U` | — | — | `Mod+Shift+Page_Up/Down`, `Mod+Shift+I/U` |
| Focus monitor | `Super+Ctrl+Arrows` | — | `Super+Ctrl+Arrows` | `Mod+Ctrl+Arrows` |
| Move window to monitor | `Super+Shift+Ctrl+Arrows` or `+H/J/K/L` | — | `Super+Shift+Ctrl+Arrows` or `+H/J/K/L` | `Mod+Shift+Ctrl+Arrows` or `+H/J/K/L` |
| Mouse wheel scroll layout | `Super+Wheel` (workspaces/columns), `Ctrl` variants move | — | — | `Mod+Wheel` (workspaces/columns), `Ctrl` variants move |
| Zoom output under pointer | — | — | — | `Mod+Alt+WheelUp/Down` |

## Screenshots

| Key | Niri | Hyprland | MangoWM | Umbriel |
| --- | --- | --- | --- | --- |
| `Print` | `screenshot` (Niri UI) | `hyprshot -m region` | full screen → `~/Pictures/Screenshots/…png` | `screenshot-region` |
| `Ctrl+Print` | `screenshot-screen` | `hyprshot -m output` | screen → clipboard (`wl-copy`) | `screenshot-output` |
| `Alt+Print` | `screenshot-window` | `hyprshot -m window` | region via `slurp` → file | `screenshot-window` |

> [!warning] MangoWM has its own screenshot dialect
> `Print` captures the whole screen to a file, `Ctrl+Print` copies the screen to the clipboard, and `Alt+Print` opens a region selector and saves to a file. The other editions put region selection on plain `Print`.

## Scratchpads and Umbriel-only tools

| Action | Key | Notes |
| --- | --- | --- |
| Move window into `stash` | `Mod+Shift+Space` | `window-move-to-scratchpad stash` |
| Toggle `stash` | `Mod+Space` | `scratchpad-toggle stash` |
| Restore window from `stash` | `Mod+Ctrl+Space` | `window-restore-from-scratchpad stash` |
| Focus next stash window | `Mod+Alt+Tab` | `scratchpad-focus-next stash` |
| Toggle `music` scratchpad | `Mod+M` | Spawns Sonora if empty |
| Hotkey overlay (Niri) | `Super+Shift+Slash` | Niri's built-in overlay; the startup popup is disabled |
| Layout picker plugin | `Ctrl+Mod+L` | `noctalia msg panel-toggle me/layout-picker:picker` |
| Animation menu | `Mod+Alt+A` | `anim-menu.sh` |
| Shader menu | `Mod+Alt+S` | `shader-menu.sh` |
| Inhibit shortcuts toggle | `Mod+Shift+Escape` | `shortcuts-inhibit-toggle` |
| Cheatsheet | `Mod+Shift+Slash` | `cheatsheet-toggle` |

Niri has its own set of column semantics (`consume-or-expel`, width/height changes, preset width cycling) and its hotkey overlay is available with `Super+Shift+Slash`, though the popup at startup is disabled.

## Hardware keys, lid, and quit

| Action | Niri | Hyprland | MangoWM | Umbriel |
| --- | --- | --- | --- | --- |
| Volume up/down | `wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.05± -l 1.0` | `wpctl … 5%±` (repeating, locked) | `wpctl … 0.05± -l 1.0` | `wpctl … 0.05±` |
| Mute output / mic | `wpctl set-mute` sink/source toggle | same | same | same |
| Media play/pause/stop/prev/next | `playerctl` | `playerctl` | `playerctl` | `playerctl` |
| Brightness ± | `brightnessctl --class=backlight set ±10%` | same | same | same |
| Lid close | `noctalia msg session lock-and-suspend` | same (switch event) | same (`switchbind=fold`); unfold runs `wlr-dpms on` | same (`events.lid_close`) |
| Quit compositor | `Ctrl+Alt+Delete` → `quit` | `Ctrl+Alt+Delete` → `hyprshutdown` or exit | `Ctrl+Alt+Delete` → `quit` | `Ctrl+Alt+Delete` → `session-quit` |
| Reload config | Automatic on save; `niri msg action load-config-file` | `hyprctl reload` | `Super+Alt+R` | Automatic on save / `umbriel msg config-reload` |

## Where to edit them

| Edition | File | Syntax |
| --- | --- | --- |
| Niri | `configs/niri/modules/keybinds.kdl` | `Super+T { spawn "kitty"; }` |
| Hyprland | `configs/hypr/modules/keybinds.lua` (plus local app variables at top) | `hl.bind("SUPER + T", hl.dsp.exec_cmd(terminal))` |
| MangoWM | `configs/mango/modules/keybinds.conf` | `bind=SUPER,T,spawn,kitty` |
| Umbriel | `configs/umbriel/modules/keybinds.toml` | `"Mod+T" = { action = "spawn kitty", repeat = false }` |

For Umbriel, the `"Mod+…"` bindings live under `[keybinds]`; `"Mod+Space" = "unbind"` is shown in comments as the way to remove an inherited binding.

---

| ← Previous                                                          |                                          Next → |
| :------------------------------------------------------------------ | ----------------------------------------------: |
| [**Scripts & Utilities**](4-customization/4_scripts-&-utilities.md) | [**Repo Map**](5-reference/2_repository-map.md) |

---
