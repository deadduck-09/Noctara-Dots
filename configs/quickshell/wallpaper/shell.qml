import QtQuick
import Quickshell
import Quickshell.Io

// Wallpaper carousel as a standalone Quickshell config (qs -c wallpaper).
//
// Not a Noctalia plugin: nothing here runs inside Noctalia. It talks to it the way
// any other program does, through `noctalia msg` and files:
//
//   applying      noctalia msg wallpaper-set [<output>] <path>
//   current       noctalia msg wallpaper-get [<output>]          (query.sh)
//   palette       noctalia msg color-scheme-get / color-scheme-set wallpaper <scheme>
//   theme colours a Noctalia user template renders theme.json whenever the palette
//                 changes (noctalia-theme.tpl, registered by noctalia-wallpaper.toml);
//                 watched here, so the overlay follows the theme live
//   directory     config.json, else [wallpaper].directory in Noctalia's settings.toml
//
// Carousel.qml is shell-agnostic; this file is the glue.
ShellRoot {
    id: root

    // ── Paths ──────────────────────────────────────────────────────────────────

    readonly property string home: Quickshell.env("HOME") || "/tmp"
    readonly property string cacheHome: Quickshell.env("XDG_CACHE_HOME") || (home + "/.cache")
    readonly property string themePath: cacheHome + "/quickshell-wallpaper/theme.json"
    // Same lookup order Noctalia uses for its own state.
    readonly property string settingsPath: {
        const override = Quickshell.env("NOCTALIA_STATE_HOME");
        if (override)
            return override + "/noctalia/settings.toml";
        const xdg = Quickshell.env("XDG_STATE_HOME");
        return (xdg || (home + "/.local/state")) + "/noctalia/settings.toml";
    }

    function expandPath(path) {
        const p = (path ?? "").trim();
        if (p === "~")
            return root.home;
        return p.startsWith("~/") ? root.home + p.slice(1) : p;
    }

    // ── Config (config.json, live-reloaded) ────────────────────────────────────

    readonly property var defaults: ({
            wallpaperDirectory: "",
            carouselMode: "infinite",
            applyToAllMonitors: true,
            overlayOpacity: 80,
            borderWidth: 3,
            cornerRadius: 0,
            itemWidth: 300,
            itemHeight: 420,
            selectedScale: 140,
            expandSelected: true,
            expandMultiplier: 130,
            enableHoldExpand: false,
            holdExpandRatio: 35,
            holdDelay: 1500,
            cacheSize: 20,
            blurredBackdrop: true,
            backdropMode: "preview",
            backdropBlur: 0,
            sandTransition: true,
            sandDuration: 800,
            idleQuitMinutes: 0
        })
    property var userConfig: ({})
    readonly property var config: Object.assign({}, root.defaults, root.userConfig)

    FileView {
        id: configFile
        path: Quickshell.shellPath("config.json")
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                root.userConfig = (parsed && typeof parsed === "object" && !Array.isArray(parsed)) ? parsed : {};
            } catch (e) {
                console.warn("wallpaper: config.json is not valid JSON, using defaults: " + e);
                root.userConfig = {};
            }
        }
        onLoadFailed: root.userConfig = ({})
    }

    // ── Wallpaper directory ────────────────────────────────────────────────────
    // config.json wins; otherwise whatever Noctalia browses; otherwise ~/Pictures,
    // which is also where Noctalia itself falls back. FolderListModel must never get
    // "" (it would scan the working directory), hence the final fallback.

    property string noctaliaDirectory: ""

    readonly property string wallpaperDirectory: root.expandPath(root.config.wallpaperDirectory) || root.noctaliaDirectory || (root.home + "/Pictures")
    readonly property bool wallpaperConfigured: !!(root.expandPath(root.config.wallpaperDirectory) || root.noctaliaDirectory)

    // Only understands what the [wallpaper] table needs: section headers and
    // `key = "value"`. Anything else is skipped rather than misparsed.
    function parseNoctaliaDirectory(text) {
        let section = "";
        for (const raw of text.split(/\r?\n/)) {
            const line = raw.trim();
            if (/^\[\[.+\]\]$/.test(line)) {
                section = "\u0000array";
                continue;
            }
            const header = line.match(/^\[([^\[\]]+)\]$/);
            if (header) {
                section = header[1].trim();
                continue;
            }
            const kv = line.match(/^([\w\-.]+)\s*=\s*["'](.*?)["']/);
            if (kv && section === "wallpaper" && kv[1] === "directory")
                return root.expandPath(kv[2]);
        }
        return "";
    }

    FileView {
        id: settingsFile
        path: root.settingsPath
        onLoaded: root.noctaliaDirectory = root.parseNoctaliaDirectory(text())
        onLoadFailed: root.noctaliaDirectory = ""
    }

    // ── Theme (theme.json, rendered by Noctalia) ───────────────────────────────

    property var theme: ({})

    // A themed colour with alpha prepended, or the fallback when the role is missing
    // (template not registered yet, or Noctalia has not rendered it).
    function themeColor(role, alphaHex, fallback) {
        const hex = root.theme[role];
        return (typeof hex === "string" && /^#[0-9A-Fa-f]{6}$/.test(hex)) ? "#" + alphaHex + hex.slice(1) : fallback;
    }

    FileView {
        id: themeFile
        path: root.themePath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                root.theme = (parsed && typeof parsed === "object") ? parsed : {};
            } catch (e) {
                root.theme = ({});
            }
        }
        onLoadFailed: root.theme = ({})
    }

    // ── Palette picker ─────────────────────────────────────────────────────────
    // Noctalia's wallpaper-derived palette generators. The last four need a recent
    // Noctalia v5; an older shell rejects them.

    readonly property var paletteSchemes: [
        { value: "m3-tonal-spot", label: "M3 Tonal Spot" },
        { value: "m3-content", label: "M3 Content" },
        { value: "m3-fruit-salad", label: "M3 Fruit Salad" },
        { value: "m3-rainbow", label: "M3 Rainbow" },
        { value: "m3-monochrome", label: "M3 Monochrome" },
        { value: "vibrant", label: "Vibrant" },
        { value: "faithful", label: "Faithful" },
        { value: "soft", label: "Soft" },
        { value: "muted", label: "Muted" },
        { value: "dysfunctional", label: "Dysfunctional" }
    ]
    property string paletteScheme: ""

    // `color-scheme-get` prints "<source> <name>", e.g. "wallpaper m3-content".
    // Any other source means no generator is active, so no scheme is shown.
    Process {
        id: schemeQuery
        command: ["noctalia", "msg", "color-scheme-get"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split(/\s+/);
                root.paletteScheme = (parts[0] === "wallpaper" && parts.length > 1) ? parts[1] : "";
            }
        }
    }

    function applyPaletteScheme(scheme) {
        if (!/^[a-z0-9-]+$/.test(scheme))
            return;
        root.paletteScheme = scheme;
        Quickshell.execDetached(["noctalia", "msg", "color-scheme-set", "wallpaper", scheme]);
    }

    // ── Wallpapers and focus ───────────────────────────────────────────────────

    property var currentWallpaperByScreen: ({})   // { [output]: path }, "" = Noctalia's default
    property string focusedOutput: ""

    // A plain loop: Quickshell.screens is a list property, not a JS array.
    function screenNames() {
        const names = [];
        for (const screen of Quickshell.screens)
            names.push(screen.name);
        return names;
    }

    function findScreen(name) {
        if (!name)
            return null;
        for (const screen of Quickshell.screens) {
            if (screen.name === name)
                return screen;
        }
        return null;
    }

    function parseFocus(rest) {
        const space = rest.indexOf(" ");
        if (space < 0)
            return "";
        const kind = rest.slice(0, space);
        try {
            const data = JSON.parse(rest.slice(space + 1));
            if (kind === "niri")
                return data?.name ?? "";
            const list = Array.isArray(data) ? data : [];     // hypr and sway
            for (const monitor of list) {
                if (monitor.focused)
                    return monitor.name ?? "";
            }
        } catch (e) {}
        return "";
    }

    function parseQuery(text) {
        const wallpapers = {};
        let focused = "";
        for (const line of text.split("\n")) {
            if (line.startsWith("FOCUS ")) {
                focused = root.parseFocus(line.slice(6));
            } else if (line.startsWith("WP ")) {
                const rest = line.slice(3);
                const space = rest.indexOf(" ");
                if (space < 0)
                    continue;
                const name = rest.slice(0, space);
                const path = rest.slice(space + 1).trim();
                if (path)
                    wallpapers[name === "-" ? "" : name] = path;
            }
        }
        root.currentWallpaperByScreen = wallpapers;
        root.focusedOutput = focused;
    }

    // Opening waits for this: the carousel centres on the current wallpaper, the
    // sand needs the old image, and the overlay belongs on the focused output.
    // Wallpapers change behind our back (Noctalia's own picker, automation), so
    // nothing here is cached across opens.
    property var _pendingOpen: null

    function finishPendingOpen() {
        queryTimeout.stop();
        const done = root._pendingOpen;
        root._pendingOpen = null;
        if (done)
            done();
    }

    Process {
        id: stateQuery
        command: ["sh", Quickshell.shellPath("query.sh")].concat(root.screenNames())
        stdout: StdioCollector {
            onStreamFinished: {
                root.parseQuery(text);
                root.finishPendingOpen();
            }
        }
    }

    // `noctalia` not running or slow: open with what we have rather than not at all.
    Timer {
        id: queryTimeout
        interval: 700
        onTriggered: root.finishPendingOpen()
    }

    function refreshThen(done) {
        root._pendingOpen = done;
        themeFile.reload();
        settingsFile.reload();
        if (!schemeQuery.running)
            schemeQuery.running = true;
        if (stateQuery.running) {
            queryTimeout.restart();   // one already in flight; its result will release `done`
            return;
        }
        queryTimeout.restart();
        stateQuery.running = true;
    }

    function applyWallpaper(path, screenName) {
        const all = root.config.applyToAllMonitors !== false || !screenName;
        const map = Object.assign({}, root.currentWallpaperByScreen);
        if (all) {
            Quickshell.execDetached(["noctalia", "msg", "wallpaper-set", path]);
            map[""] = path;
            for (const screen of Quickshell.screens)
                map[screen.name] = path;
        } else {
            Quickshell.execDetached(["noctalia", "msg", "wallpaper-set", screenName, path]);
            map[screenName] = path;
        }
        root.currentWallpaperByScreen = map;
    }

    // ── The carousel ───────────────────────────────────────────────────────────

    Carousel {
        id: carousel

        wlrNamespace: "quickshell:wallpaper"
        cfg: root.config

        beforeOpen: done => root.refreshThen(done)

        // An explicit target (ipc `openOn`) beats the detected focus; without
        // either, the first screen.
        getFocusedScreen: hint => root.findScreen(hint) ?? root.findScreen(root.focusedOutput) ?? (Quickshell.screens[0] ?? null)

        defaultWallpaperFolder: root.wallpaperDirectory
        hasWallpaperConfigured: root.wallpaperConfigured
        shellSettingsHint: "Set wallpaperDirectory in\n~/.config/quickshell/wallpaper/config.json,\nor choose a directory in Noctalia Settings → Wallpaper."

        currentWallpaperPath: {
            const name = carousel.overlayScreen?.name ?? "";
            return root.currentWallpaperByScreen[name] ?? root.currentWallpaperByScreen[""] ?? "";
        }

        blurredBackdrop: root.config.blurredBackdrop !== false
        backdropMode: root.config.backdropMode === "desktop" ? "desktop" : "preview"
        backdropBlur: parseInt(root.config.backdropBlur) || 0
        sandTransition: root.config.sandTransition !== false
        sandDuration: parseInt(root.config.sandDuration) || 800

        // Palette colours (fallbacks are Carousel's defaults). Text drawn straight on
        // the scrim keeps its light defaults: the scrim stays dark in light mode.
        scrimColor: root.themeColor("scrim", "CC", "#CC000000")
        searchBackgroundColor: root.themeColor("surface", "F2", "#BB000000")
        searchTextColor: root.themeColor("onSurface", "FF", "white")
        searchPlaceholderColor: root.themeColor("onSurfaceVariant", "FF", "#55FFFFFF")
        searchBorderColor: root.themeColor("onSurfaceVariant", "66", "#44FFFFFF")
        searchFocusBorderColor: root.themeColor("primary", "FF", "#AAFFFFFF")

        paletteSchemes: root.paletteSchemes
        currentPaletteScheme: root.paletteScheme
        onPalettePicked: scheme => root.applyPaletteScheme(scheme)

        onWallpaperPicked: (fullPath, screenName) => root.applyWallpaper(fullPath, screenName)

        onOverlayVisibleChanged: {
            if (carousel.overlayVisible)
                idleTimer.stop();
            else if (root.config.idleQuitMinutes > 0)
                idleTimer.restart();
        }
    }

    // Quit after N idle minutes (0 = never) so the process does not sit in RAM.
    // toggle.sh starts it again on the next keypress.
    Timer {
        id: idleTimer
        interval: Math.max(1, parseFloat(root.config.idleQuitMinutes) || 1) * 60000
        onTriggered: {
            if (!carousel.overlayVisible)
                Qt.quit();
        }
    }

    // ── Process control ────────────────────────────────────────────────────────
    // Separate from Carousel's user-facing "wallpaperCarousel" target
    // (toggle/open/close/roulette/cycleNext/cyclePrevious).

    IpcHandler {
        target: "wallpaperHost"

        function quit(): string {
            Qt.quit();
            return "quitting";
        }

        function reload(): string {
            configFile.reload();
            themeFile.reload();
            settingsFile.reload();
            return "reloaded";
        }
    }
}
