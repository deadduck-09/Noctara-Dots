---
title: Contributing & Maintenance
aliases:
  - Contributing
  - Credits
tags:
  - noctara
  - contributing
  - project
---
# Contributing & Maintenance

Noctara-Dots is maintained as a personal rice that other people are welcome to use and improve. The full contributor guide lives in `CONTRIBUTING.md` at the repository root; this note summarizes it, records the project's design philosophy, credits upstream work, and keeps a running list of known quirks worth cleaning up.

## Compositor philosophy

Each compositor exists for a reason. New features should respect that.

| Compositor | Edition | Direction | What belongs here |
| --- | --- | --- | --- |
| **MangoWM** | Minimal | Essentials, simple configs, compatibility | Small configs, bug fixes, features that work with minimal machinery |
| **Hyprland** | Essential | Useful features on a clean, customizable foundation | Practical binds, color syncing, window rules; not experimental visuals |
| **Niri** | Signature | Complete, productivity-focused desktop | Focus Mode, tiling helpers, polished daily-driver workflow |
| **Umbriel** | Showcase | Full customization, visual experiments, shaders, animation presets | Eyecandy, shaders, animation presets, experimental features |

The guide's rule of thumb: don't force a cool feature into the default setup just because it is cool. Optional extras belong in `extras/` (or the compositor's own extras area, e.g. Umbriel's `anim-presets`, `shaders`) until proven useful. Core features should be portable across compositors when technically possible; Umbriel is the main playground for new visual ideas.

## How to contribute

1. Fork the repository (`https://github.com/deadduck-09/Noctara-Dots`).
2. Clone your fork and create a branch (`git checkout -b feat/your-feature`).
3. Make changes, test them on at least one compositor.
4. Commit with a clear message and open a pull request.
5. For larger features, open an issue first to discuss direction.

Pull requests should state:

- What changed and why it is useful.
- Which compositor(s) you tested on.
- Screenshots or recordings for visual changes.
- New dependencies and any manual setup steps.

The repository's guidelines:

- Keep things lightweight; avoid unnecessary dependencies.
- Don't break existing compositor configurations.
- Keep configs and scripts readable.
- Avoid hardcoded personal paths or private information (the current tree has some — see [[#Known quirks and tech debt]]).
- Test changes before submitting.
- Respect third-party licenses and assets.
- Document new dependencies and setup requirements.

Bug fixes, compatibility improvements, themes, shaders, performance work, new scripts, documentation, and additional compositor support are all welcome.

## Documentation vault

The `docs/` folder is an Obsidian vault and also renders as plain Markdown elsewhere. Existing vault configuration is in `docs/.obsidian/`:

- `appearance.json` enables the CSS snippet `noctalia`.
- `snippets/noctalia.css` is a Noctalia-generated Obsidian theme with dark and light variables (orange accent `#ffb68d` in dark mode, `#713000` in light).

The repository root `.gitignore` ignores `.obsidian/`, so vault settings and the snippet are local to your checkout and not tracked. The Markdown notes themselves (including this one) are tracked. If you clone the repo and open `docs/` as a vault, enable the `noctalia` snippet under **Settings → Appearance → CSS Snippets** if it is not already active.

### Writing docs

- Keep notes grounded in the actual files. If you change a config, update the note that describes it in the same PR.
- Use wikilinks (`[[Note Name]]`) for cross-references; the hub is `Home.md`.
- Use callouts (`> [!note]`, `> [!warning]`, `> [!tip]`, `> [!bug]`) for warnings, quirks, and side explanations.
- Headings are link targets (`[[Note#Heading]]`); renaming a heading means updating links to it.
- File paths relative to the repository root are written in code spans (`configs/niri/bin/toggle-focus.sh`), installed paths with `~/` or `~/.config/...`.
- Keep the tone friendly and professional. A Linux joke here and there is allowed; a wall of emoji is not.

## Repository conventions

- `configs/<module>/` maps to `~/.config/<module>/` and is deployed file-by-file with backups only for overwritten files. Do not rely on the installer deleting files removed from the repo.
- Package checks live in `BINARY_MAP`/`PACKAGE_MAP` in `install.sh`; a plain config directory without a map entry is copied but not dependency-checked.
- Window managers are only deployed if their binary exists. The installer never installs a WM.
- Generated files (Noctalia theme outputs) are snapshots in git and are overwritten at runtime. Put durable tweaks in non-generated files or in Noctalia settings/templates.
- Keep scripts self-contained and avoid new dependencies where shell tools or existing packages will do. Existing helpers assume `bash`, `jq`, `python3` (and Pillow for `poke-pick`), `notify-send`, and sometimes `noctalia`, `fuzzel`/`rofi`/`wofi`.
- License: GPL-3.0-or-later. See `LICENSE`.

## Versioning and releases

- The installer declares `VERSION="3.4.0"` and a pinned Noctara Walls release (`WALLS_VERSION="1.1.0"` with `WALLS_SHA256`). When bumping the walls package, update both the version and the checksum together.
- Latest repository commit when these docs were written: `3c2f305` — "Stop tracking YAMIS, installer downloads it & Umbriel updates" (2026-12-31).
- The README links a `CONTRIBUTION.md` file, but the actual file is `CONTRIBUTING.md`. Use the real one when linking.

## Known quirks and problemes

These are accurate observations about the current tree, not necessarily bugs that break the desktop. Good candidates for cleanup PRs:

| Area             | Quirk                                                                                                                                                             | Where                                                        |
| ---------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------ |
| Niri autostart   | `apps.sh` (a copy of the tiling helper concatenated with itself) and `tiling.sh` are both started at login, giving three event-stream listeners                   | `configs/niri/bin/`, `modules/autostarts.kdl`                |
| Focus Mode hosts | `blocklist.txt` has a URL (`https://janitorai.com/`) instead of a hostname; `hosts.template` hardcodes `archlaptop`; restore discards custom `/etc/hosts` entries | `configs/niri/bin/`                                          |
| Focus Mode sudo  | `toggle-focus.sh` calls `sudo apply-hosts.sh`; without sudo rights the blocklist silently does not apply                                                          | `configs/niri/bin/toggle-focus.sh`                           |
| Manga plugin IDs | Niri/Umbriel use `deadduck-09/manga:reader`, Hyprland uses `gigi/manga:reader`, settings list several aliases, and no manga plugin is vendored                    | compositor keybinds, `local/state/noctalia/settings.toml`    |
| Hardcoded paths  | `/home/gigi` in `configs/fish/config.fish` and `configs/sonora/settings.toml`; installer only prefix-rewrites the Noctalia settings                               |                                                              |

## Credits

Projects that make this rice possible:

- [Niri](https://github.com/YaLTeR/niri)
- [Noctalia](https://github.com/NoctaliaDev/noctalia-shell)
- [Kitty](https://sw.kovidgoyal.net/kitty/)
- [Neovim](https://github.com/neovim/neovim)
- [MPD](https://github.com/MusicPlayerDaemon/MPD)
- [rmpc](https://github.com/mierak/rmpc)
- [Fastfetch](https://github.com/fastfetch-cli/fastfetch)
- [Yazi](https://github.com/sxyazi/yazi)
- [MPV](https://github.com/mpv-player/mpv)
- [Hyprland](https://hypr.land/), [MangoWM](https://github.com/mangowm/mango), [Umbriel](https://github.com/umbrielwm/umbriel) and the wider Arch/Wayland ecosystem
- [yazi](https://github.com/sxyazi/yazi) plugins and flavors referenced by the config
- [ModernZ](https://github.com/Samillion/ModernZ) mpv OSC
- [YAMIS](https://github.com/googIyEYES/YAMIS) monochrome icon theme

Inspirations and shoutouts:

- [dusky](https://github.com/dusklinux/dusky) — shaders and layout ideas (Keyclack's synthesis engine is ported from Dusky Click)
- [shell](https://github.com/dhrruvsharma/shell) — inspiration for the manga and novel plugins
- [pockets-dots](https://github.com/diegoMalagrida/pocket-dots) — inspiration for terminal theme Pokémon

---

<div class="note-footer">
  <span>THANK YOU</span>
  <p>Made with care and too many late nights.</p>
</div>

