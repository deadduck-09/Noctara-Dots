---
title: Niri Focus Mode
aliases:
  - Focus Mode
tags:
  - noctara
  - niri
  - feature
---
# Niri Focus Mode

Focus Mode is Niri's answer to "I need to work, not scroll." One keybind (`Super+Alt+F`) puts the desktop into a deliberately boring state: animations off, blur off, no shadows, tighter gaps, no bar, no desktop widgets, a neutral wallpaper, an opaque kitty, and a hosts-file blocklist for a handful of distracting sites. Toggling it again restores what was there before.

It is implemented entirely by `configs/niri/bin/toggle-focus.sh`, deployed to `~/.config/niri/bin/`. There is no daemon and no state beyond a couple of files in `$XDG_RUNTIME_DIR`.

## The moving parts

| Path                                              | Role                                                                                                                                 |
| ------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| `configs/niri/bin/toggle-focus.sh`                | Main toggle; `--reset` clears state at compositor startup                                                                            |
| `configs/niri/bin/focus.kdl`                      | Included by `config.kdl`. Normally just a comment; Focus Mode replaces it with the ruleset below                                     |
| `configs/niri/bin/focus-rules.kdl`                | Focus Mode rules: animations off, blur off, backdrop placement off, window blur off, opacity 1.0, gaps 4, border width 1, shadow off |
| `configs/niri/bin/apply-hosts.sh`                 | Rewrites `/etc/hosts` from `hosts.template`, adding the blocklist between `0.0.0.0` and `::` entries                                 |
| `configs/niri/bin/hosts.template`                 | The clean hosts file to restore when Focus Mode is off                                                                               |
| `configs/niri/bin/blocklist.txt`                  | Domains to block                                                                                                                     |
| `~/.local/state/noctalia/settings.toml`           | Edited in place by Python regex to flip `[shell.animation].enabled` and `[wallpaper.automation].enabled`                             |
| `~/.config/kitty/focus.conf`                      | Overrides kitty opacity while Focus Mode is on (`background_opacity 1.0`)                                                            |
| `$XDG_RUNTIME_DIR/niri-focus-mode`                | Presence file that marks Focus Mode active                                                                                           |
| `$XDG_RUNTIME_DIR/niri-prev-wallpaper`            | Saves the wallpaper path so it can be restored exactly                                                                               |
| `~/Pictures/Wallpapers/focus.jpg`                 | Focus Mode wallpaper (shipped in `Pictures/Wallpapers/`)                                                                             |

## Enabling Focus Mode

When `Super+Alt+F` runs and the state file does not exist:

1. Copies `focus-rules.kdl` over `focus.kdl`. The live Niri config now has animations off, blur off, shadows off, squared opaque windows, gaps 4, and border width 1. The Noctalia bar/dock/panel layer rules stay, but blur on them is disabled as well.
2. Writes `background_opacity 1.0` to `~/.config/kitty/focus.conf`.
3. Runs `sudo apply-hosts.sh enable`. The script builds a temporary hosts file from `hosts.template`, appends the blocklist, and installs it at `/etc/hosts`.
4. Disables Noctalia animations by rewriting `[shell.animation] enabled = false` in the live state file.
5. Uses `noctalia msg` to save the current wallpaper path, reload config, hide bars (`bar-hide`), hide desktop widgets (`desktop-widgets-hide`), and set `~/Pictures/Wallpapers/focus.jpg`.
6. Writes the runtime state file, loads the new Niri config (`niri msg action load-config-file`), signals running kitty instances with `SIGUSR1` so they reread `focus.conf` and the theme include, and sends a `Focus Mode Enabled` notification through `notify-send`.

## Permissions

> [!WARNING] **Focus Mode needs sudo**
> 
> Step 3 of Enabling Focus Mode runs `sudo apply-hosts.sh enable`. If your account cannot use sudo and there is no working polkit/terminal prompt, the command is allowed to fail (`|| true` in the script), which means Focus Mode still enables visually but the blocklist is not applied. The rest of the state is written normally. Check `/etc/hosts` if the blocklist seems optional.

## Disabling Focus Mode

Running `Super+Alt+F` again (or Niri starting with `--reset`) reverses the stack:

1. Empties `focus.kdl` back to a comment and writes an empty/comment `focus.conf`, so kitty returns to `background_opacity 0.95` from `kitty.conf`.
2. Removes the state file.
3. Runs `sudo apply-hosts.sh disable`, restoring `/etc/hosts` from `hosts.template` (the template, not a backup of whatever you had before; see the blocklist quirks below).
4. Re-enables Noctalia animations.
5. Reloads Noctalia config, shows the bar and desktop widgets, and restores the saved wallpaper path if it still exists, else asks Noctalia for `wallpaper-next`.
6. Reloads Niri config and signals kitty.
7. Sends a `Focus Mode Disabled` notification.

At Niri startup `toggle-focus.sh --reset` performs the same cleanup unconditionally. That means a crash or power loss during Focus Mode does not leave your `/etc/hosts` modified forever.

## The /etc/hosts blocklist

`apply-hosts.sh enable` copies `hosts.template`:

```text
# Standard /etc/hosts template
127.0.0.1   localhost
::1         localhost
127.0.1.1   archlaptop.localdomain archlaptop
```

Then appends `# --- Niri Focus Mode Blocklist ---` and each non-comment entry from `blocklist.txt` twice: once bound to `0.0.0.0` and once to `::`. Current entries cover Instagram, Reddit (including `old.reddit.com`), X/Twitter.

> [!CAUTION] **Two quirks in the shipped blocklist**
> 
> - `hosts.template` hardcodes `127.0.1.1 archlaptop.localdomain archlaptop`. On any machine with a different hostname, Focus Mode's "restore" writes the wrong hostname into `/etc/hosts`. Update `hosts.template` to match your host before relying on it.
> 
> Also note that `apply-hosts.sh disable` always restores the template, so any custom entries you had added to `/etc/hosts` outside Noctara-Dots (Docker, local dev hosts, etc.) are lost when Focus Mode toggles or Niri resets. Keep a backup or extend `hosts.template`.

DNS-based blocking also only covers clients that consult `/etc/hosts` normally; browsers with DNS-over-HTTPS enabled may bypass it. It is a speed bump, not a firewall.

Editing `[shell.animation]` and `[wallpaper.automation]` directly is a deliberate shortcut: Noctalia v5 stores settings in TOML, and the script uses a small regex in `python3` rather than a settings API. If Noctalia changes its schema or the keys move, the regex simply does not match. The helper catches everything and no-ops, so Focus Mode still works minus that adjustment. Check the TOML keys after major Noctalia updates.

## Files to tweak

- **Blocklist:** edit `configs/niri/bin/blocklist.txt` (or `~/.config/niri/bin/blocklist.txt` after deployment), then toggle Focus Mode or rerun `sudo ~/.config/niri/bin/apply-hosts.sh enable`.
- **Hosts template:** fix the `127.0.1.1` line to match your machine, or replace it with your distro's `/etc/hosts` content.
- **Focus wallpaper:** replace `~/Pictures/Wallpapers/focus.jpg`.
- **Focus look:** edit `configs/niri/bin/focus-rules.kdl`; it is a complete Niri snippet, re-included on reload. Keep in mind `focus.kdl` is overwritten from it on every enable.
- **Keybind:** change the `Super+Alt+F` binding in `configs/niri/modules/keybinds.kdl`.

---

| ← Previous                           |                                  Next → |
| :----------------------------------- | --------------------------------------: |
| [**Niri**](2-desktop/4_niri/niri.md) | [**Hyprland**](2-desktop/2_hyprland.md) |

---