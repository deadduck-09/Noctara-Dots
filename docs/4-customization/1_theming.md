---
title: Theming
aliases:
  - Dynamic Theming
  - Colors
tags:
  - noctara
  - theming
---
# Theming

Noctara-Dots follows the wallpaper. Noctalia picks a palette from the current wallpaper (Material-style `m3-content`, dark mode by default) and renders a set of templates into the config formats of the other programs. Change wallpaper, and kitty, btop, cava, Yazi, Sonora, Luciole, Neovim, Hyprland, Niri, and Umbriel all get new colors without anyone editing a hex code by hand. It is the closest thing to magic in this repo that does not require a shader **THANKS TO NOCTALIA**.

> [!info] Generated vs. checked-in colors
> The color files in git are **snapshots** for first boot and as references. Once Noctalia runs, it overwrites the template outputs listed below. If you edit a generated file, expect it to be replaced the next time the wallpaper or scheme changes. If you want a permanent color choice, change the Noctalia theme/wallpaper settings instead of chasing generated files.

## The pipeline

1. **Noctalia state** (`~/.local/state/noctalia/settings.toml`) has `source = "wallpaper"`, `mode = "dark"`, `wallpaper_scheme = "m3-content"`, with template lists for builtin and community templates.
2. **Wallpaper changes** (via Noctalia's wallpaper picker, `noctara-walls`, `wallpaper-next`, or manually in settings).
3. **Noctalia renders templates** into the target files.
4. **Apps reload:**
   - Kitty is told to reload with `SIGUSR1` (the installer does this if kitty is running; Focus Mode does the same).
   - Neovim is signaled by Noctalia's community template.
   - Shells starting later read the regenerated kitty theme, Starship palette, etc.
   - Compositor configs like `hypr/noctalia.lua` (`apply_theme()`), `niri/noctalia.kdl`, and `umbriel/noctalia.toml` are included by their main configs, so the next config reload picks them up.

## Template outputs in this repo

| App       | Target file                                                      |
| --------- | ---------------------------------------------------------------- |
| Kitty     | `configs/kitty/themes/noctalia.conf`                             |
| btop      | `configs/btop/themes/noctalia.theme` (+ `matugen.theme`)         |
| cava      | `configs/cava/themes/noctalia` (+ `matugen` dir)                 |
| fastfetch | `configs/fastfetch/themes/noctalia.jsonc`                        |
| Yazi      | `configs/yazi/flavors/noctalia.yazi/flavor.toml`                 |
| Sonora    | `configs/sonora/themes/noctalia.json`                            |
| Luciole   | `configs/luciole/colors.toml`                                    |
| Neovim    | `configs/nvim/lua/matugen.lua`                                   |
| Hyprland  | `configs/hypr/noctalia.lua`                                      |
| Niri      | `configs/niri/noctalia.kdl`                                      |
| Umbriel   | `configs/umbriel/noctalia.toml`                                  |
| Starship  | Palette block in `configs/starship.toml` (`[palettes.noctalia]`) |
| Obsidian  | `docs/.obsidian/snippets/noctalia.css`                           |

Noctalia's settings additionally list templates for `gtk3`, `gtk4`, `qt`, `kcolorscheme`, `foot`, `opencode`, `zen-browser`, `blender`, `libreoffice`, `vscode`, `zed`, `steam`, `fuzzel`, `obs`, `zathura`, `thunar`, `fzf`, and others. Their outputs live in those apps' own config directories rather than in this repository.

## Noctara-Walls:

- Wallpaper directory is set in `[wallpaper]` to `~/Pictures/Wallpapers`; transition `melt` over 900 ms; fill color follows `primary`.
- `Super+Comma` is bound to `noctara-walls show ~/Pictures/Wallpapers/` in Niri, Hyprland, and Umbriel. MangoWM still uses the stock Noctalia wallpaper panel (`noctalia msg panel-toggle wallpaper`). The `noctara-walls` program is a separate package installed by `install.sh` from GitHub releases (A rust based wallpaper switcher with 13 layouts, with live wallpaper support); it is not part of the Noctalia.

---

| ← Previous                                            |                                        Next → |
| :---------------------------------------------------- | --------------------------------------------: |
| [**Noctalia Plugins**](3-shell/2_noctalia-plugins.md) | [**Terminal**](4-customization/2_terminal.md) |

---

