---
title: Noctara-Dots Documentation
aliases:
  - Noctara Docs
  - Index
tags:
  - noctara
  - moc
cssclasses:
  - docs-home
---
# 🌙 Noctara-Dots — Docs

So this is Noctara-Dots, a modular Wayland rice for **Arch Linux**. It's built around **Noctalia v5** and comes with configs for **Niri**, **Hyprland**, **MangoWM** and **Umbriel**. It hooks up your compositor, shell, terminal, editor, media stuff and theming, so the desktop just works out of the box and you can still figure things out when you wanna change them.

These notes cover what everything does, how it does it, and where to look when something inevitably starts beefing with you. It works on my machine, and with a bit of patience, it'll work on yours too.

> [!NOTE]
> **How to read these docs:** it's all plain Markdown. File paths in code spans start from the repo root, unless they begin with `~/` or `/`.

## Start here

- [Getting Started](1-getting-started/getting-started.md): what you need, installer modes, what gets deployed, backups, restore and your first login.
- [Repository Map](5-reference/2_repository-map.md): a tour of every top-level folder and where each config ends up.
- [Troubleshooting](6-maintenance/1_troubleshooting.md): install and runtime problems, boring causes first (it's usually one of those, ngl).

## The desktop

- [Noctalia](3-shell/1_noctalia.md): the shell that holds it all together. Settings profile, IPC commands, templates and presets.
- [Noctalia Plugins](3-shell/2_noctalia-plugins.md): bundled plugins, local Luau ones (Gifi, Layout Picker, Novel) and the Manga/Novel references.
- [Theming](4-customization/1_theming.md): how your wallpaper turns into a color scheme, plus every file Noctalia regenerates.
- [Keybindings](5-reference/1_keybindings.md): one table, four compositors, and the Noctalia shortcuts.

## Compositors

- [Compositors](2-desktop/1_compositors.md): what they share, a feature matrix and what each WM is going for.
- [Niri](2-desktop/4_niri/niri.md): the main character. My signature productivity setup.
- [Niri Focus Mode](2-desktop/4_niri/niri-focus-mode.md): blocklist + minimal look, for when you actually need to lock in.
- [Hyprland](2-desktop/2_hyprland.md): the essential setup, written in Lua.
- [MangoWM](2-desktop/3_mangowm.md): minimal and straightforward. No drama.
- [Umbriel](2-desktop/5_umbriel.md): the playground. Shaders, animation presets and scratchpads.

## Apps and tools

- [Terminal](4-customization/2_terminal.md): Kitty, Fish, Zsh + Powerlevel10k, Starship, pokefetch and Keyclack.
- [Applications](4-customization/3_applications.md): Neovim, mpv, Yazi, MPD + rmpc, Sonora, Luciole, btop, cava, fastfetch and a Quickshell wallclock.
- [Scripts & Utilities](4-customization/4_scripts-&-utilities.md): the installer, tiling helpers, preset manager and Umbriel menu scripts.

## Project stuff

- [Contributing & Maintenance](6-maintenance/2_contributing-&-maintenance.md): compositor philosophy, how to add things, known quirks and credits.

## Quick facts

| Thing             | Value                                            |
| ----------------- | ------------------------------------------------ |
| License           | GPL-3.0-or-later                                 |
| Installer version | 3.4.0 (`install.sh`)                             |
| Made for          | Arch Linux (or Arch-based distros)               |
| Display server    | Wayland only                                     |
| Desktop shell     | Noctalia v5                                      |
| Compositors       | Niri, Hyprland, MangoWM, Umbriel                 |
| Shells            | Fish + Starship (default) or Zsh + Powerlevel10k |

> [!tip] TL;DR
> `install.sh` checks what you've got, installs what's missing, copies the configs into `~/.config`, applies a Noctalia profile, and then Noctalia repaints everything to match your wallpaper. Arch users get to say they use Arch, and the rest of us get a working desktop.

## Vault notes

- `.obsidian/` holds the vault settings. The active CSS snippet is `docs/.obsidian/snippets/noctalia.css`, which Noctalia generates. The root `.gitignore` ignores `.obsidian/`, so it's just local tooling and not part of the tracked docs.
- Screenshots and demos are in `assets/` at the repo root, outside this vault. Check [Repo Map](2_repository-map#assets/) for the list.

---------

| ← Previous |                                                      Next → |
| :--------- | ----------------------------------------------------------: |
|            | [**Getting Started**](1-getting-started/getting-started.md) |

---