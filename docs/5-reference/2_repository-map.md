---
title: Repository Map
aliases:
  - Repo Map
  - Directory Layout
tags:
  - noctara
  - reference
---
# Repository Map

A quick tour of the repository, what lives where, and what the installer does with it. If you are looking for "which file do I edit to change X", this is the note to bookmark.

## Top level

| Path              | What it is                                                        | Touched by the installer                 |
| ----------------- | ----------------------------------------------------------------- | ---------------------------------------- |
| `install.sh`      | Main installer, backup, restore, dry-run, shell setup             | It is the installer                      |
| `configs/`        | One directory per module; most are copied to `~/.config/<module>` | Yes, subject to WM and package checks    |
| `local/`          | Files for `~/.local` and `~/.local/state`                         | Copied module-by-module into `~/.local/` |
| `home/`           | `.zshrc` and `.p10k.zsh`                                          | Only in the Zsh shell branch             |
| `extras/`         | Optional standalone projects (`keyclack`)                         | No; manual build/install                 |
| `Pictures/`       | `Pictures/Wallpapers/`                                            | Copied to `~/Pictures/`                  |
| `assets/`         | README screenshots, logo, showcase GIF                            | No                                       |
| `docs/`           | This Obsidian vault                                               | No                                       |
| `README.md`       | Public overview, keybindings, credits                             | No                                       |
| `CONTRIBUTING.md` | Contribution philosophy and guidelines                            | No                                       |
| `LICENSE`         | GPL-3.0-or-later                                                  | No                                       |
| `.gitignore`      | Ignores editor dirs, caches, logs, YAMIS, plugin state            | No                                       |

> [!note] `Pictures/` contents
> The tracked folder is `Pictures/Wallpapers/` containing `focus.jpg` (used by Focus Mode) and `noctara-wall.png` (fallback wallpaper). The installer copies `Pictures/` to `~/Pictures/` with the same relative layout.

## configs/ — module by module

Each directory becomes `~/.config/<name>`. The columns below reflect `install.sh`'s maps.

| Module | Purpose | Deployed to | Package check in installer |
| --- | --- | --- | --- |
| `btop` | btop config + `noctalia.theme` / `matugen.theme` | `~/.config/btop` | none (plain copy) |
| `cava` | Cava config, shaders, themes | `~/.config/cava` | none |
| `fastfetch` | Fastfetch config, ASCII logos, theme JSON | `~/.config/fastfetch` | `fastfetch` → `fastfetch` |
| `fish` | Fish config and functions | `~/.config/fish` | handled in shell phase; `fish` + `starship` |
| `hypr` | Hyprland Lua config | `~/.config/hypr` | WM (`Hyprland`/`hyprland`); `PACKAGE_MAP` has no Hyprland entry so it is never auto-installed |
| `keyclack` | `switch` state file for the optional key sound daemon | `~/.config/keyclack` | none |
| `kitty` | Kitty config, search kitten, themes | `~/.config/kitty` | `kitty` → `kitty` |
| `luciole` | Luciole file manager settings + palette | `~/.config/luciole` | `luciole` → `luciole` |
| `mango` | MangoWM config modules | `~/.config/mango` | WM (`mango`/`mangowc`) |
| `mpd` | MPD config + a playlist | `~/.config/mpd` | `mpd` → `mpd` |
| `mpv` | mpv config, input, modernz script/opts/fonts | `~/.config/mpv` | `mpv` → `mpv` |
| `niri` | Niri config, modules, bin scripts | `~/.config/niri` | WM (`niri`) |
| `noctalia` | Templates, palettes, bundled plugins | `~/.config/noctalia` | `noctalia` → `noctalia-git` (installed by its own phase) |
| `noctalia-presets` | Saved Noctalia layout presets | `~/.config/noctalia-presets` | none |
| `nvim` | Neovim config, lazy lockfile, plugin specs | `~/.config/nvim` | `nvim` → `neovim` |
| `quickshell` | Wallclock QML widget and its settings | `~/.config/quickshell` | none (uses `qs`, not mapped) |
| `rmpc` | rmpc config and theme | `~/.config/rmpc` | `rmpc` → `rmpc` |
| `sonora` | Sonora settings, theme, backups | `~/.config/sonora` | `sonora` → `sonora-bin` |
| `starship.toml` | Starship prompt config (a file, not a dir) | `~/.config/starship.toml` in Fish branch | handled by shell phase |
| `umbriel` | Umbriel TOML config, shaders, presets, scripts | `~/.config/umbriel` | WM (`umbriel`) |
| `xdg-desktop-portal` | Portal preference files for Hyprland and Niri | `~/.config/xdg-desktop-portal` | none |
| `yazi` | Yazi config, keymap, flavors | `~/.config/yazi` | `yazi` → `yazi` |

> [!tip] Module discovery order
> `install.sh` lists `niri`, `hypr`, `mango`, `umbriel`, `noctalia`, `kitty`, `waybar`, `mpd`, `mpv`, `fastfetch`, `yazi`, `rmpc`, `luciole` first, then appends every other directory found in `configs/`. 

## local/

`local/` is copied into `~/.local/` by the installer.

| Source | Destination | Contents |
| --- | --- | --- |
| `local/bin/` | `~/.local/bin/` | `noctalia-preset.py`, `poke-pick` |
| `local/share/fonts/` | `~/.local/share/fonts/` | `minecraft/Minecraft.ttf` (used by Noctalia bar and lockscreen widgets) |
| `local/share/noctalia/plugins/` | `~/.local/share/noctalia/plugins/` | `gifi`, `layout-picker`, `novel` (+ its Python server) |
| `local/state/noctalia/settings.toml` | `~/.local/state/noctalia/settings.toml` | Noctalia v5 profile; rewritten and hooked by `setup_noctalia` |

Inside `local/share/noctalia/plugins/novel/novel_server/`:

- `server.py` — threaded HTTP JSON API on `127.0.0.1:5151`, started on demand by the panel, exits after 15 minutes idle.
- `storage.py` — favorites and chapter downloads under `~/.local/share/quickshell-novel/`.
- `providers/` — `base.py`, `utils.py`, and provider implementations `freewebnovel.py`, `chikari.py`, `novelarrow.py`.
- `__pycache__/` directories sit beside the sources in a working checkout; the root `.gitignore` already covers `__pycache__/` and `*.pyc`, so they are not tracked.

> [!note] Bytecode and the installer
> Those `__pycache__` folders are local Python 3.14 bytecode and are ignored by git. The installer copies `local/` with `find ... -type f`, so it will carry them across if they happen to exist in your checkout. Harmless, just noise.

## home/

| File | Purpose | Installer |
| --- | --- | --- |
| `.zshrc` | Oh My Zsh + Powerlevel10k config, Yazi `y()` wrapper, `pokemon()` helper, PATH additions | Deployed only when Zsh is selected |
| `.p10k.zsh` | Powerlevel10k prompt configuration | Same |

## extras/

- This folder contents the fun experiments such as Keyclack, more addons that are not included in the main rice are included in here or will be included in future.

## assets/

Screenshots referenced by the README, They are not part of the installed desktop.

## The configs that are not deployed by the generic loop

- `configs/starship.toml` — a file, so `configs/*` directory discovery skips it; deployed by the Fish shell phase.
- `configs/fish` — excluded from `get_deployable_modules`, deployed by the Fish shell phase.
- `configs/waybar` — if you add it back, `BINARY_MAP`/`PACKAGE_MAP` still know how to check for `waybar`.

---

| ← Previous                                      |                                                    Next → |
| :---------------------------------------------- | --------------------------------------------------------: |
| [**Keybindings**](5-reference/1_keybindings.md) | [**Troubleshooting**](6-maintenance/1_troubleshooting.md) |

---