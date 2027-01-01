---
title: Umbriel
aliases:
  - Umbriel Config
tags:
  - noctara
  - compositor
  - umbriel
---
# Umbriel

Umbriel is the showcase edition: the place where visual experiments land first. Its TOML configuration includes a scrolling-first layout that can switch between several layouts, animation presets with a menu, screen/cursor/window shaders with their own menu, scratchpads, a layout picker plugin, live window blur, and a single-window tiling helper. If it can be made to look interesting, it is probably here.

> [!IMPORTANT] **Order matters**
> 
> `configs/umbriel/config.toml` only contains includes. Its comment is explicit: anything set directly there overrides modules, and later includes override earlier ones. The last includes are the overrides: pointer-smear cursor shader and `modules/anim_preset.toml`. Keep that ordering in mind when adding effects.

## Include graph

```toml
[include]
files = [
  "modules/input.toml",
  "modules/outputs.toml",
  "modules/env.toml",
  "modules/general.toml",
  "modules/layout.toml",
  "modules/appearance.toml",
  "modules/effects.toml",
  "modules/animations.toml",
  "shaders/community/animation/old-tv/effect.toml",
  "shaders/local/fun/effect.toml",
  "modules/layer-rules.toml",
  "modules/overview.toml",
  "modules/window-rules.toml",
  "modules/scratchpads.toml",
  "modules/keybinds.toml",
  "shaders/community/cursor/pointer-smear/effect.toml",
  "modules/anim_preset.toml",
]

[include.optional]
files = ["noctalia.toml"]
```

`noctalia.toml` is the Noctalia-generated palette and is optional so the config still loads if Noctalia has not generated it yet.

## Modules

| File                          | What it controls                                                                                                                                                                                                        |
| ----------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `modules/input.toml`          | Numlock on, tap/DWT/natural scroll, four-finger gestures up = overview / down = overview spread, focus-follows-mouse `always`, hover does not raise, cursor Bibata-Original-Classic 24, follows focus and warps on open |
| `modules/outputs.toml`        | `eDP-1` at `1366x768@60.004`, `[0,0]`, scale 1.0, normal transform                                                                                                                                                      |
| `modules/env.toml`            | Qt6ct, Wayland-first SDL, cursors, lid close → `noctalia msg session lock-and-suspend`, screenshot behavior, screencast dynamic confirmation off                                                                        |
| `modules/general.toml`        | XWayland on, cheatsheet off at startup, autostart list (Noctalia, `mpd-mpris`, polkit agent, Quickshell wallclock, `tiling.sh`)                                                                                         |
| `modules/layout.toml`         | Layout mode, picker cards, scrolling/dwindle/master/stacking/tab defaults, tab bar appearance                                                                                                                           |
| `modules/appearance.toml`     | No CSD, border 2, outer border 0, corner radius 0, smooth corner shape, shared shadow (softness 30, y 5), blur (2 passes, radius 3, noise 0.03, optimized)                                                              |
| `modules/effects.toml`        | Cursor effect active: `cursor.pointer-smear`; `in_capture = true`                                                                                                                                                       |
| `modules/animations.toml`     | Base animation timings: popin open/close, spring moves/resizes, slide workspaces, scrolling/overview springs, layer fade                                                                                                |
| `modules/anim_preset.toml`    | Override slot. Normally a comment ("No preset active"); replaced by `anim-menu.sh` with a preset                                                                                                                        |
| `modules/anim_crossfade.glsl` | Crossfade used by animation presets that sample incoming/outgoing frames                                                                                                                                                |
| `modules/layer-rules.toml`    | Noctalia surface blur rules, window switcher blur, notification capture, wallpaperCarousel plugin blur                                                                                                                  |
| `modules/overview.toml`       | Zoom 0.5, wallpaper behind overview, carousel window switcher (MRU, current workspace only), hot corner disabled                                                                                                        |
| `modules/window-rules.toml`   | Global live blur + opacity 0.975, Helium xray blur + maximize, Noctalia settings/Umbriel share/shortcut floating sizes, PiP bottom-right floating, notification toasts pinned bottom-right                              |
| `modules/scratchpads.toml`    | `stash` scratchpad and `music` scratchpad (`sonora`, modal, hidden when empty, master layout); Sonora windows go to `music`                                                                                             |
| `modules/keybinds.toml`       | Full keymap. See [Keybindings](5-reference/1_keybindings)                                                                                                                                                               |
| `noctalia.toml`               | Generated colors for borders, overview, tabs, title bars, and scratchpad windows                                                                                                                                        |

## Layout and the picker cards

Umbriel's `layout.toml` starts with `#@` comment lines. These are the data source for the **Layout Picker** plugin (`me/layout-picker`, panel 760×300, bound to `Ctrl+Mod+L`). Each visible `#@` line defines a preview card:

```text
#@ Scrolling   | A row that moves along  | mode=scrolling scrolling.default_extent_fraction=0.5 gap=5
#@ Dwindle     | Splits repeatedly       | mode=dwindle gap=5
#@ Master      | Main on the left        | mode=master position=left master.default_width_fraction=0.5 gap=5
#@ Center Tile | Main between stacks     | mode=master position=center master.default_width_fraction=0.5 gap=5
#@ Tabs        | Tabbed focused area     | mode=master position=left master.default_width_fraction=0.5 gap=5 tabs=true
#@ Stacking    | Floating windows        | mode=stacking
```

A commented block below holds extra examples (Gaming, Study, Focus, Mirrored) that you can promote to `#@` lines. Field semantics:

- `mode` sets `[layout].mode`.
- `position` sets `[layout.master].position`.
- Dotted keys such as `master.default_width_fraction` or `scrolling.default_extent_fraction` map into `[layout.master]` / `[layout.scrolling]`
- A bare key sets `[layout].<key>`.
- `Name | hint | key=value ...`: arrows preview, Enter applies, Esc restores the original state.

The active defaults are:

- `mode = "scrolling"`, `gap = 5`, extent presets `[0.5, 0.66667, 1.0]`, `client_maximize = "column"`.
- Scrolling: `default_extent_fraction = 0.5` (matching Niri's default), center underfull strip, never center focused, scroll step 60.
- Dwindle: `preserve_split = false`, new toward cursor false.
- Master: left, 0.5 width, new on top and becomes master.
- Stacking: edge/corner drop zones enabled by default (`drop_zones` commented out).
- Tabs: normal display, new tab at end, wrap focus, mouse wheel switches tabs, `middle_click_closes = true`, tab bar on top with height 24.

The picker writes to `layout.toml` directly, so changes survive restarts. `Ctrl+Alt+T` toggles split and requires dwindle.

There is also a launcher-based layout script, `configs/umbriel/bin/layout-menu.sh`, which calls `layout-notify.sh` to change every workspace's `mode` to scrolling/dwindle/master/stacking and show a notification with a small joke. It is not bound by default; useful if you prefer the launcher over the graphical picker.

## Scratchpads

Two scratchpads are defined:

- **`stash`**: a general-purpose hidden shelf. `Mod+Shift+Space` moves a window into `stash`, `Mod+Space` toggles it, `Mod+Ctrl+Space` restores a window from it, and `Mod+Alt+Tab` cycles focus through its windows.
- **`music`**: dedicated to Sonora. It spawns `sonora`, hides when empty, is modal, uses master layout, and captures windows with app ID `^sonora$`. Any Sonora window is automatically assigned there, and `Mod+M` toggles the scratchpad instead of spawning Sonora directly.

## Animation presets

`configs/umbriel/anim-presets/` holds 15 TOML files: `bounce`, `caelestia`, `crt`, `disable`, `end-4`, `exaggerated`, `fade`, `fast`, `hallucination`, `mechanical`, `minimal`, `notebook`, `rage`, `slowmotion`, and `vertical_air`. Each is a complete `[animation]` override, often referencing shader effects for opens/moves (for example `crt.toml` uses the `old-tv` shader for open/close and `crt-move` for movement).

`bin/anim-menu.sh` manages them:

- With no argument, opens a picker (`noctalia dmenu` if available, else fuzzel/rofi/wofi) listing `default` plus every preset, marking the active one with a check.
- With a name, applies that preset directly; `default` restores your own `modules/animations.toml` by writing a comment into `modules/anim_preset.toml`.
- It also rewrites `modules/anim_crossfade.glsl` with the standard crossfade shader.
- Before writing, it snapshots workspace layouts with `umbriel workspaces --json` and restores them after the reload, because a config reload can reset layout state.
- It validates the config with `umbriel config validate`. On failure it restores the previous `anim_preset.toml` and layout snapshot and notifies you.
- Current preset is tracked in `.anim-current`; if that file is missing, it compares files with `cmp` to find a match.
- If `config.toml` itself contains an `[animation]` table, the script warns that it overrides presets. Keep animation settings in modules.

Bound to `Super+Alt+A` (`Mod+Alt+A`). Presets are also useful for testing whether a weird visual issue is caused by a preset or by the base config.

> [!NOTE] **Presets overwrite one file**
> 
> `anim-menu.sh` writes `modules/anim_preset.toml`. If you manually edit that file, the next menu selection replaces it. Put personal animation tweaks in `modules/animations.toml` or your own module instead.

## Shaders

Shaders live under `configs/umbriel/shaders/`:

- `local/fun/*.glsl`: screen shaders (`anaglyph`, `ascii`, `grayscale`, `heat_haze`, `notebook`, `raindrops`, `retro-tv`, `secret`, `water_show`) and cursor shader `cursor_ripple`.
- `local/crt/`: `crt-channel.glsl`, `crt-move.glsl` used by the CRT animation preset.
- `local/notebook/`: `notebook.glsl`, `notebook-close.glsl`, `page-turn.glsl`, the animation shaders behind the Notebook preset.
- `community/animation/old-tv/`, `community/animation/paper-animation/`, `community/cursor/pointer-smear/`: community effects, each with `effect.toml` plus supporting `config.toml`, `metadata.toml`, `shader.glsl`, and (for the animation ones) `preview.png` and `README.md`.

`local/fun/effect.toml` is **generated** by `bin/shader-menu.sh`; The script scans that folder, and for each `.glsl` file detects the entry point (`vec4 screen(...)`, `vec4 cursor(...)`, or `vec4 window(...)`) to infer the effect kind. It writes one `[effects.preset."<name>"]` block per shader, including an optional `// radius: N` comment for cursor shaders (default radius 340). Files with invalid names or no recognizable entry point are skipped with a message.

- `Super+Alt+S` (`Mod+Alt+S`) runs the menu. It syncs the folder first, then offers `off` plus each shader through `noctalia dmenu` (the menu script calls Noctalia's launcher directly).
- Applying a shader uses `umbriel msg effect-screen-set <name>` / `effect-cursor-set` / `effect-window-set`. `off` calls `effect-screen-set off`, `effect-cursor-reset`, and `effect-window-reset`.
- After applying, the script checks `umbriel effects` output for a `failed` state and notifies you if the shader did not compile.

`modules/effects.toml` sets the cursor effect to `cursor.pointer-smear` by default, and `shaders/community/cursor/pointer-smear/effect.toml` is included in the overrides block to reinforce it.

> [!TIP] **Shader safety net**
> 
> When `shader-menu.sh` rewrites `effect.toml`, it saves a copy of the old file, runs `umbriel config validate`, and rolls the file back if validation fails. The repo ships an `effect.toml.bak` from that process. If you hand-edit, remember the script overwrites `effect.toml` on the next menu sync. Keep experiments as `.glsl` files or in the `.bak` copy.

## Window, layer, and overview behavior

- Global window rule: live (non-optimized) blur on, opacity 0.975.
- Helium: xray blur (wallpaper only) and opens maximized, so it fills the scrolling column immediately.
- Noctalia settings floating 850×700; `dev.noctalia.UmbrielSharePicker` 800×600; `dev.noctalia.UmbrielShortcuts` 940×640.
- Firefox PiP floating, anchored bottom-right at 20,20.
- Notification toast windows (`^notificationtoasts_.+_desktop`) pinned bottom-right, unfocused.
- Layer rules give Noctalia desktop widgets blur, then turn blur back off for bar/notification/dock/panel/attached-panel/osd surfaces, enable window switcher blur, and enable `wallpaperCarousel` plugin blur. The rule order is deliberate; the final matching rule wins.
- Overview zoom 0.5, wallpaper visible behind it, window switcher in `carousel` style with MRU ordering, current workspace only, colorized icons, no captions/counts/app icons.
- `tiling.sh` is bound in autostart and implements the same one-window-full-width / two-window-half-and-half behavior as Niri, using `umbriel subscribe windows` and `window-set-primary-extent`. It preserves focus by returning to the originally focused window after resizing, and skips hidden workspaces until you switch to them. Requires `jq`.

## Keybind highlights

Umbriel uses `Mod` (Super) as its primary modifier and mixes `Alt+H/J/K/L` focus with `Mod+Arrows`.

| Keybind                | Action                                                                                                               |
| ---------------------- | -------------------------------------------------------------------------------------------------------------------- |
| `Mod+Shift+Slash`      | Toggle the cheatsheet                                                                                                |
| `Alt+Tab`              | `window-switcher-hold` (built-in Umbriel switcher, unlike Niri/Hyprland/Mango which call Noctalia's window switcher) |
| `Mod+M`                | Toggle the `music` scratchpad                                                                                        |
| `Mod+Shift+M/N`        | Open the manga / novel panel                                                                                         |
| `Ctrl+Mod+L`           | Open the layout picker                                                                                               |
| `Super+Alt+S/A/K/N`    | Open the shader, animation, keyclack, Noctalia preset menu                                                           |
| `Mod+Alt+WheelUp/Down` | Zoom in/out on the output under the pointer                                                                          |
| `Mod+Shift+Escape`     | Toggle shortcuts inhibition (`allow_when_inhibited = true`), useful for games and screen sharing                     |
| `Ctrl+Alt+Delete`      | `session-quit`                                                                                                       |
| `Mod+F1`               | Focus the next window                                                                                                |
| `Mod+Alt+Left/Right`   | Cycle tab focus in tabbed layouts                                                                                    |
| `Ctrl+Shift+V`         | Focus the floating window (`window-focus-switch-floating`)                                                           |
| `Ctrl+Mod+V`           | Toggle floating                                                                                                      |

## Tuning

|To change|Edit|
|---|---|
|Output|`modules/outputs.toml`|
|Base layout and picker cards|`modules/layout.toml`|
|Borders, blur, shadows|`modules/appearance.toml`|
|Base animations|`modules/animations.toml` (or pick a preset)|
|Scratchpads|`modules/scratchpads.toml`|
|Window/layer rules|`modules/window-rules.toml`, `modules/layer-rules.toml`|
|Keybinds|`modules/keybinds.toml`|

Umbriel reloads modules when files change (`umbriel` saves trigger reload), and the menu scripts call `umbriel msg config-reload` after validated changes.


---

| ← Previous                                    |                               Next → |
| :-------------------------------------------- | -----------------------------------: |
| [**Compositors**](2-desktop/1_compositors.md) | [**Niri**](2-desktop/4_niri/niri.md) |

---
