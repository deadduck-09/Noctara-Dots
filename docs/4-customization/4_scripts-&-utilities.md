---
title: Scripts & Utilities
aliases:
  - Scripts
  - Installer Internals
tags:
  - noctara
  - scripts
---
# Scripts & Utilities

Everything that does work rather than hold settings: the Noctalia layout preset tool, the Pokémon picker, and the helper scripts bundled with Niri and Umbriel.

## Noctalia-preset.py

`local/bin/noctalia-preset.py` is deployed to `~/.local/bin/` and manages Noctalia layout presets stored in `~/.config/noctalia-presets/`. It supports Noctalia v5 (`~/.local/state/noctalia/settings.toml`) and falls back to v4's `~/.config/noctalia/settings.json` if `noctalia` is not on `PATH`.

Usage:

```text
noctalia-preset.py save NAME   # store current layout as NAME
noctalia-preset.py menu        # pick a preset in the launcher (noctalia dmenu)
noctalia-preset.py             # switch to the next preset, sorted by name
```

Behavior:

- **Presets never include plugin data.** `split()` separates `[plugins]` and `[plugin_settings]` tables (top-level keys) from layout tables. When switching, the current plugin config is merged back into the selected layout and written atomically (temp file + `os.replace`) so Noctalia never reads a half-written file. That is how `configs/noctalia-presets/*.toml` stay plugin-agnostic.
- **Validation before writing:** the merged TOML/JSON is parsed with `tomllib`/`json.loads` first; a broken result is never installed.
- **`backup` is reserved.** Before every switch, the outgoing layout is saved to `backup.toml` (or `backup.json`). You cannot `save backup`.
- **`current`** stores the active preset name, used for the next-preset cycle and for checkmarks? The menu script does not add checkmarks; it just lists all names and the launcher handles selection. Escape/typed-invalid input cancels silently. The next-preset mode cycles through sorted names and wraps around.
- **`.lock`** is an `flock` lock file in the preset store; a second invocation while one is running exits immediately. Rapid double-presses of `Super+Alt+N` are ignored rather than racing.
- **Cleanup:** on startup it strips accidentally saved plugin data from older preset files.
- **Notification:** after switching, it sends `notify-send -a Noctalia "Layout changed" <name>` if `notify-send` is available.
- The installer copies the shipped presets (`Default`, `Noctalia-Default`, `Minimal`, `No-Bar`, `Caelestia`, `Capsules`, `End-4`, `Island`, `backup.toml`, `current`, `.lock`) to `~/.config/noctalia-presets/`. `backup.toml` is the previous layout; `current` begins as `Default`.

> [!tip] Saving your own layout
> Fish alias `np` runs `noctalia-preset.py save`; call `np my-layout` to snapshot the current bar and layout. Settings that live under `[plugins]` stay live, so two presets can share the same plugin configuration.

## poke-pick

`local/bin/poke-pick` is the Pokémon sprite picker described under [Terminal](4-customization/4_scripts-&-utilities) --> Pokefetch. It uses Pillow to scan GIF hues, matches them to Kitty's Noctalia theme, composites the sprite into a 22×10 character box, draws it with `kitten icat`, and overlays fastfetch text with a matching blank logo. `--debug` prints selection details to stderr. It falls back to plain fastfetch (`--logo none`) when the terminal is too small or no sprites exist.

---

| ← Previous                                            |                                       Next → |
| :---------------------------------------------------- | -------------------------------------------: |
| [**Applications**](4-customization/3_applications.md) | [**Keybinds**](5-reference/1_keybindings.md) |

---

