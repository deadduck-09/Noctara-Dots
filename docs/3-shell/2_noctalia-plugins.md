---
title: Noctalia Plugins
aliases:
  - Plugins
  - Gifi
  - Novel Plugin
tags:
  - noctara
  - plugins
---
# Noctalia Plugins

Plugins are where Noctalia's shell grows extra limbs. Noctara-Dots ships plugins in two places:

| Location in repo | Deployed to | Style |
| --- | --- | --- |
| `configs/noctalia/plugins/` | `~/.config/noctalia/plugins/` | QML plugins with `manifest.json` (older plugin API generation) |
| `local/share/noctalia/plugins/` | `~/.local/share/noctalia/plugins/` | Luau plugins with `plugin.toml` (current, API 43–61) |

The shipped settings list `~/.local/share/noctalia/plugins` as a plugin source named `plugins`, alongside git sources for official and community plugins. If a bundled plugin does not show up, check which directory your Noctalia build scans and whether the first-run hook skipped it because the ID was unknown. It is always DNS, or a plugin ID.

## Bundled in `configs/noctalia/plugins/`

These are QML plugins copied from the Noctalia plugin ecosystem (mostly `noctalia-dev/noctalia-plugins`). Requirements below come from each plugin's own README.

| Folder | Plugin ID | Author | What it does | Needs |
| --- | --- | --- | --- | --- |
| `battery-threshold` | `damian-ds7/battery-threshold` | Damian D'Souza | Bar widget + slider panel (40–100%) for laptop charge threshold, with udev/group permission setup | sysfs `charge_control_end_threshold`; `sudo`, `bash`, `getent`, `groupadd`, `usermod`, `udevadm`, `chgrp`, `chmod` |
| `catwalk` | `catwalk` | MannuVilasara | Animated cat in the bar that idles below a CPU threshold and runs faster as CPU load rises; click for a bigger CPU panel | CPU stats from the shell |
| `clipper` | `clipper` | blackbartblues | Clipboard history with search, filters, pinning, and NoteCards sticky notes with ToDo integration | `cliphist` for history |
| `custom-sticker` | `custom-sticker` | spiros132 | Places custom images as desktop widgets | Noctalia 4.6.5+ per README |
| `dns-switcher` | `dns-switcher` | Ronin-CK | Switch DNS providers (Google, Cloudflare, OpenDNS, AdGuard, Quad9, custom) from bar/control center | `nmcli` (NetworkManager) |
| `pomodoro` | `pomodoro` | notprayasmitra | Configurable Pomodoro timer with work/short/long breaks, cycles, notifications, bar widget | none beyond Noctalia |
| `screen-recorder` | `screen-recorder` | Noctalia Team | Hardware-accelerated recording with `gpu-screen-recorder`, replay buffer, codec/audio/FPS/resolution options | `gpu-screen-recorder`, xdg-desktop-portal backend |
| `timer` | `timer` | Noctalia Team | Countdown timer + stopwatch, bar and control-center widgets | none |
| `usb-drive-manager` | `usb-drive-manager` | hennifant | Detect, mount, unmount, safely eject USB drives; open in file manager; storage usage | `udisksctl`, `udevadm`, `lsblk`, `df`, optional `wl-copy` |
| `video-wallpaper` | `video-wallpaper` | spiros132 | Video wallpaper with Qt6 Multimedia or mpvpaper backend, per-monitor config, thumbnails | backend of choice, `ffmpeg` |

> [!warning] `usb-drive-manager` and `battery-threshold` are not just configs
> Both touch system permissions: `battery-threshold` installs a udev rule and creates a group when you press its setup button, and `usb-drive-manager` uses udisks to power devices off. Read their README files before wiring them into muscle memory; a "safe eject" that unmounts the wrong disk is a bad way to learn about `lsblk`.

## Local Luau plugins in `local/share/noctalia/plugins`

These are the ones written for this rice specifically. They use `plugin.toml` and `.luau` panels, so they belong to the newer Noctalia plugin API.

### Gifi — `local/gifi`

A fast, offline-first picker for **Emoji**, **Kamoji**, **GIFs**, and **Maths Symbols**.

- **Files:** `plugin.toml`, `panel.luau` , `data/emoji.tsv`, `data/kaomoji.tsv`, `data/maths.tsv`, translations, `README.md`.
- **Panel:** ID `search`, 640×620, floating, centered, exclusive keyboard focus, captures arrows, Tab, Enter, Ctrl variants, etc.
- **Dependencies:** `curl`, `wtype`, `imagemagick` (uses `magick`, falls back to `convert`). Clipboard goes through Noctalia's clipboard service; `wl-copy` is not required.
- **Settings:** `giphy_key` and `klipy_key` (secret), `auto_paste` (default true), `category` (Emoji default), `debounce` (180 ms), `max_mb` (8, clamped 3–20), `gif_as_file` (true).
- **Behavior:**
  - Emoji/kaomoji/maths live in TSV files and only the active tab loads.
  - Emoji tab opens with a "Frequently used" section merging Noctalia's usage counts with Gifi's own `usage.json` in the plugin data directory.
  - GIF search uses GIPHY and KLIPY only (Tenor was removed after its API shut down on 30 June 2026). Previews are still thumbnails; the full GIF is fetched on selection.
  - Cache lives in `.cache/gifi/`: max 5 media files, 48 thumbnails, total size capped by `max_mb` (thumbnails limited to 25% of the budget).
  - `auto_paste` copies, closes the panel, and sends Ctrl+V with `wtype` after the close animation. It never presses Send; that is between you and your group chat.
- **Controls:** type to search; Tab cycles tabs; arrows select; Home/End jump; Enter copies and pastes; Ctrl+C copies without closing; Ctrl+R refreshes; on GIFs, Ctrl+Enter saves to `~/Pictures/Gifi`, Ctrl+S copies a still PNG, Ctrl+O reveals the cached file, Ctrl+L copies the GIF link; scrolling past the last row loads more.

### Layout Picker — `me/layout-picker`

A panel for switching Umbriel's layout mode quickly. Not a generic plugin: it edits Umbriel's `layout.toml` after previewing.

- **Files:** `plugin.toml`, `panel.luau`.
- **Panel:** ID `picker`, 760×300, floating at bottom center, handles arrow keys, Return, and digits 1–9.
- **How it works:** reads the picker cards written as `#@ Name | hint | key=value ...` comment lines at the top of `configs/umbriel/modules/layout.toml`. Arrows preview a card's settings, Enter keeps them, Esc restores the original state. `mode` and `position` are shorthands for `layout.mode` and `layout.master.position`; other keys map into `[layout.<subtable>]`.
- **Bound as:** `Ctrl+Mod+L` in Umbriel. The card syntax and the editing rules are described in [Umbriel](2-desktop/5_umbriel.md) --> Layout and the picker cards.

### Novel — `gigi/novel`

A full novel browser and reader: Browse, Library, and Reader tabs, with multiple sources.

- **Files:**
  - `plugin.toml` — ID `gigi/novel`, version 1.0.0, plugin API 43, dependencies `python3`, `python-curl-cffi`, `python-pillow`; panel `reader` is 860 wide and fills height, floating, with custom captured keys (`b`, `l`, `s`, `c`, `n`, `p`, `j`, `k`, `m`, `=`, `-`).
  - `panel.luau` (~960 lines) — UI, state, cover cache, reader navigation, library, highlights. Colors come from the active Noctalia palette.
  - `novel_server/` — Python backend.
- **Backend:**
  - `server.py` runs a threaded HTTP JSON API on `127.0.0.1:5151`.
  - Started on demand by the panel and exits after 15 minutes without requests (`NOVEL_IDLE_SECONDS`, default 900) so it costs no RAM while idle.
  - Endpoints cover search, novel info, chapters, hot/latest, image proxy, favorites add/remove/check/mark-seen, downloads (list/progress/chapter/start/delete), health, and provider list/active/switch.
  - IDs crossing HTTP are prefixed with the provider name, e.g. `freewebnovel:novel/some-slug/chapter-5`, so favorites and downloads survive provider switches.
  - Providers in `providers/`: `freewebnovel`, `chikari`, `novelarrow`; shared helpers live in `base.py` and `utils.py`.
  - `storage.py` keeps favorites in `~/.local/share/quickshell-novel/favorites.json` and chapter downloads under `downloads/`.
  - Images are cached in memory with a small cap (24 covers) and a concurrency semaphore; covers are resized server-side.
- **Settings:** a Python interpreter setting (default `python3`). The shipped state profile points it at `/home/gigi/.venvs/novel/bin/python`, so either create that venv with the required packages or change the setting.
- **Bound as:** `Super+Shift+N` 

## Plugin locations and the first-run hook

The installer's `noctara-first-run` helper (see [noctalia](3-shell/1_noctalia.md) --> First-run plugin enabling) reads the plugin IDs listed in `[plugins]` from your Noctalia state and enables the ones that are known and disabled. It is deliberately conservative:

- Unknown IDs are skipped without error.
- Only plugins reported as disabled are enabled.
- The hook removes itself even if some plugins were missing.

If you add a local plugin, either list its ID in the state settings before first login, enable it by hand in Noctalia Settings → Plugins, or run `noctalia msg plugins enable <id>` after making sure `noctalia msg plugins list` knows about it.

---

| ← Previous                            |                                      Next → |
| :------------------------------------ | ------------------------------------------: |
| [**Noctalia**](3-shell/1_noctalia.md) | [**Theming**](4-customization/1_theming.md) |

---