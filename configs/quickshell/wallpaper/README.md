# wallpaper: carousel wallpaper picker for Noctalia (standalone Quickshell config)

A fullscreen skewed carousel to browse and pick wallpapers. Not a Noctalia plugin:
it is its own Quickshell config that drives Noctalia through `noctalia msg`.

- the highlighted wallpaper fills the screen behind the carousel; moving to another one
  **erodes the old one into blowing sand** over the new one
- picking a wallpaper uses **Noctalia's own transition** (the sand is only the preview)
- big selected tile, **Ctrl+F** search with a palette picker, **R** roulette (Shift+R applies the landing wallpaper)
- colours follow Noctalia's theme live

## Install

Copy this folder to `~/.config/quickshell/wallpaper/` (all files, `chmod +x *.sh`), then:

```sh
# tell Noctalia to render the carousel's colours (this is the theme sync)
cp ~/.config/quickshell/wallpaper/noctalia-wallpaper.toml ~/.config/noctalia/
noctalia msg templates-apply

qs -c wallpaper                                          # run in a terminal to see errors
qs -c wallpaper ipc call wallpaperCarousel toggle        # open / close (second terminal)
```

Day to day, bind `toggle.sh` to a key. It starts the carousel first if it is not running.

```
# Hyprland
bind = SUPER, W, exec, ~/.config/quickshell/wallpaper/toggle.sh
bind = SUPER SHIFT, W, exec, ~/.config/quickshell/wallpaper/toggle.sh roulette

# niri (spawn does not expand ~)
Mod+W { spawn "/home/YOU/.config/quickshell/wallpaper/toggle.sh"; }

# sway
bindsym $mod+w exec ~/.config/quickshell/wallpaper/toggle.sh
```

`toggle.sh` takes `toggle` (default), `open`, `close`, `roulette`, `cycleNext`, `cyclePrevious`.

## Settings: `config.json`

Reloaded live. **A key in `config.json` overrides the built-in default**, so when you update
this folder, update `config.json` as well. Missing keys use the defaults shown.

| key | default | |
|---|---|---|
| `wallpaperDirectory` | `""` | empty = Noctalia's `[wallpaper].directory`, else `~/Pictures` |
| `carouselMode` | `"infinite"` | `standard`, `wrap`, `infinite` |
| `applyToAllMonitors` | `true` | `false` = only the monitor the carousel is on |
| `selectedScale` | `140` | size of the selected tile in %, relative to `itemWidth` x `itemHeight` (100 to 150); the spacing around it adjusts so tiles never overlap |
| `expandSelected` / `expandMultiplier` | `true` / `130` | also widen the selected tile, in % |
| `itemWidth` / `itemHeight` | `300` / `420` | size of an unselected tile |
| `overlayOpacity` | `80` | 0 to 100, how dark the scrim over the backdrop is |
| `borderWidth` / `cornerRadius` | `3` / `0` | |
| `enableHoldExpand` / `holdExpandRatio` / `holdDelay` | `false` / `35` / `1500` | |
| `cacheSize` | `20` | thumbnails kept decoded; a bigger selected tile costs more RAM per thumbnail |
| `blurredBackdrop` | `true` | backdrop on or off |
| `backdropMode` | `"preview"` | `"preview"` = the highlighted wallpaper, with sand; `"desktop"` = blurred screenshot of your screen (static, no sand). `desktop` uses screen capture, which is the part most sensitive to a Qt version mismatch, so it is off unless you choose it. (The old `backdropSource` key is ignored.) |
| `backdropBlur` | `0` | 0 to 100, blur of the wallpaper preview (0 = sharp; the sand stays crisp either way) |
| `sandTransition` | `true` | `false` = a plain crossfade between previews |
| `sandDuration` | `800` | ms for one dissolve |
| `idleQuitMinutes` | `0` | quit after this many idle minutes (0 = stay running); `toggle.sh` restarts it on demand |

Bigger or smaller selected tile: change `selectedScale` (and `expandMultiplier`). On a
1366x768 screen, 140 is about 77% of the screen height (588 px).

## How it talks to Noctalia

| what | how |
|---|---|
| apply | `noctalia msg wallpaper-set [<output>] <path>` (Noctalia does the transition) |
| current wallpaper | `noctalia msg wallpaper-get [<output>]`, asked on every open (`query.sh`) |
| palette | `noctalia msg color-scheme-get` / `color-scheme-set wallpaper <scheme>` |
| colours | Noctalia renders `noctalia-theme.tpl` to `~/.cache/quickshell-wallpaper/theme.json` on every palette change; the carousel watches it |
| focused monitor | `hyprctl` / `niri msg` / `swaymsg` (`query.sh`); otherwise the first screen |

## Troubleshooting

- **Quickshell crash dialog ("likely due to a Qt version mismatch")**: it means the Qt on your
  system (e.g. 6.12.1) is newer than the Qt your `quickshell` package was built with (6.12.0).
  The real fix is to update or rebuild the `quickshell` package (an AUR `-git` package needs a
  rebuild after a Qt update). Until then, features that use Qt internals can crash. Of this config,
  only `backdropMode: "desktop"` does (screen capture), so it is off by default and not even
  loaded unless you set it. If it still crashes: set `"blurredBackdrop": false` in `config.json`
  (no backdrop at all). Still crashing = the Quickshell build, not this config. Then run
  `qs -c wallpaper 2>&1 | tee /tmp/wallpaper.log`, do whatever makes it crash, and read the end of
  that file; crash reports are also in `~/.cache/quickshell/crashes/`.
- **Colours do not follow the theme**: check `~/.config/noctalia/noctalia-wallpaper.toml`
  exists, run `noctalia msg templates-apply`, and look for
  `~/.cache/quickshell-wallpaper/theme.json`. Without it the carousel uses dark defaults.
- **"No wallpaper configured"**: set `wallpaperDirectory` in `config.json`. A directory declared
  only in `~/.config/noctalia/*.toml` (not `settings.toml`) is not visible to the carousel.
- **No sand, or `sand shader failed to load` in the terminal**: `sand.frag.qsb` must sit next to
  `BackdropSlot.qml`. Rebuild it with
  `qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o sand.frag.qsb sand.frag` (`qt6-shadertools`).
- **Sand preview is slow or stutters**: lower `sandDuration`, or set `"sandTransition": false`.
- **`backdropMode: "desktop"` is empty or the overlay appears late**: your compositor may not
  support screen capture (`wlr-screencopy` or `ext-image-copy-capture`). It falls back to the
  wallpaper preview after 600 ms.

## Not carried over from the plugin

The Control Center toggle button, the in-shell settings page (use `config.json`), `preload`
(use `idleQuitMinutes`), pre-scanning the light/dark wallpaper directories, and choosing the
light/dark directory by theme mode.
