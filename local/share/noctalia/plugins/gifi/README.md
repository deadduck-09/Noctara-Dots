# Gifi

Fast, offline-first picker for **Emoji**, **Kamoji**, **GIFs** and **Maths Symbols**, built for Noctalia (plugin API 61+).

Emoji, kaomoji and symbol data is bundled as compact TSV files and only the active tab is loaded. GIF search uses GIPHY and KLIPY; Imgflip and the old Hindi/English categories were removed.

## Install

1. Copy this folder to `~/.local/share/noctalia/plugins/gifi/`.
2. Install `curl` and, for static GIF previews/stills, `imagemagick`.
3. Install `wtype` if you want automatic paste (the plugin lists it as a dependency).
4. Enable Gifi in **Settings → Plugins** and add your GIPHY/KLIPY keys.
5. Bind a key to `noctalia msg panel-toggle local/gifi:search`.

The clipboard itself uses Noctalia's clipboard service, so `wl-clipboard` is not required.

## Controls

- Type to search the active tab.
- `Tab` cycles Emoji → Kamoji → GIFs → Maths Symbols.
- Arrow keys move the selection; `Home`/`End` jump to the first/last result.
- `Enter` copies and pastes the selection.
- `Ctrl+C` copies without closing the panel.
- `Ctrl+R` refreshes the current search.
- On the GIF tab: `Ctrl+Enter` saves to `~/Pictures/Gifi`, `Ctrl+S` copies a still PNG, `Ctrl+O` reveals the cached file, `Ctrl+L` copies the GIF link. Moving down from the last row loads more results.
- `Esc` closes the panel.

## Auto-paste

When `Paste automatically` is enabled, the selected text/emoji/symbol/GIF is written to the clipboard with Noctalia's clipboard service, the panel closes, and `wtype` sends `Ctrl+V` after the close animation. It never presses send. If `wtype` is unavailable the item is still copied and a notification explains how to enable automatic paste.

Some terminals and apps do not accept `Ctrl+V` paste or image clipboard data; use `Ctrl+C` in those cases.

## Most-used emojis

The empty Emoji tab starts with a **Frequently used** section. It merges Noctalia's own Emoji usage counts/recent order with this plugin's usage history, which is stored in the plugin data directory as `usage.json`. GIFs do not use a pinned section.

## GIFs

- GIPHY: needs a free beta key from developers.giphy.com; rate limits apply.
- KLIPY: needs a key from partner.klipy.com and uses its Tenor-compatible v2 API.
- Tenor is not included: its API shut down on 30 June 2026.
- Check each provider's terms and attribution rules before publishing the plugin.

Previews are static thumbnails generated from the first frame (or the provider's still preview). Full GIFs are downloaded only when selected.

## Cache

- Full media: `/tmp/gifi/media/`, at most **5 files**, oldest removed when a new one is added.
- Thumbnails: `/tmp/gifi/thumbs/`, at most 48 files.
- `Total cache limit` (`max_mb`, default 8 MB) caps the combined media and thumbnail footprint. Temporary `.part` files and old cache artifacts are cleaned when the panel opens.
- Still images are written to a temporary file, copied, and deleted immediately.

## Keys

`giphy_key` and `klipy_key` are stored as secret settings by Noctalia. Never put real keys in this README or in `panel.luau`.
