---
title: Compositors
aliases:
  - Window Managers
  - WMs
tags:
  - noctara
  - compositor
---
# Compositors

Noctara-Dots ships four Wayland compositor configurations. They share a common desktop language (Noctalia v5, the same default applications, the same `Super+…` shortcuts) but they are not four copies of one config. Each has a different job, described in `CONTRIBUTING.md` and reflected in how much the configuration actually does.

|Compositor|Edition|Direction|Config language|Folder|
|---|---|---|---|---|
|**MangoWM**|Minimal|Essentials, simple configs, compatibility|INI-like `config.conf` + modules|`configs/mango/`|
|**Hyprland**|Essential|Useful features on a clean, customizable foundation|Lua (`hl.config`, `hl.bind`, …)|`configs/hypr/`|
|**Niri**|Signature|Complete, productivity-focused daily driver|KDL with `include` modules|`configs/niri/`|
|**Umbriel**|Showcase|Visual experiments, shaders, animation presets|TOML with ordered includes|`configs/umbriel/`|

> [!NOTE] **Install only what you run.**
>  `install.sh` detects which compositor binaries exist (`niri`, `Hyprland`/`hyprland`, `mango`/`mangowc`, `umbriel`) and only deploys matching directories. Installing Niri does not quietly leave a Hyprland config in `~/.config` for you to stumble into later.

---

## What they share

- **Noctalia v5** started by the compositor, with the same profile from `local/state/noctalia/settings.toml`.
- **Monitor assumption:** all four ship `eDP-1` at `1366x768@60.004`. Edit the monitor file if your panel disagrees; it usually does.
- **Autostart pattern:** Noctalia, `polkit-gnome-authentication-agent-1`, D-Bus/systemd environment import, `mpd-mpris`, and the Quickshell wallclock (`qs -p ~/.config/quickshell/wallclock`). Niri, Hyprland, and Umbriel also run the single-window tiling helper.
- **Screenshot tools differ:** Niri uses its built-in screenshot actions, Hyprland uses `hyprshot`, MangoWM uses `grim`/`slurp`/`wl-copy`, and Umbriel uses its built-in region/output/window screenshot actions. All write to `~/Pictures/Screenshots` (configured at the compositor level).
- **XDG desktop portal:** `configs/xdg-desktop-portal/` ships `niri-portals.conf` (gnome/gtk backend, gnome-keyring secret, Luciole file chooser) and `hyprland-portals.conf` (Hyprland/gtk default, Luciole file chooser), installed to `~/.config/xdg-desktop-portal/`. MangoWM and Umbriel have no portal preference file here and rely on the distro defaults.
- **Dynamic colors:** each compositor includes a Noctalia-generated palette file (`niri/noctalia.kdl`, `hypr/noctalia.lua`, `mango/noctalia.conf`, `umbriel/noctalia.toml`) and applies it on reload. See [Theming](4-customization/1_theming).

### Default keys

|Keys|Action|
|---|---|
|`Super+L`|Lock|
|`Super+Comma`|Wallpapers|
|`Super+Period`|Gifi picker|
|`Super+V`|Clipboard|
|`Super+D`|Control center|
|`Super+N`|Notifications|
|`Super+Escape`|Session menu|
|`Alt+Space`|Launcher|
|`Super+Alt+I`|Noctalia settings|
|`Super+Alt+N`|Noctalia layout presets|
|`Super+Q`|Close window|
|`Super+Tab`|Overview|
|`Ctrl+Alt+Delete`|Quit|

Volume, media and brightness keys work as usual through `wpctl`, `playerctl`, and `brightnessctl`.

### Launch keys

| Keys      | Opens            |
| --------- | ---------------- |
| `Super+T` | Kitty            |
| `Super+B` | Browser (Helium) |
| `Super+E` | File manager     |
| `Super+M` | Music            |
| `Super+O` | Obsidian         |
| `Super+C` | VSCodium         |

> [!IMPORTANT]
>  Niri, Hyprland and Umbriel use Luciole and Sonora. **MangoWM still launches `thunar` and `spotify`**, despite the README listing Luciole and Sonora. See "Differences from the other editions" on the MangoWM page.

---

## Features

| Feature                                   | Umbriel                                                | Niri                         | Hyprland                                  | MangoWM                                              |
| ----------------------------------------- | ------------------------------------------------------ | ---------------------------- | ----------------------------------------- | ---------------------------------------------------- |
| Modular config                            | TOML `[include]` with ordering + optional includes     | `include` KDL modules        | Lua `require` modules                     | `source=` module files                               |
| Layout style                              | Multi-mode: scrolling, dwindle, master, tabs, stacking | Horizontal scrolling columns | Dwindle (master/scrolling configured too) | 9 tags on `tile` layout (scroller layouts available) |
| Focus Mode (hosts blocklist + minimal UI) | No                                                     | Yes (`Super+Alt+F`)          | No                                        | No                                                   |
| Single-window full-width tiling helper    | Yes                                                    | Yes (two duplicate scripts)  | No                                        | No                                                   |
| Scratchpads                               | `stash` and `music`                                    | No                           | No                                        | No                                                   |
| Animation presets menu                    | `Super+Alt+A` (15 presets)                             | No (hand-tuned springs)      | No (hand-tuned bezier curves)             | No (zoom open/close)                                 |
| Shader menu                               | `Super+Alt+S` (screen/cursor shaders)                  | No                           | No                                        | No                                                   |
| Layout picker plugin                      | Yes (`Ctrl+Mod+L`)                                     | No                           | No                                        | No                                                   |
| Quickshell wallpaper clock                | Yes                                                    | Yes                          | Yes                                       | No                                                   |
| Persistent workspaces                     | N/A                                                    | N/A (dynamic)                | 1–5 pinned to `eDP-1`                     | Tags exist on every monitor                          |
| Cursor theme                              | Bibata-Original-Classic                                | Bibata-Original-Classic      | Bibata-Modern-Classic                     | Bibata-Modern-Classic                                |
| Screenshot backend                        | Umbriel built-in                                       | Niri built-in                | `hyprshot`                                | `grim`/`slurp`                                       |

## Default application map

| Purpose      | Umbriel                                      | Niri                                         | Hyprland         | MangoWM          |
| ------------ | -------------------------------------------- | -------------------------------------------- | ---------------- | ---------------- |
| Terminal     | `kitty`                                      | `kitty`                                      | `kitty`          | `kitty`          |
| Browser      | `helium-browser --profile-directory=Default` | `helium-browser --profile-directory=Default` | `helium-browser` | `helium-browser` |
| File manager | `luciole`                                    | `luciole`                                    | `luciole`        | `thunar`         |
| Music        | `sonora` (via `music` scratchpad)            | `sonora`                                     | `sonora`         | `spotify`        |
| Notes        | `obsidian`                                   | `obsidian`                                   | `obsidian`       | `obsidian`       |
| Editor       | `vscodium`                                   | `vscodium`                                   | `vscodium`       | `vscodium`       |

## Choosing one

- Pick **Umbriel** if you want to play with shaders and animation presets, scratchpads, and a layout picker. Expect the most experimental behavior.
- Pick **Niri** for the intended daily driver: Focus Mode, the scrolling workflow, the tiling helper, and the most polished keybind set.
- Pick **Hyprland** if you already know Hyprland or prefer its Lua config API and window rules. Note that this config targets the newer Lua-based Hyprland configuration interface.
- Pick **MangoWM** if you want a small, readable config to build on. It is deliberately the least decorated beside the shared Noctalia layer.

## Related notes

- [Niri and Niri Focus Mode](2-desktop/4_niri/niri.md)
- [Hyprland](2-desktop/2_hyprland.md)
- [MangoWM](2-desktop/3_mangowm)
- [Umbriel](2-desktop/5_umbriel)
- [Keybindings for the full comparison tables](5-reference/1_keybindings.md)
- [Theming for `noctalia.*` palette files](4-customization/1_theming.md)

---

| ← Previous                                                  |                             Next → |
| :---------------------------------------------------------- | ---------------------------------: |
| [**Getting Started**](1-getting-started/getting-started.md) | [**Umbriel**](2-desktop/5_umbriel) |
