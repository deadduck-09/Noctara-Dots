---
title: Troubleshooting
aliases:
  - FAQ
  - Fixes
tags:
  - noctara
  - troubleshooting
---
# Troubleshooting

Most problems in a rice like this come from three sources: the installer skipped something, a personal path or output name from the maintainer's laptop does not match yours, or a compositor feature is newer than the version you have. The notes below start with the boring causes.

> [!tip] First three commands
> ```bash
> tail -n 60 ~/.cache/noctara-dots/install.log   # what the installer actually did
> tail -n 40 ~/.cache/noctara-dots/first-run.log # plugin enablement hook
> command -v niri Hyprland mango umbriel noctalia # what is actually installed
> ```
> If the installer ran, the log is the first place to look. The error trap writes the exit code, line, command, and a hint there.

## Installation problems

### "This installer only supports Arch Linux"

`install.sh` checks for `/etc/arch-release`. On derivatives that do not ship that file, the check refuses to run. The script is written around `pacman`, `archlinux-keyring`, and Arch package names, so bypassing the check is not recommended unless you are prepared to translate package names yourself.

### Running as root

The script refuses root on purpose. Run it as your normal user; it calls `sudo` only where needed (keyring refresh, package installs, `pacman -U`, Focus Mode hosts updates). A single sudo timestamp is kept alive during the run.

### Network probe fails

`probe_network` uses `curl -sI` against `archlinux.org` and `github.com`. Captive portals, corporate TLS interception, or a proxy that blocks HEAD requests can trip it. Bring the machine online and rerun; the probe happens before anything is modified.

### `yay-bin` build fails

When neither `yay` nor `paru` is installed, the installer clones `yay-bin` from the AUR and runs `makepkg`. That requires `git`, `base-devel`, and a writable build directory. Check the log for the exact failure; installing `base-devel` and rerunning usually fixes it. You can also install `yay` or `paru` manually first and the bootstrap is skipped.

### A package "failed" but the desktop mostly works

Missing-package failures are collected per package and are not fatal. Common ones:

| Failure | Likely cause | Fix |
| --- | --- | --- |
| `noctalia-git` | AUR helper missing or AUR down | Install `yay`/`paru`, then `yay -S noctalia-git` |
| `sonora-bin` | AUR package renamed or unavailable | Check the current AUR name and `PACKAGE_MAP` in `install.sh` |
| `rmpc` | Package location changed (repo vs AUR) | `pacman -S rmpc` or `yay -S rmpc` |
| `noctara-walls` | GitHub release download or SHA mismatch | Check network/proxy; verify `WALLS_VERSION` and `WALLS_SHA256` still match the release |
| YAMIS icons | GitHub raw download failed | Rerun `./install.sh`; the icon step is non-fatal |

### Not sure what will happen

Use `./install.sh --menu` and choose `4` (Dry Run). It walks the phases, prints "Would install / Would copy" messages, and changes nothing. It still verifies the environment and probes the network.

## After login

### The screen is the wrong resolution or everything is offset

All four compositors assume `eDP-1` at `1366x768@60.004`. Edit the monitor files listed in [Getting Started](1-getting-started/getting-started.md) --> After installing, or use the appropriate tool (`niri msg output`, `hyprctl monitors`, etc.) to identify your real output name and mode first.

### The bar or panels never appear

Check that Noctalia started. From a TTY or another terminal:

```bash
noctalia msg plugins list
```

If that fails, Noctalia is not running or not reachable. Look at how your compositor starts it (`autostarts.kdl`, `autostarts.lua`, `autostarts.conf`, or `general.toml`), verify the `noctalia` binary exists, and start it manually in a terminal to see the error. If the binary exists but exits immediately, check whether it matches the v5 settings schema (`config_version` in the state file); an older Noctalia will not understand `~/.local/state/noctalia/settings.toml`.

### Noctalia settings look wrong after install

The shipped profile is personal: it contains an `eDP-1` output, `WAYLAND-1`/`WL-1` lockscreen entries, `/home/gigi/Pictures/...` paths, plugin settings with `/home/gigi/.venvs/...`, a font named `Minecraft`, and an avatar path.

- The installer rewrites the literal prefix `/home/gigi/` to your `$HOME/` in `local/state/noctalia/settings.toml` before deploying.
- It does **not** rewrite `/home/gigi/...` inside other files (for example `configs/sonora/settings.toml`'s library folder or Fish's `PATH` lines), nor any path that does not start with that exact string.
- Output-specific lockscreen widget configs and bar behavior on a different monitor count may look odd. Open Noctalia Settings and adjust monitors/widgets.
- The Minecraft font is bundled and deployed with `local/share/fonts/minecraft/`. If text falls back to a default font, run `fc-cache -f` and log out/in, or check `fc-list | grep -i minecraft`.

Search for stale paths:

```bash
grep -R '/home/gigi' ~/.config ~/.local/state/noctalia 2>/dev/null
```

Edit hits in `~/.local/state/noctalia/settings.toml` while Noctalia is not running, or use its Settings UI.

### Plugins do not appear

Noctara-Dots has two plugin generations and two locations:

1. **Local Luau plugins** deployed to `~/.local/share/noctalia/plugins/` (`gifi`, `layout-picker`, `novel`). Their source is declared in `[plugins]` as the `plugins` source pointing at `~/.local/share/noctalia/plugins`.
2. **QML plugins** under `~/.config/noctalia/plugins/` (catwalk, clipper, dns-switcher, etc.) from an older plugin API generation. Current Noctalia may not load these depending on version.

The installer's `noctara-first-run` hook enables IDs from `[plugins].enabled` that Noctalia reports as known and disabled, then deletes its hook. Check:

- `noctalia msg plugins list` — is the plugin ID listed at all?
- `cat ~/.cache/noctara-dots/first-run.log` — did enabling fail?
- Is `[plugins].sources` in `~/.local/state/noctalia/settings.toml` pointing at `~/.local/share/noctalia/plugins`? The best check is usually with no program open; if the source is wrong, fix it with the UI or stop Noctalia and edit with `sed`.
- The first-run hook runs only at Noctalia start and removes itself. If you installed the files after Noctalia was already running, either enable the plugin in Settings → Plugins or run `noctalia msg plugins enable <id>` manually.

It is always DNS, or a plugin ID. If a keybind still does nothing:

- Check the exact panel ID in the keybind (`local/gifi:search`, `gigi/novel:reader`, `deadduck-09/manga:reader`, `gigi/manga:reader`, `me/layout-picker:picker`, etc.) against what `noctalia msg plugins list` reports.
- Manga reader IDs differ between compositors (`deadduck-09/manga` in Niri/Umbriel, `gigi/manga` in Hyprland). The repo does **not** include a manga plugin, so unless it arrives from the official/community plugin sources, the bind will fail. *a mistake from my (gigi's) side will be fixed as soon as I get time*
- Novel (`gigi/novel`) needs `python3`, `python-curl-cffi`, and `python-pillow`, and its Python interpreter setting in the state file points at `/home/gigi/.venvs/novel/bin/python` (prefix-rewritten to your home). Either create that virtualenv with those packages or change the plugin setting to a Python that has them. Without it, the backend on port 5151 fails to start.
- Gifi needs `curl`, `wtype`, and ImageMagick (`magick` or `convert`), plus API keys for GIPHY/KLIPY if you want GIF search (the keys ship empty). Emoji, kaomoji, and maths work offline.
- If the layout picker does nothing in Umbriel, check that `me/layout-picker` is known and that `configs/umbriel/modules/layout.toml` still has `#@` picker cards.

### Templates are not updating

Noctalia renders templates from `[theme]` settings. "Templates are not updating" is usually one of:

1. **The template is disabled or not listed.** Check the builtin/community template lists in `~/.local/state/noctalia/settings.toml` under `[theme]`. A template can exist in Noctalia while not being in your enabled list.
2. **The target app is not configured to read the generated file.** Examples: kitty must `include themes/noctalia.conf`; `current-theme.conf` is not read; Yazi must set `flavor = "noctalia"`; btop sets `color_theme = "noctalia"`; cava sets `theme = "noctalia"`. fastfetch key colors are hardcoded in its main config even though `themes/noctalia.jsonc` updates.
3. **A user template points at a file that does not exist.** `configs/noctalia/wallcarousel.toml` references `/home/gigi/.config/quickshell/wallcarousel/colors.template.json` and the repo does not ship that directory. Similarly `templates.toml` registers `noctara_web` pointing at `templates/noctara-web.json`, which is not present. Remove or fix those template files if they throw errors or do nothing.
4. **The color snapshot in git is stale by design.** The palette families differ between files (purple for kitty/hypr/mango/luciole, green for Niri/Umbriel, warm orange for the checked-in Neovim matugen). Noctalia overwrites generated files on wallpaper/theme changes; editing generated files by hand will not stick.
5. **The render needs a nudge.** Change the wallpaper or toggle light/dark in Noctalia, run `noctalia msg config-reload`, then reload the app (`killall -SIGUSR1 kitty`, restart Neovim, etc.).
6. **Wallclock template:** the QML widget reads colors from `~/.cache/wallclock/colors.json`, produced by `configs/noctalia/wallclock.toml` from `templates/wallclock.json`. If that file is missing, confirm the user template was deployed to `~/.config/noctalia/` (the installer copies `configs/noctalia` including `wallclock.toml` and `templates/`). If the clock is in fallback colors, check the `[theme.templates.user]` table loaded by Noctalia (`noctalia msg config-reload` after deploying).

### Wallpaper picker says nothing found

`noctara-walls show ~/Pictures/Wallpapers/` opens the Noctara Walls picker on that directory. The repo ships only two images (`focus.jpg`, `noctara-wall.png`). Add your wallpapers to `~/Pictures/Wallpapers/` and relaunch some good wallpaper can be found in [FireWalls](https://github.com/deadduck-09/FireWalls/tree/main/Desktop/Wallpapers/Best-Collection)

## Compositor-specific

### Niri: config fails to load

- Blur requires Niri 26.04 or newer. On older builds, comment out the `blur { … }` block in `modules/decorations.kdl`.
- `bin/focus.kdl` is included unconditionally; the file always exists, either as a comment or the Focus ruleset.
- Validate by running `niri validate -c ~/.config/niri/config.kdl` (or just start Niri and read its stderr). Config reload can also be triggered with `niri msg action load-config-file` after edits.

### Focus Mode will not toggle

Check, in order:

1. **State file:** `ls $XDG_RUNTIME_DIR/niri-focus-mode`. If it exists but the desktop looks normal, the script thought it was disabling but failed partway; run `toggle-focus.sh --reset` (also runs at Niri startup).
2. **Sudo:** the script runs `sudo apply-hosts.sh enable|disable`. If passwordless sudo is not configured, this may prompt on the terminal or fail silently (the script tolerates failure). Test with `sudo ~/.config/niri/bin/apply-hosts.sh enable` and then disable.
3. **Noctalia TOML edits:** if Noctalia's schema moved keys, the Python regex may no longer find `[shell.animation]` or `[wallpaper.automation]`. Focus Mode still hides the bar and reloads Niri, but animations/wallpaper automation may remain as they were. Inspect the state file.
4. **Script permissions:** `~/.config/niri/bin/toggle-focus.sh` must be executable (`chmod +x`). The installer copies permissions, but a manual copy might not.
5. **Keybind conflict:** confirm `Super+Alt+F` is not grabbed by Noctalia or another app.
6. **Hosts file surprise:** remember `apply-hosts.sh disable` restores `hosts.template`, including its hardcoded `archlaptop` hostname line, and discards any custom `/etc/hosts` entries. Fix `hosts.template` before use.

### Windows open at the wrong width

Niri autostarts both `apps.sh` and `tiling.sh`, which implement the same tiling helper. `apps.sh` is actually two compact copies concatenated (the second shebang is a comment mid-file), so together they run three `niri msg --json event-stream` listeners that all set widths on window events. If you see inconsistent widths or want fewer processes, remove the `apps.sh` line from `modules/autostarts.kdl` and keep `tiling.sh`. Also check that `jq` is installed; the helpers depend on it and fail quietly without it.

### Hyprland: config errors

This config uses the Lua API (`require`, `hl.config`, etc.). If Hyprland reports unknown syntax or ignores the config, your Hyprland build lacks Lua config support. Update Hyprland, or port the modules back to `hyprland.conf` syntax. Also check that `noctalia.lua` exists; `hyprland.lua` requires it at the end.

### Hyprland: `gigi/manga:reader` or `gigi/novel:reader` missing

Hyprland uses `gigi/manga` while Niri and Umbriel use `deadduck-09/manga`. Check `noctalia msg plugins list` and update the keybind IDs in `modules/keybinds.lua` to whichever IDs actually exist. *again a mistake from my side will be fixed soon sorry*

### MangoWM launches Thunar or Spotify instead of Luciole or Sonora

That is what `configs/mango/modules/keybinds.conf` currently says. It is a leftover from the pre-Luciole/Sonora era. Edit `SUPER,E` and `SUPER,M` to `luciole` and `sonora` if you want the advertised defaults. MangoWM also uses the Noctalia wallpaper panel and `/emo ` launcher instead of `noctara-walls` and Gifi.

### Umbriel: layout picker or animation menu not applying

- Both scripts validate config before reload. If validation fails they roll back and notify you. Run `umbriel config validate` to see the error.
- `anim-menu.sh` warns if `config.toml` contains an `[animation]` table, because direct config overrides included modules and presets. Keep animation settings in `modules/`.
- `shader-menu.sh` regenerates `shaders/local/fun/effect.toml`; if you added a shader with a weird filename or no `vec4 screen/cursor/window(...)` entry point, it is skipped with a message.
- `layout-menu.sh` uses `noctalia dmenu`; `configs/umbriel/bin/layout-menu.sh` is not bound by default. The graphical picker (`Ctrl+Mod+L`) requires the `me/layout-picker` plugin to be enabled and needs the `#@` comment cards in `modules/layout.toml`.
- Scratchpad `music` hides Sonora when empty and is modal; if `Mod+M` appears to do nothing, check whether Sonora is already assigned to the scratchpad or failed to start.

## Applications

### Hardcoded personal paths

Search and replace anything that does not match your machine:

```bash
grep -RIn '/home/gigi' ~/.config/fish ~/.config/sonora ~/.local/state/noctalia 2>/dev/null
```

Known hits in the repo:

- `local/state/noctalia/settings.toml` — heavily uses `/home/gigi/...`; the installer prefix-rewrites it when deploying, but plugin settings that reference paths may still point at a nonexistent venv until you fix or recreate it.
- `configs/fish/config.fish` — `set -gx PATH "/home/gigi/.local/bin" $PATH` and `fish_add_path /home/gigi/.opencode/bin`. Fish is deployed verbatim; fix after install.
- `configs/sonora/settings.toml` — library folder `/home/gigi/Music`.
- `configs/noctalia/wallcarousel.toml` — `/home/gigi/.config/quickshell/wallcarousel/...` user template.
- `configs/kitty/themes/matugen.conf`? No paths; but `configs/niri/bin/hosts.template` has the hostname `archlaptop`.
- `configs/noctalia/palettes/wallpaper-carousel.json` — likely samples only; check if you use it.

### MPD does not start or has no music

```bash
systemctl --user status mpd
journalctl --user -u mpd -n 50
```

Common causes: `~/Music` missing or empty (create it), MPD data directories missing (the installer's `setup_mpd` creates them, but only if `~/.config/mpd` and the `mpd` binary existed at install time), or the PipeWire output failing. Run `mpd --no-daemon --stdout` in a terminal to see the startup error directly. In rmpc, `:connect` should point at `127.0.0.1:6600`.

### rmpc visualizer is flat

The cava block in `rmpc` reads `/tmp/mpd.fifo`, which only receives audio if `mpd.conf` defines the fifo audio output and MPD is playing. Also ensure only one process consumes `/tmp/mpd.fifo` at a time; a leftover cava instance can steal samples.

### Sonora library is empty

The library folder in `~/.config/sonora/settings.toml` is `/home/gigi/Music`. Change it to your music directory (or symlink your library there) and rescan/restart Sonora. Sonora also expects the PipeWire stack like everything else.

### Yazi icons or previews are broken

Yazi needs `file`, optionally `ffmpegthumbnailer`/`pdftoppm` for previews, and a terminal that supports graphics (Kitty with `kitten icat`, which Yazi uses for image previews). If `theme.toml` references flavors and the flavor files are missing, the installer copies `configs/yazi` recursively so they should be present; check `~/.config/yazi/flavors/noctalia.yazi/flavor.toml`.

### File pickers ignore Luciole

Portal preference files are read by `xdg-desktop-portal` at session start. After deploying `configs/xdg-desktop-portal`, log out and back in (or restart the portal services). Ensure Luciole is installed; the fallback is GTK. Hyprland's portal config uses `default=hyprland;gtk`, while Niri's uses `default=gnome;gtk` plus gnome-keyring for secrets.

### Pokefetch shows plain fastfetch

`poke-pick` falls back to plain fastfetch (`fastfetch --logo none`) when:

- `~/.local/share/poke-gifs` has no GIFs (the Fish branch of the installer downloads them; check the log),
- the terminal is too narrow/short for the 22×10 box plus 44 info columns,
- cursor measurement fails (e.g., not a real terminal or unusual multiplexer),
- `kitten` is not on `PATH` or Kitty isn't the terminal.

Run `poke-pick --debug` in Kitty to see why. Delete `~/.cache/poke-gifs-boxed` and `~/.cache/poke-gif-hues.json` to force a rebuild if sprites look stale or colors are wrong after changing themes.

### Quickshell wallclock is missing or in the wrong place

The widget must be started with `qs -p ~/.config/quickshell/wallclock`. Niri, Hyprland, and Umbriel do this at startup; MangoWM does not. Check `qs --version`, make sure `quickshell` is installed, and run the command manually from a terminal to see errors. The widget positions itself using wallpaper analysis and `settings.json`; if it hides behind windows or the bar, check `inset` and `marginFrac` in `shell.qml`. If the clock shows fallback colors, check the Noctalia `wallclock` user template output at `~/.cache/wallclock/colors.json`.

## Restoring a backup

Choose `./install.sh --menu` → `3` Restore Backup, then pick a `~/.config-backup-*` directory. Remember:

- It copies `.config`, `.local`, `Pictures`, `.zshrc`, and `.p10k.zsh` back only if those paths exist in the backup.
- New files the installer added are not removed.
- Packages are not uninstalled; the MPD user service stays enabled.
- `/etc/hosts` is not part of the backup; use `sudo ~/.config/niri/bin/apply-hosts.sh disable` or edit it by hand.

If you need a truly clean slate: back up anything new you want, remove the config directories you want reset (`~/.config/niri`, `~/.config/kitty`, etc.), restore, then log out and back in.

## When all else fails

1. Check the compositor's own logs: start it from a TTY to see stderr (`niri --session` or `Hyprland` / `umbriel` directly), or check the journal for your display manager.
2. Disable Focus Mode if active: `~/.config/niri/bin/toggle-focus.sh --reset` (or remove `$XDG_RUNTIME_DIR/niri-focus-mode` and reload Niri).
3. Compare your `~/.config` with `configs/` in the repo. Because deployment is a per-file merge, you may have a stale file left over from an older install.
4. Ask with details: compositor, `pacman -Q` versions of the compositor/Noctalia, the install log excerpt, and what you expected versus saw. "It does not work" is not a bug report; "Umbriel logs `unknown field …` after updating" is.

---
