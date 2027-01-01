---
title: Getting Started
aliases:
  - Installation
  - Installer
tags:
  - noctara
  - install
---
# Getting Started

Noctara-Dots assumes three things: Arch Linux (or a close relative), an internet connection, and at least one supported compositor already installed. The installer deliberately does **not** install a window manager for you. Choosing a compositor is a personal decision, like choosing a text editor.

> **⚠️ Read this before running anything**
> 
> `install.sh` copies files into `~/.config`, `~/.local`, and `~/Pictures`, installs packages with `pacman`/AUR, enables the MPD user service, and downloads a few things from GitHub. It backs up files it overwrites to `~/.config-backup-<timestamp>`, but it does not ask for forgiveness for packages. Review the `install.sh` notes if you want the full autopsy.

---

## Requirements

| Requirement                               | Notes                                                                                                                                    |
| ----------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------- |
| Arch-based system                         | The installer checks for `/etc/arch-release` and refuses to run on Ubuntu.                                                               |
| Normal user with `sudo`                   | Refuses to run as root ("Run as your normal user, without sudo"), then asks for your password itself.                                    |
| Internet access                           | Probed over HTTPS against `archlinux.org` and `github.com`. Some networks block DNS probes but allow HTTPS, so it tests with `curl -sI`. |
| A supported compositor                    | `niri`, `Hyprland`, `mango`/`mangowc`, or `umbriel`. Only matching configs are deployed.                                                 |
| `git`, `base-devel`, `curl`               | Needed to bootstrap `yay-bin` and fetch external pieces.                                                                                 |
| Screen at 1366×768 or willingness to edit | Shipped monitor configs target `eDP-1` at `1366x768@60.004`. See After installing.                                                       |

## Install

```bash
git clone https://github.com/deadduck-09/Noctara-Dots.git
cd Noctara-Dots
./install.sh
```

With no arguments, the installer runs a **full auto install**: no prompts (except where `pacman` or `chsh` ask for a password), Fish + Starship as the shell, and every deployable module copied in place.

For the interactive menu:

```bash
./install.sh --menu
```

|Menu option|What it does|
|---|---|
|`1` Full Auto-Install|Runs the full orchestrated install with `AUTO=true`; confirms default to yes.|
|`2` Interactive Mode|Asks before each config module and before the system upgrade / package installs.|
|`3` Restore Backup|Picks a `~/.config-backup-*` directory and copies saved files back.|
|`4` Dry Run|Prints what would happen. No packages, no copies, no service changes.|
|`5` Exit|Leaves without touching anything.|

> **📝 Shell choice in auto mode**
> 
> Auto install picks Fish. You can override it with `NOCTARA_SHELL`: `1` for Zsh + Powerlevel10k, `2` for Fish + Starship (default), `3` to leave your login shell alone. It still reads that variable only in auto mode.

## What the installer does, in order

The orchestrated run is ten steps (`TOTAL_STEPS=10`) and writes a log to `~/.cache/noctara-dots/install.log`.

Before the numbered phases begin, `verify_environment` changes into the script's own directory, rejects root, requires `configs/` and `/etc/arch-release`, and `probe_network` checks HTTPS reachability to `archlinux.org` and `github.com` with `curl -sI`. Then the ten phases run:

1. **Detect window managers** (`phase_validate_env`): scans `configs/*`; for each configured WM (`niri`, `hypr`, `mango`, `umbriel`), marks it deployable only if a matching binary exists (`niri`, `Hyprland`/`hyprland`, `mango`/`mangowc`, `umbriel`). Missing WMs are reported and skipped, not installed.
2. **Update the system:** refreshes `archlinux-keyring` first (a stale keyring is the classic first-update failure), then `pacman -Su`. Interactive mode asks first; auto mode adds `--noconfirm`. Failure is logged and the install continues.
3. **Check for Noctalia:** if `noctalia` is missing, installs `noctalia-git` through the AUR helper (`yay` or `paru`; bootstraps `yay-bin` from the AUR if neither exists).
4. **Inspect dependencies:** walks deployable modules, skips WMs, and looks up `BINARY_MAP`/`PACKAGE_MAP` entries. Missing programs are collected.
5. **Install missing packages:** asks in interactive mode, then tries `pacman -S --needed` first and falls back to the AUR helper. Individual failures are collected, not fatal.
6. **Install Noctara Walls:** pulls the pinned release `.pkg.tar.zst` from GitHub, verifies its SHA-256, and installs it with `pacman -U`. Version and checksum live in `install.sh` (`WALLS_VERSION`, `WALLS_SHA256`).
7. **Deploy configs:** copies each deployable `configs/<module>` to `~/.config/<module>`, then `local/` to `~/.local/` and `Pictures/` to `~/Pictures/`. Also runs `setup_mpd`, `setup_noctalia`, and `setup_icons` (YAMIS).
8. **Shell makeover:** installs and configures the chosen shell (see below).
9. **Signal running apps:** Kitty gets `SIGUSR1`, Waybar gets `SIGUSR2` if running.
10. **Summary:** prints what it installed, already had, skipped, and failed, plus the shell result and log path.

### Shell phase

|Choice|What gets installed|What gets deployed|
|---|---|---|
|Zsh|`zsh`, `git`, `curl`, Oh My Zsh, Powerlevel10k, `zsh-autosuggestions`, `zsh-syntax-highlighting`|`home/.zshrc`, `home/.p10k.zsh`|
|Fish (default)|`fish`, `starship`, `python-pillow`, Pokémon GIFs|`configs/fish` → `~/.config/fish`, `configs/starship.toml` → `~/.config/starship.toml`|
|Keep current|Nothing|Nothing|

Both Zsh and Fish branches try to change the login shell with `chsh` (and fall back to `usermod -s`), appending the shell to `/etc/shells` if needed. If the change fails, the installer logs `shell-change` and tells you to run `chsh -s <shell>` yourself.

> **💡 Zsh users and Starship**
> 
> `configs/starship.toml` is only deployed in the Fish branch. If you pick Zsh and still want Starship, copy it to `~/.config/starship.toml` manually.

### Deployment model and backups

- **Modular merge:** `configs/<module>` is deployed file by file into `~/.config/<module>`. Files that exist in your config but not in the repo are left alone. The installer does not delete anything.
- **Backups only on change:** Before overwriting an existing file, `deploy_file` checks `cmp -s`. If the contents are identical, it does nothing. Otherwise it copies the old file into `~/.config-backup-YYYY-MM-DD-HHMMSS/<home-relative-path>`. Symlinks are copied as-is (`cp -aT`).
- **Plain directories:** Any `configs/<dir>` without a package entry is still copied. That includes `noctalia-presets`, `keyclack`, `xdg-desktop-portal`, and the Noctalia plugin folders. `configs/starship.toml` is a file, not a directory, so the config loop ignores it.
- **Fish is special:** `configs/fish` is excluded from the generic deploy list and only copied in the Fish shell branch.
- **WMs are skipped when absent:** This keeps a Niri user from ending up with a Hyprland config they cannot run. Or an Umbriel config, which is arguably the same thing with more shaders.

### Noctalia settings and the first-run hook

`local/state/noctalia/settings.toml` is not copied verbatim. The installer rewrites occurrences of `/home/gigi/` to `$HOME/` and deploys it to `~/.local/state/noctalia/settings.toml`. It also writes two small helpers:

- `~/.local/bin/noctara-first-run`: runs once when Noctalia starts. It asks `noctalia msg plugins list` for known plugins, reads the plugin IDs listed under `[plugins]` in the state settings, and enables any that are known and still disabled. It logs failures to `~/.cache/noctara-dots/first-run.log`, reloads config, and deletes its own hook.
- `~/.config/noctalia/zz-first-run.toml`: a `[hooks]` file with `started = "~/.local/bin/noctara-first-run"`.

This exists because bundled plugins are installed as files but a fresh Noctalia state may not have them enabled yet. The hook is intentionally forgiving; a missing optional plugin should not leave a hook file behind forever.

> **⚠️ Settings contain personal paths and outputs**
> 
> The profile references `/home/gigi/Pictures/...` paths (rewritten by the installer), an `eDP-1` output, plus `WAYLAND-1`/`WL-1` lockscreen widget entries. Plugin-specific settings such as virtualenv paths (`/home/gigi/.venvs/...`) are only rewritten where the installer's `sed` pattern matches; any other personal path needs a manual edit after install. See Noctalia settings look wrong after install.

### MPD setup

If `~/.config/mpd` exists and `mpd` is installed, the installer creates `~/.local/share/mpd/playlists` and `~/.config/mpd/playlists`, then runs:

```bash
systemctl --user enable --now mpd.service
```

It restarts the service and reports whether it is active. If the service will not start, the log suggests `journalctl --user -u mpd`.

### YAMIS icons

Icons are not stored in the repo. The installer queries the latest commit of `https://github.com/googIyEYES/YAMIS`, downloads `monochrome-icon-theme.tar.gz` for that commit, unpacks it aside first (so a broken download cannot wipe working icons), moves it to `~/.local/share/icons/YAMIS`, and records the commit in `~/.cache/noctara-dots/yamis.commit`. If the commit stamp matches, it skips the download. Finally it refreshes the GTK icon cache and sets `org.gnome.desktop.interface icon-theme` to `YAMIS`. Failure here is non-fatal.

### Pokémon GIFs

The Fish branch downloads Generation V animated sprites (Pokédex 1–649) from the PokeAPI sprites repository into `~/.local/share/poke-gifs`, clears `~/.cache/poke-gif-hues.json` so the picker rescans, and ensures `python-pillow` is installed. This is about 30 MB.

## After installing

1. **Log out and back in.** Wayland sessions read compositor configs at startup, and the new login shell only applies to new sessions.
2. **Check your monitor.** If you are not on `eDP-1` at `1366x768@60.004`, edit the monitors file for your compositor before you start wondering why everything is the wrong shape:
    - Niri: `~/.config/niri/modules/monitors.kdl`
    - Hyprland: `~/.config/hypr/modules/monitors.lua`
    - MangoWM: `~/.config/mango/modules/monitors.conf`
    - Umbriel: `~/.config/umbriel/modules/outputs.toml`
3. **Check the cursor theme.** Configs ask for `Bibata-Original-Classic` (Hyprland asks for `Bibata-Modern-Classic`) and `~/.config/mpd` expects MPD. Install the cursor package if your cursor turns into the dreaded black-and-white tofu rectangle.
4. **Open the summary.** If something failed, the last lines of `~/.cache/noctara-dots/install.log` will tell you exactly which line ended the party. The error trap records exit code, line, and command.
5. **Read the keybindings.** See Keybindings. `Super+T` opening a terminal is a good sign; `Super+T` doing nothing is a sign to check which WM actually started.

## Restore and dry run

### Dry run

Pick option `4` in the menu. `DRY_RUN=true` makes the phases report what they would do:

- No `pacman` calls, no AUR helper build, no file copies, no service enablement.
- Shell config is not touched.
- The summary still lists modules as "installed" (as would-be installs) and prints the log path.

### Restore

Pick option `3` in the menu. The restore function lists `~/.config-backup-*` directories, lets you pick one, then copies back:

- `<backup>/.config/` into `~/.config/`
- `<backup>/.local/` into `~/.local/`
- `<backup>/Pictures/` into `~/Pictures/`
- `<backup>/.zshrc` and `<backup>/.p10k.zsh` into `$HOME`

It does **not** restore `/etc/hosts` (Focus Mode has its own template for that), does not remove packages, does not touch `~/.config/fish` backups if the files were never overwritten, and does not roll back Noctalia's runtime state beyond what was in `~/.local`.

> **💡 Restore is a copy, not a swap**
> 
> Files added by Noctara-Dots that did not exist before are not removed by restore; only overwritten files are brought back. If you want a true clean slate, remove the new config directories first, then restore the backup.

## Manual installation

If running a script from the internet is not your idea of a good time (fair), the manual route is:

1. Install the packages listed in `BINARY_MAP`/`PACKAGE_MAP` in Package maps.
2. Copy the directories under `configs/` you want into `~/.config/`.
3. Copy `local/` and `local/share/fonts/` into `~/.local/`; copy `Pictures/` into `~/Pictures/`.
4. Copy `local/state/noctalia/settings.toml` to `~/.local/state/noctalia/settings.toml`, replacing `/home/gigi/` with your home path.
5. Apply the shell config of your choice from `configs/fish` + `configs/starship.toml`, or `home/.zshrc` + `home/.p10k.zsh`.
6. Install the `noctara-walls` release and YAMIS icons if you want the wallpaper picker and icon set shown in the screenshots.

## Related notes

- Repository Map for the exact module-to-destination table.
- Scripts & Utilities for installer internals and helper scripts.
- Troubleshooting when the first login is quieter than expected.
- Theming for what happens after Noctalia starts repainting your configs.

> **💬 On backups**
> 
> There are two kinds of sysadmins: those who back up, and those who have not lost a config yet. `~/.config-backup-*` is the first kind, in spirit. `rm -rf` is forever; `cp -a` is a courtesy.

---

| ← Previous            |                                        Next → |
| :-------------------- | --------------------------------------------: |
| [**Home**](README.md) | [**Compositors**](2-desktop/1_compositors.md) |

----
