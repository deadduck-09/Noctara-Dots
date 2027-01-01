---
title: Noctalia
aliases:
  - Noctalia Shell
  - Noctalia v5
tags:
  - noctara
  - shell
---
# Noctalia

Noctalia v5 is the desktop shell around which Noctara-Dots is built. It provides the bar, launcher, control center, notifications, clipboard panel, lock screen, wallpaper handling, OSD, desktop widgets, and the theme engine that repaints the rest of the apps. The compositors only have to place windows; Noctalia does the socializing.

> [!info] What "Noctalia v5" means here
> The shipped settings use the v5 schema (`config_version = 20`, TOML at `~/.local/state/noctalia/settings.toml`) and `noctalia msg ...` IPC. Older Noctalia used `~/.config/noctalia/settings.json` and a QML-era plugin format; some of the bundled plugins under `configs/noctalia/plugins` come from that generation and still ship `manifest.json`. See [Noctalia Plugins](3-shell/2_noctalia-plugins).

## Where its files live

| Path                                    | Source in repo                       | Role                                                                                           |
| --------------------------------------- | ------------------------------------ | ---------------------------------------------------------------------------------------------- |
| `~/.local/state/noctalia/settings.toml` | `local/state/noctalia/settings.toml` | Live state and settings; rewritten by the installer and hooked for first-run plugin enablement |
| `~/.config/noctalia/`                   | `configs/noctalia/`                  | Templates, user templates, palette JSON, template configs, bundled QML plugins                 |
| `~/.local/share/noctalia/plugins/`      | `local/share/noctalia/plugins/`      | Local Luau plugins (`gifi`, `layout-picker`, `novel`) and the Novel backend                    |
| `~/.cache/noctara-dots/first-run.log`   | created at runtime                   | Log for the installer's plugin-enable hook                                                     |
| `~/.config/noctalia/zz-first-run.toml`  | created by `setup_noctalia`          | One-shot startup hook; deletes itself after running                                            |

## The shipped settings profile

`local/state/noctalia/settings.toml` is the My daily-driver profile: 771 lines covering the bar, dock, lockscreen widgets, desktop widgets, theme, wallpaper, idle behavior, and plugin settings. Treat it as a starting point, not a universal truth. The installer only rewrites the `/home/gigi/` prefix; your output names, monitor layout, and personal paths may need editing.

### Bar

- One bar named `Utils`, position `left`, thickness `30`, scale `0.95`, bar padding `13`, `auto_hide_reserve_space = true`.
- Font family `Minecraft` (bundled at `local/share/fonts/minecraft/Minecraft.ttf`).
- Start widgets: `dns-switcher`, `workspaces`, `sysmon` (set to `cpu_temp`), `keybinds` (disabled), `shaders-bar` (the `barrulus/umbriel-shaders` plugin).
- Center widgets: `cat` (`dotnetrob/cat`) and `clock`. The clock format is `{:%H:%M -- :%a}`.
- End widgets are two capsule groups:
  - `group:g2` — `audio_visualizer` (128 bands, capsule) and `media`.
  - `group:g1` — `notifications`, `bar_2` (a second Timer bar widget), `battery` (graphic mode, no label), and `session` (power glyph, red icon color).
- Capsule groups have `fill = "surface_container"`, `opacity = 0.0`, `border_width = 1.0`, `radius = 0`.

### Lockscreen and desktop widgets

- Lockscreen has a CRT-style transition (`transition = ["crt"]`, 600 ms), tint intensity 0.64, empty password allowed (watch out on shared machines).
- Widgets include per-output login boxes (`eDP-1` uses a compact centered box on top of a 1366×768 placement; `WAYLAND-1` and `WL-1` entries use the regular layout), a `"L  O  C  K  E  D"` label in the Minecraft font, a digital clock in `{:%H : %M}`, and a battery widget from `yocraft/battery-widget`.
- Desktop widgets: the audio visualizer is enabled (56 bands, mirrored, color `primary`), while the clock and weather widgets are disabled but still positioned on the canvas grid.
- `widget_order` places `desktop-widget-...0002`, `...0001`, `...0003` on the grid; grid cell size 16, major interval 4.

### Theme and wallpaper

- `[theme]`: `mode = "dark"`, `source = "wallpaper"`, `wallpaper_scheme = "m3-content"`, `builtin = "Rosé Pine"`, `community_palette = "ADW"`, `custom_palette = "skwd-wall"`.
- Template lists (rendered by Noctalia whenever colors change):
  - **Builtin IDs:** `btop`, `cava`, `foot`, `gtk3`, `gtk4`, `hyprland`, `kcolorscheme`, `kitty`, `luciole`, `niri`, `qt`, `umbriel`.
  - **Community IDs:** `opencode`, `sonora`, `zen-browser`, `blender`, `libreoffice`, `neovim`, `obsidian`, `vscode`, `zed`, `steam`, `fuzzel`, `fastfetch`, `obs`, `zathura`, `thunar`, `fzf`, `starship`, `yazi`.
  - Not every listed template has a checked-in output in this repo; the outputs that do exist are documented in [Theming](4-customization/1_theming).
- Wallpaper directory: `~/Pictures/Wallpapers`, transition `melt` over 900 ms, fill color follows `primary`.
- Launcher: simple layout, pinned entries include Helium, Luciole, Kitty, Yazi, Neovim, Sonora, VSCodium, Obsidian; calculator prefix `=`.
- App icon color is hardcoded white; avatar path points to a personal file and is one of those things you should replace after install.
- UI scale is `0.8` in both `[accessibility]` and `[shell]`.

### Plugin configuration

- `[plugins]` has an `enabled` list with a long set of IDs: official/community plugins such as `noctalia/timer`, `noctalia/screen_recorder`, `dotnetrob/cat`, `yocraft/battery-widget`, `noctalia/mpvpaper`, `yugaaank/better-clock`, `nightwatch75/dns-switcher`, `kenn/keybind-cheatsheet`, `yngwe/wallpaperCarousel`, `ashur-d/wallpaper-widget`, plus several IDs for the manga/novel plugins (`me/manga`, `me/novel`, `gigi/novel`, `deadduck-09/novel`, `deadduck-09/manga`) and older wallpaper-carousel aliases (`local/wallpaper_carousel`, `local/wallpaper-carousel`, `local/wallpaper-switcher`, `local/wallcarousel`).
- If not every one exists in your configured sources, the first-run hook skips the unknown IDs quietly and the rest of the desktop still comes up.
- Plugin sources:
  - `official` → git `https://github.com/noctalia-dev/official-plugins`
  - `community` → git `https://github.com/noctalia-dev/community-plugins`
  - `plugins` → path `~/.local/share/noctalia/plugins`

> [!note] Duplicate and historical plugin IDs
> The enabled list keeps old IDs so that a settings file copied between machines or plugin renames does not lose anything. The catch is that settings for the same plugin can be split across entries, for example `gigi/novel` and `deadduck-09/novel` both have `python = "/home/gigi/.venvs/novel/bin/python"` under `[plugin_settings]`. Tidy the list only after checking which ID your Noctalia actually loads; see Troubleshooting --> Plugins do not appear.

## First-run plugin enabling

The installer cannot assume your Noctalia state knows about every plugin ID. `setup_noctalia` therefore writes:

1. A hook file `~/.config/noctalia/zz-first-run.toml`:
   ```toml
   [hooks]
   started = "/home/<you>/.local/bin/noctara-first-run"
   ```
2. An executable `~/.local/bin/noctara-first-run` that:
   - asks `noctalia msg plugins list` for known plugins;
   - extracts quoted `owner/name` IDs from the `[plugins]` table in `~/.local/state/noctalia/settings.toml`;
   - for each ID that exists and whose line contains `disabled`, runs `noctalia msg plugins enable <id>`;
   - writes failures to `~/.cache/noctara-dots/first-run.log`;
   - reloads config with `noctalia msg config-reload`;
   - deletes the hook file so it does not run again.

Because it only enables *known* plugins, an ID whose source repository failed to fetch is simply skipped. Check the log if a widget you expected is missing.

## IPC cheat sheet

Noctalia's CLI is the remote control used by keybinds and scripts throughout the repo.

| Command | Effect |
| --- | --- |
| `noctalia` | Start the shell (used by compositor autostarts) |
| `noctalia msg panel-toggle <panel>` | Toggle a panel: `launcher`, `control-center`, `notifications`, `clipboard`, `session`, `wallpaper`, `local/gifi:search`, `deadduck-09/manga:reader`, `gigi/novel:reader`, `noctalia/mpvpaper:picker`, etc. |
| `noctalia msg session lock` | Lock the screen |
| `noctalia msg session lock-and-suspend` | Lock and suspend (lid close, idle) |
| `noctalia msg settings-toggle` | Open/close Settings |
| `noctalia msg window-switcher` | Show the window switcher |
| `noctalia msg config-reload` | Re-read config and theme state |
| `noctalia msg wallpaper-get` / `wallpaper-set <path>` | Read or set the current wallpaper |
| `noctalia msg wallpaper-next` | Advance wallpaper (Focus Mode restore fallback) |
| `noctalia msg bar-hide` / `bar-show` | Hide or restore bars |
| `noctalia msg desktop-widgets-hide` / `desktop-widgets-show` | Hide or restore desktop widgets/visualizers |
| `noctalia msg plugins list` | List plugins and their enabled/disabled state |
| `noctalia msg plugins enable <id>` | Enable a plugin |
| `noctalia msg plugin <id> <service> <args...>` | Call a plugin service, e.g. the battery threshold service |
| `noctalia dmenu -p "<prompt>"` | Launcher-based picker used by preset/animation/layout/shader menus |

## Templates and presets shipped in `configs/noctalia`

| File                               | Purpose                                                                                                                                                                                                                                                                                                |
| ---------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `user-templates.toml`              | Enables user templates and defines `sddm-noctalia`, writing `/usr/share/sddm/themes/sddm-noctalia/template.conf` → `theme.conf`. Contains a useful warning not to add a second Neovim template, since Noctalia's built-in `neovim` community template already writes `~/.config/nvim/lua/matugen.lua`. |
| `wallclock.toml`                   | Registers the `wallclock` user template: `templates/wallclock.json` → `~/.cache/wallclock/colors.json`.                                                                                                                                                                                                |
| `templates/wallclock.json`         | JSON exposing `image`, `primary`, `secondary`, `tertiary`, `on_surface` for the wallclock widget.                                                                                                                                                                                                      |
| `templates/`                       | Template inputs for the above; currently `wallclock.json`.                                                                                                                                                                                                                                             |

## Layout presets

`configs/noctalia-presets/` holds saved full-layout presets managed by `~/.local/bin/noctalia-preset.py` (deployed from `local/bin/noctalia-preset.py`). Shipped presets:

`Caelestia`, `Capsules`, `End-4`, `Island`, `Minimal`, `No-Bar`, `Noctalia-Default`, and `Default`, plus `backup.toml` (the most recent pre-switch layout, reserved name) and a `current` file naming the active preset (`Default` at the time of writing).

- Presets store layout/settings only, never `[plugins]` or `[plugin_settings]`.
- `current` is just the preset name; the script uses it to find the next preset or show a checkmark in the menu.
- `.lock` is an `flock` file that stops two rapid keypresses from racing each other. It is kept in the preset folder so the lock works across invocations.
- See [Scripts & Utilitise](4-customization/4_scripts-&-utilities.md) for the CLI and merge behavior.

---

| ← Previous                         |                                             Next → |
| :--------------------------------- | -------------------------------------------------: |
| [**MangoWm**](2-desktop/3_mangowm) | [**Noctalia Plugins**](3-shell/2_noctalia-plugins) |

---
