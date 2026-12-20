import QtQuick
import QtQuick.Effects
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

Item {
    id: root

    // ── Shell integration interface ───────────────────────────────────────────
    // Wrapper provides these; Carousel is fully shell-agnostic.

    property string defaultWallpaperFolder: ""
    property string currentWallpaperPath: ""   // full path; used to highlight current item on open
    property var extraDirectories: []           // other directories to pre-scan/cache (Noctalia multi-monitor)
    property string wlrNamespace: "plugins:wallpaperCarousel"
    property var cfg: ({})                      // raw settings object from the host shell
    property var getFocusedScreen: () => null
    // () => Screen | null
    property bool hasWallpaperConfigured: true
    property string shellSettingsHint: "Open your shell settings → Wallpaper to configure a wallpaper directory."

    // Screen hint for the noctalia v5 wrapper. The wrapper can't detect the focused screen itself.
    // getFocusedScreen(hint) receives this; DMS and Noctalia v4 wrappers that do
    // their own detection can simply ignore the argument.
    property string pendingScreenName: ""

    // Async gate in front of open(). A wrapper that needs fresh state first (the
    // current wallpapers, the focused output) fetches it, then calls `done`.
    property var beforeOpen: done => done()

    signal wallpaperPicked(string fullPath, string screenName)

    // ── Sand preview ──────────────────────────────────────────────────────────
    // The backdrop shows the highlighted wallpaper full screen; moving to another
    // one erodes the old one into blowing sand over the new one (sand.frag.qsb).
    // This is only the preview inside the overlay. Applying a wallpaper is left to
    // Noctalia, with whatever transition it is configured to use.
    property bool sandTransition: true    // false = a plain crossfade instead of sand
    property int sandDuration: 800        // ms for one dissolve
    property int backdropBlur: 0          // 0..100; 0 = sharp preview

    // ── Palette picker (optional) ─────────────────────────────────────────────
    // Shown next to the search field while it is open. The wrapper supplies the
    // choices as [{ value, label }]; an empty list hides the picker, so wrappers
    // that don't support it (DMS, Noctalia v4) are unaffected.
    property var paletteSchemes: []
    property string currentPaletteScheme: ""
    signal palettePicked(string scheme)

    property string _schemeSelection: ""
    onCurrentPaletteSchemeChanged: _schemeSelection = currentPaletteScheme

    function _schemeLabel(value) {
        for (const scheme of root.paletteSchemes) {
            if (scheme.value === value)
                return scheme.label;
        }
        return "\u2014";
    }

    function selectScheme(value) {
        root._schemeSelection = value;
        carousel.schemeMenuOpen = false;
        schemeApplyTimer.restart();   // debounce: re-theming is not free
    }

    function cycleScheme(direction) {
        const n = root.paletteSchemes.length;
        if (n === 0)
            return;
        let i = -1;
        for (let k = 0; k < n; k++) {
            if (root.paletteSchemes[k].value === root._schemeSelection)
                i = k;
        }
        i = i < 0 ? (direction > 0 ? 0 : n - 1) : (i + direction + n) % n;
        root.selectScheme(root.paletteSchemes[i].value);
    }

    Timer {
        id: schemeApplyTimer
        interval: 450
        onTriggered: {
            if (root._schemeSelection !== "" && root._schemeSelection !== root.currentPaletteScheme)
                root.palettePicked(root._schemeSelection);
        }
    }

    readonly property var overlayScreen: overlay.screen  // wrappers can bind against this

    // Wrappers that mirror the overlay's state elsewhere (the Noctalia v5 host
    // reports it back to the shell so the Control Center shortcut can show
    // whether the carousel is up) bind against this rather than reaching into
    // the overlay window.
    readonly property bool overlayVisible: overlay.visible

    // ── Style ─────────────────────────────────────────────────────────────────
    property color scrimColor: "#CC000000"          // further scaled by the overlayOpacity setting
    // Text drawn straight on the scrim, which is dark in both light and dark themes.
    property color onScrimTextColor: "white"
    property color onScrimSecondaryTextColor: "#BBBBBB"
    property color onScrimTertiaryTextColor: "#888888"
    // Search field (has its own background, so it can follow the shell theme fully).
    property color searchBackgroundColor: "#BB000000"
    property color searchTextColor: "white"
    property color searchPlaceholderColor: "#55FFFFFF"
    property color searchBorderColor: "#44FFFFFF"
    property color searchFocusBorderColor: "#AAFFFFFF"
    property string fontFamily: Qt.application.font.family
    property real fontSizeSmall: 12
    property real fontSizeMedium: 14
    property real fontSizeLarge: 15
    property real fontSizeTitle: 24
    property real uiRadius: 8
    property real uiSpacing: 12
    // Backdrop behind the carousel on or off (the blur needs Qt 6.5+).
    property bool blurredBackdrop: true
    // What the backdrop shows: "preview" = the highlighted wallpaper, which dissolves
    // into sand as you move; "desktop" = a blurred screenshot of the screen taken as
    // the overlay opens (static, no sand). "desktop" needs a compositor with
    // wlr-screencopy or ext-image-copy-capture, and is only loaded when chosen (see
    // DesktopBackdrop.qml); if the capture fails it falls back to "preview".
    property string backdropMode: "preview"

    readonly property bool _wantDesktop: blurredBackdrop && backdropMode === "desktop"
    property bool _captureWanted: false
    property bool _desktopReady: false
    property bool _desktopFailed: false
    // The overlay stays fully transparent until the screenshot has landed, so the
    // capture never contains the overlay itself.
    readonly property bool _contentShown: overlay.visible && (!_wantDesktop || _desktopReady || _desktopFailed)

    Timer {
        id: desktopTimeout
        interval: 600
        onTriggered: {
            if (!(desktopLoader.item && desktopLoader.item.hasContent))
                root._desktopFailed = true;
        }
    }

    // ── Derived settings with defaults ────────────────────────────────────────
    readonly property string wallpaperFolder: {
        const ov = (cfg.wallpaperDirectory ?? "").trim();
        return ov || defaultWallpaperFolder;
    }

    readonly property string _carouselMode: cfg.carouselMode ?? "wrap"
    readonly property bool _isInfinite: _carouselMode === "infinite"
    readonly property bool _wrapsIndex: _carouselMode !== "standard"
    on_CarouselModeChanged: if (_initialSyncDone)
        Qt.callLater(_syncStableModel)

    readonly property var _currentView: (_isInfinite && !carousel.searchActive) ? pathView : listView
    readonly property string wallpaperFolderUrl: "file://" + wallpaperFolder

    // ── Folder cache ──────────────────────────────────────────────────────────
    property var _folderCache: ({})
    property bool _initialSyncDone: false
    property int _currentCacheIndex: -1
    // Pre-cache window contents. A ListModel updated in place (rather than a JS
    // array reassigned on every rebuild) keeps the Repeater's Images for entries
    // that stay in the window alive: reassigning an array recreates every
    // delegate, and Qt keeps only a small pool of unreferenced images, so each
    // wallpaper pick would otherwise reload the whole window from disk.
    ListModel {
        id: cacheModel
    }

    // `urls`: the window, nearest-first; missing ones are appended in that order so
    // they load in it. `keepUrls`: a wider zone whose already-loaded entries are not
    // evicted yet (hysteresis), so scrolling back and forth does not re-decode them.
    function _setCacheEntries(urls, keepUrls) {
        const keep = {};
        for (const url of urls)
            keep[url] = true;
        for (const url of (keepUrls || []))
            keep[url] = true;
        const present = {};
        for (let i = cacheModel.count - 1; i >= 0; i--) {
            const url = cacheModel.get(i).url;
            if (keep[url] && !present[url])
                present[url] = true;
            else
                cacheModel.remove(i);
        }
        for (const url of urls) {
            if (!present[url]) {
                present[url] = true;
                cacheModel.append({ url: url });
            }
        }
    }

    readonly property var _nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.gif", "*.bmp", "*.jxl", "*.avif", "*.heif", "*.exr"]

    onCurrentWallpaperPathChanged: {
        if (folderModel.status === FolderListModel.Ready && folderModel.count > 0) {
            root._currentCacheIndex = root._findCurrentIndex();
            root._rebuildCacheEntries();
        }
    }

    on_WrapsIndexChanged: {
        if (folderModel.status === FolderListModel.Ready && folderModel.count > 0)
            root._rebuildCacheEntries();
    }

    onWallpaperFolderUrlChanged: {
        modelSyncTimer.stop();
        const cached = _folderCache[wallpaperFolder];
        if (cached) {
            _populateStableModel(cached);
            carousel.tryFocus();
        } else {
            stableModel.clear();
        }
        root._initialSyncDone = false;
    }

    ListModel {
        id: stableModel
    }
    ListModel {
        id: filteredModel
    }

    Timer {
        id: modelSyncTimer
        interval: 1500
        onTriggered: root._syncStableModel()
    }

    FolderListModel {
        id: folderModel
        folder: root.wallpaperFolderUrl
        nameFilters: root._nameFilters
        showDirs: false
        sortField: FolderListModel.Name

        onStatusChanged: {
            if (status === FolderListModel.Ready && !root._initialSyncDone) {
                root._syncStableModel();
                root._initialSyncDone = true;
            }
        }
        onCountChanged: {
            if (root._initialSyncDone)
                modelSyncTimer.restart();
        }
    }

    function _readFolderModel(model) {
        var entries = [];
        for (var i = 0; i < model.count; i++)
            entries.push({
                fileName: model.get(i, "fileName"),
                fileUrl: model.get(i, "fileUrl").toString()
            });
        return entries;
    }

    function _findCurrentIndex() {
        const fileName = (root.currentWallpaperPath || "").split('/').pop();
        if (!fileName)
            return 0;
        for (let i = 0; i < folderModel.count; i++) {
            if (folderModel.get(i, "fileName") === fileName)
                return i;
        }
        return 0;
    }

    // While browsing, the pre-cache window follows the highlighted tile rather than
    // the applied wallpaper, so scrolling past cacheSize/2 tiles does not run into
    // uncached images. Throttled, not debounced: auto-repeat and flicks change the
    // index faster than the interval, and a debounce would freeze the window for
    // the whole of a long scroll. The timer is only started when idle, so the
    // window moves at most once per interval but keeps moving while scrolling.
    Timer {
        id: cacheFollowTimer
        interval: 150
        onTriggered: root._rebuildCacheEntries()
    }

    // Last scroll direction in folder order: +1, -1, or 0 (none yet / re-centred).
    property int _scrollDirection: 0

    function _followViewIndex(viewIndex) {
        // Search results are a filtered list whose indices are not folder indices.
        const count = folderModel.count;
        if (!overlay.visible || carousel.searchActive || viewIndex < 0 || count === 0)
            return;
        // The infinite view repeats the folder list, so fold its index back.
        const index = viewIndex % count;
        const previous = root._currentCacheIndex;
        if (previous >= 0 && index !== previous) {
            let delta = index - previous;
            // Wrapping past an end is a single step, not a jump across the list.
            if (root._wrapsIndex) {
                if (delta > count / 2)
                    delta -= count;
                else if (delta < -count / 2)
                    delta += count;
            }
            root._scrollDirection = delta > 0 ? 1 : -1;
        }
        root._currentCacheIndex = index;
        if (!cacheFollowTimer.running)
            cacheFollowTimer.start();
    }

    // Once closed, re-centre on the applied wallpaper so the next open is instant.
    onOverlayVisibleChanged: {
        if (!overlayVisible) {
            root.stopRoulette();
            desktopTimeout.stop();
            root._captureWanted = false;
            root._desktopReady = false;
            backdropPreview.reset();
        }
        if (overlayVisible || folderModel.status !== FolderListModel.Ready || folderModel.count === 0)
            return;
        cacheFollowTimer.stop();
        root._scrollDirection = 0;
        root._currentCacheIndex = root._findCurrentIndex();
        root._rebuildCacheEntries();
    }

    // Folder indices around `center`, nearest-first, `ahead` steps in `direction`
    // and `behind` steps against it. Wrap/infinite: neighbours of the first item are
    // the last items (and vice versa), so it wraps around the ends; standard clamps.
    function _windowIndices(center, ahead, behind, direction) {
        const count = folderModel.count;
        const dir = direction < 0 ? -1 : 1;
        const out = [];
        const seen = {};
        const take = i => {
            if (root._wrapsIndex)
                i = ((i % count) + count) % count;
            else if (i < 0 || i >= count)
                return;
            if (seen[i])
                return;
            seen[i] = true;
            out.push(i);
        };
        take(center);
        for (let d = 1; (d <= ahead || d <= behind) && out.length < count; d++) {
            if (d <= ahead)
                take(center + dir * d);
            if (d <= behind)
                take(center - dir * d);
        }
        return out;
    }

    function _rebuildCacheEntries() {
        const count = folderModel.count;
        if (count === 0) {
            root._setCacheEntries([], []);
            return;
        }
        const found = root._currentCacheIndex >= 0 ? root._currentCacheIndex : root._findCurrentIndex();
        const center = Math.max(0, Math.min(count - 1, found));
        const parsed = parseInt(root.cfg.cacheSize);
        const cacheSize = Math.max(1, isNaN(parsed) ? 30 : parsed);  // 30 = settings default
        const urlsOf = indices => indices.map(i => folderModel.get(i, "fileUrl").toString());

        // The window covers the whole folder: cache everything, nearest-first.
        if (cacheSize >= count) {
            root._setCacheEntries(urlsOf(root._windowIndices(center, count, count, 1)), []);
            return;
        }

        // cacheSize tiles in total. While scrolling, two thirds of them lie ahead in
        // the direction of travel, where the next tiles come from; at rest (open,
        // re-centre) the window is symmetric.
        const radius = Math.floor(cacheSize / 2);
        const span = cacheSize - 1;
        const ahead = root._scrollDirection !== 0 ? Math.round(span * 2 / 3) : radius;
        const behind = root._scrollDirection !== 0 ? span - ahead : span - radius;
        // Keep zone: entries up to 2x the radius away on either side survive
        // eviction, so a reversal finds the tiles just passed still decoded. 2x is
        // the smallest that covers the biased "ahead" side after a reversal; less
        // re-decodes a few edge tiles on every change of direction. Costs up to
        // ~2x cacheSize thumbnails in memory.
        const keepReach = Math.max(ahead, radius * 2);
        root._setCacheEntries(
            urlsOf(root._windowIndices(center, ahead, behind, root._scrollDirection)),
            urlsOf(root._windowIndices(center, keepReach, keepReach, 1)));
    }

    function _populateStableModel(entries) {
        const activeView = root._currentView;
        const savedIndex = activeView.currentIndex;
        const savedFile = (savedIndex >= 0 && savedIndex < stableModel.count) ? stableModel.get(savedIndex).fileName : "";

        stableModel.clear();
        for (let i = 0; i < entries.length; i++)
            stableModel.append(entries[i]);

        if (root._isInfinite && entries.length > 0) {
            const viewWidth = pathView.width > 0 ? pathView.width : 2560;
            const minCount = Math.ceil(viewWidth / carousel.itemWidth) + 6;
            const baseCount = entries.length;
            const targetCount = baseCount * Math.ceil(minCount / baseCount);
            while (stableModel.count < targetCount) {
                for (let i = 0; i < baseCount && stableModel.count < targetCount; i++)
                    stableModel.append(entries[i]);
            }
        }

        if (savedFile) {
            for (let i = 0; i < stableModel.count; i++) {
                if (stableModel.get(i).fileName === savedFile) {
                    activeView.currentIndex = i;
                    break;
                }
            }
        }
    }

    function _syncStableModel() {
        const entries = _readFolderModel(folderModel);
        root._folderCache[root.wallpaperFolder] = entries;
        _populateStableModel(entries);
        root._currentCacheIndex = root._findCurrentIndex();
        root._rebuildCacheEntries();
        _applySearch();
        carousel.tryFocus();
    }

    function _applySearch() {
        const text = carousel._searchText.toLowerCase();
        const allEntries = root._folderCache[root.wallpaperFolder] || [];
        filteredModel.clear();
        const entries = text.length === 0 ? allEntries : allEntries.filter(e => e.fileName.toLowerCase().indexOf(text) !== -1);
        for (let i = 0; i < entries.length; i++)
            filteredModel.append(entries[i]);
        if (filteredModel.count > 0 && carousel.searchActive) {
            listView.currentIndex = 0;
            listView.positionViewAtIndex(0, ListView.Center);
        }
    }

    // ── Roulette ("surprise me") ──────────────────────────────────────────────
    // R spins the carousel and lets it slow down onto a random wallpaper; Shift+R
    // also applies it once it lands. Any key press while spinning stops it.
    // The index is set directly (modulo the view's count) rather than stepped, so
    // it spins the same way in every carousel mode. A long folder is not spun
    // through end to end: the spin starts a fixed number of steps before the
    // target, so it always lasts the same couple of seconds.
    readonly property int _rouletteSteps: 22
    property bool _rouletteActive: false
    property bool _spinOnOpen: false
    Timer {
        id: openSpinTimer
        interval: 350      // let the folder scan finish before spinning
        onTriggered: root.spin(false)
    }
    property bool _rouletteApply: false
    property int _rouletteStart: 0
    property int _rouletteStep: 0

    function spin(applyOnLand) {
        const v = root._currentView;
        const n = v.count;
        if (!overlay.visible || n < 2 || carousel.confirmingIndex >= 0)
            return;
        stopRoulette();
        const target = Math.floor(Math.random() * n);
        root._rouletteApply = !!applyOnLand;
        root._rouletteStart = (((target - root._rouletteSteps) % n) + n) % n;
        root._rouletteStep = 0;
        root._rouletteActive = true;
        v.currentIndex = root._rouletteStart;
        rouletteTimer.interval = 250;      // let the jump to the start settle
        rouletteTimer.restart();
    }

    function stopRoulette() {
        rouletteTimer.stop();
        landTimer.stop();
        root._rouletteActive = false;
    }

    Timer {
        id: rouletteTimer
        onTriggered: {
            const v = root._currentView;
            const n = v.count;
            if (n < 2) {
                root.stopRoulette();
                return;
            }
            root._rouletteStep++;
            v.currentIndex = (root._rouletteStart + root._rouletteStep) % n;
            if (root._rouletteStep >= root._rouletteSteps) {
                if (root._rouletteApply)
                    landTimer.restart();
                else
                    root._rouletteActive = false;
                return;
            }
            // Ease-out: ~35 ms per step at the start, ~335 ms for the last.
            const f = root._rouletteStep / root._rouletteSteps;
            interval = 35 + 300 * f * f * f;
            start();
        }
    }

    Timer {
        id: landTimer
        interval: 500
        onTriggered: {
            root._rouletteActive = false;
            const v = root._currentView;
            if (overlay.visible && v.currentItem)
                v.currentItem.pickWallpaper();
        }
    }

    // ── Public API ────────────────────────────────────────────────────────────
    function toggle() {
        if (overlay.visible)
            close();
        else
            open();
    }

    function open() {
        root.beforeOpen(() => root._doOpen());
    }

    function _doOpen() {
        if (overlay.visible)
            return;
        carousel.initialFocusSet = false;
        const screenHint = root.pendingScreenName;
        root.pendingScreenName = "";
        const focusedScreen = root.getFocusedScreen(screenHint);
        if (focusedScreen)
            overlay.screen = focusedScreen;
        root._desktopReady = false;
        root._desktopFailed = false;
        overlay.visible = true;
        if (root._wantDesktop) {
            root._captureWanted = true;
            desktopTimeout.restart();
        }
        searchInput.text = "";
        carousel.searchVisible = false;
        carousel.schemeMenuOpen = false;
        root._schemeSelection = root.currentPaletteScheme;
        carousel.tryFocus();
        Qt.callLater(() => root._currentView.forceActiveFocus());
        if (root._spinOnOpen) {
            root._spinOnOpen = false;
            openSpinTimer.restart();
        }
    }

    function close() {
        overlay.visible = false;
    }

    function cycle(direction: int): string {
        const v = root._currentView;
        if (!overlay.visible) {
            open();
            return "opened:" + v.currentIndex;
        }
        if (direction > 0)
            v.incrementCurrentIndex();
        else
            v.decrementCurrentIndex();
        return "index:" + v.currentIndex;
    }

    // ── IPC (Quickshell — available on both DMS and Noctalia) ─────────────────
    IpcHandler {
        target: "wallpaperCarousel"
        function toggle(): string {
            root.toggle();
            return overlay.visible ? "opened" : "closed";
        }
        function open(): string {
            if (!overlay.visible)
                root.open();
            return "opened";
        }
        function close(): string {
            if (overlay.visible)
                root.close();
            return "closed";
        }
        function roulette(): string {
            if (overlay.visible) {
                root.spin(false);
            } else {
                root._spinOnOpen = true;
                root.open();
            }
            return "spinning";
        }
        function cycleNext(): string {
            return root.cycle(+1);
        }
        function cyclePrevious(): string {
            return root.cycle(-1);
        }

        // Screen-targeted variants for the Noctalia v5 plugin, which is told the focused output by its caller.
        function openOn(screenName: string): string {
            root.pendingScreenName = screenName;
            if (!overlay.visible)
                root.open();
            return "opened";
        }
        function closeOn(screenName: string): string {
            if (overlay.visible)
                root.close();
            return "closed";
        }
        function toggleOn(screenName: string): string {
            root.pendingScreenName = screenName;
            root.toggle();
            return overlay.visible ? "opened" : "closed";
        }
        function cycleNextOn(screenName: string): string {
            root.pendingScreenName = screenName;
            return root.cycle(+1);
        }
        function cyclePreviousOn(screenName: string): string {
            root.pendingScreenName = screenName;
            return root.cycle(-1);
        }
    }

    // ── Fullscreen overlay window ─────────────────────────────────────────────
    PanelWindow {
        id: overlay
        visible: false
        color: "transparent"

        WlrLayershell.namespace: root.wlrNamespace
        WlrLayershell.layer: WlrLayershell.Overlay
        WlrLayershell.exclusiveZone: -1
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        anchors {
            top: true
            left: true
            right: true
            bottom: true
        }

        // ── Desktop backdrop (optional) ───────────────────────────────────────
        // Only exists while it is wanted and the overlay is open.
        Loader {
            id: desktopLoader
            anchors.fill: parent
            active: root._wantDesktop && root._captureWanted
            source: "DesktopBackdrop.qml"
            onLoaded: {
                item.screenToCapture = Qt.binding(() => overlay.screen);
                item.shown = Qt.binding(() => root._contentShown);
            }
        }

        Connections {
            target: desktopLoader.item
            ignoreUnknownSignals: true
            function onCaptured() {
                desktopTimeout.stop();
                root._desktopReady = true;
            }
        }

        // ── Wallpaper preview with sand ───────────────────────────────────────
        // Two stacked BackdropSlots. `front` shows the finished image. To move to
        // another wallpaper it loads into the other slot, which sits underneath, and
        // `front` is dissolved on top of it. Only one dissolve runs at a time: a newer
        // target waits for the current one, so fast scrolling never pops. Debounced,
        // so scrolling past tiles does not decode a wallpaper per tile.
        Item {
            id: backdropPreview
            anchors.fill: parent
            visible: root.blurredBackdrop && overlay.visible && (root.backdropMode === "preview" || root._desktopFailed)
            opacity: root._contentShown ? 1 : 0
            onVisibleChanged: if (visible)
                previewDebounce.restart()
            Behavior on opacity {
                NumberAnimation {
                    duration: 150
                }
            }

            property var front: null          // slot showing the finished image
            property var incoming: null       // slot being loaded or revealed
            property var outgoing: null       // slot being dissolved
            property string shownUrl: ""
            property string wantedUrl: ""
            property bool busy: false
            property int lastIndex: -1
            property int direction: 1         // 1 = moved forward: sand blows to the right

            function reset() {
                sandAnim.stop();
                fadeAnim.stop();
                previewDebounce.stop();
                front = null;
                incoming = null;
                outgoing = null;
                shownUrl = "";
                wantedUrl = "";
                busy = false;
                lastIndex = -1;
                slotA.clear();
                slotB.clear();
            }

            function request(url, dir) {
                wantedUrl = url;
                direction = dir;
                if (!busy)
                    advance();
            }

            function advance() {
                if (wantedUrl === "" || wantedUrl === shownUrl)
                    return;
                busy = true;
                const target = (front === slotA) ? slotB : slotA;
                target.clear();
                target.z = 0;
                incoming = target;
                target.url = wantedUrl;      // `loaded` fires once it is decoded
                if (target.ready)
                    begin();
            }

            // The wanted image would not decode: stay on what is showing.
            function giveUp(slot) {
                if (incoming !== slot)
                    return;
                slot.clear();
                incoming = null;
                wantedUrl = shownUrl;
                busy = false;
            }

            // `incoming` is decoded: show it, dissolving whatever was in front.
            function begin() {
                const next = incoming;
                if (!next || !next.ready)
                    return;
                const old = front;
                if (!old) {
                    front = next;
                    shownUrl = next.url;
                    incoming = null;
                    busy = false;
                    advance();
                    return;
                }
                outgoing = old;
                old.z = 1;
                next.z = 0;
                if (root.sandTransition) {
                    old.wind = Qt.vector2d(direction * 0.9929, -0.1191);
                    sandAnim.target = old;
                    sandAnim.restart();
                } else {
                    fadeAnim.target = old;
                    fadeAnim.restart();
                }
            }

            function finish() {
                const old = outgoing;
                front = incoming;
                shownUrl = front ? front.url : "";
                incoming = null;
                outgoing = null;
                if (old)
                    old.clear();            // unloads its image
                busy = false;
                advance();                  // a newer target may be waiting
            }

            Timer {
                id: previewDebounce
                interval: 140
                onTriggered: {
                    const view = root._currentView;
                    const n = view.count;
                    const index = view.currentIndex;
                    let step = (backdropPreview.lastIndex < 0) ? 1 : index - backdropPreview.lastIndex;
                    if (n > 2 && Math.abs(step) > n / 2)
                        step = -step;       // wrapped around
                    backdropPreview.lastIndex = index;
                    backdropPreview.request(carousel.highlightedUrl, step < 0 ? -1 : 1);
                }
            }

            Connections {
                target: carousel
                function onHighlightedUrlChanged() {
                    // The first image does not wait; later ones settle first.
                    previewDebounce.interval = backdropPreview.shownUrl === "" ? 1 : 140;
                    previewDebounce.restart();
                }
            }

            NumberAnimation {
                id: sandAnim
                property: "progress"
                from: 0
                to: 1
                duration: root.sandDuration
                easing.type: Easing.Linear
                onFinished: backdropPreview.finish()
            }

            NumberAnimation {
                id: fadeAnim
                property: "opacity"
                from: 1
                to: 0
                duration: 350
                onFinished: backdropPreview.finish()
            }

            BackdropSlot {
                id: slotA
                anchors.fill: parent
                blurAmount: Math.max(0, Math.min(100, root.backdropBlur)) / 100
                onLoaded: if (backdropPreview.incoming === slotA)
                    backdropPreview.begin()
                onFailed: backdropPreview.giveUp(slotA)
            }

            BackdropSlot {
                id: slotB
                anchors.fill: parent
                blurAmount: Math.max(0, Math.min(100, root.backdropBlur)) / 100
                onLoaded: if (backdropPreview.incoming === slotB)
                    backdropPreview.begin()
                onFailed: backdropPreview.giveUp(slotB)
            }
        }

        Rectangle {
            anchors.fill: parent
            color: root.scrimColor
            opacity: root._contentShown ? carousel.overlayOpacity / 100 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: 150
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: overlay.visible && carousel.confirmingIndex < 0
            onClicked: root.close()
        }

        // ── Carousel ──────────────────────────────────────────────────────────
        Item {
            id: carousel
            anchors.fill: parent
            opacity: root._contentShown ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: 150
                }
            }

            property bool initialFocusSet: false
            property string _searchText: ""
            readonly property bool searchActive: _searchText.length > 0
            property bool searchVisible: false
            property bool schemeMenuOpen: false

            function tryFocus() {
                if (initialFocusSet)
                    return;

                let targetIndex = 0;
                const currentFile = (root.currentWallpaperPath || "").split('/').pop();
                if (currentFile && stableModel.count > 0) {
                    for (let i = 0; i < stableModel.count; i++) {
                        if (stableModel.get(i).fileName === currentFile) {
                            targetIndex = i;
                            break;
                        }
                    }
                }

                const v = root._currentView;
                if (v.count > 0) {
                    const safeIndex = Math.min(targetIndex, v.count - 1);
                    v.currentIndex = safeIndex;
                    if (!root._isInfinite)
                        v.positionViewAtIndex(safeIndex, ListView.Center);
                    initialFocusSet = true;
                }

                carousel.heldIndex = -1;
                holdTimer.start();
            }

            readonly property int itemWidth: parseInt(root.cfg.itemWidth) || 300
            readonly property int itemHeight: parseInt(root.cfg.itemHeight) || 420
            readonly property int borderWidth: (root.cfg.borderWidth !== undefined) ? parseInt(root.cfg.borderWidth) : 3
            readonly property int overlayOpacity: (root.cfg.overlayOpacity !== undefined) ? parseInt(root.cfg.overlayOpacity) : 80
            readonly property int cornerRadius: (root.cfg.cornerRadius !== undefined) ? parseInt(root.cfg.cornerRadius) : 0
            readonly property bool enableRounding: cornerRadius > 0
            readonly property real skewFactor: -0.35
            readonly property int _baseWallpaperCount: folderModel.count

            // File URL of the tile in the middle, from whichever model the active view shows.
            readonly property string highlightedUrl: {
                const index = root._currentView.currentIndex;
                const model = carousel.searchActive ? filteredModel : stableModel;
                void model.count;
                return (index >= 0 && index < model.count) ? model.get(index).fileUrl : "";
            }

            readonly property real selectedScale: {
                let val = (root.cfg.selectedScale !== undefined) ? parseFloat(root.cfg.selectedScale) : 108;
                return val > 10 ? val / 100.0 : val;
            }
            // Decode size for every tile: the selected tile's real on-screen size, so it
            // is sharp instead of an upscaled thumbnail. The pre-cache window decodes at
            // the same size (the size is part of Qt's image cache key), and neighbours are
            // simply drawn smaller from it. Costs RAM roughly with the square of the
            // selected scale; lower cacheSize to compensate.
            readonly property int decodeWidth: Math.ceil(itemWidth * Math.max(1, selectedScale) * (expandSelected ? Math.max(1, expandMultiplier) : 1))
            readonly property int decodeHeight: Math.ceil(itemHeight * Math.max(1, selectedScale))

            readonly property bool expandSelected: !!(root.cfg.expandSelected === true || root.cfg.expandSelected === "true")
            readonly property real expandMultiplier: ((root.cfg.expandMultiplier !== undefined) ? parseInt(root.cfg.expandMultiplier) : 120) / 100.0
            readonly property bool enableHoldExpand: !!(root.cfg.enableHoldExpand === true || root.cfg.enableHoldExpand === "true")
            readonly property real holdExpandRatio: ((root.cfg.holdExpandRatio !== undefined) ? parseFloat(root.cfg.holdExpandRatio) : 35.0) / 100.0
            readonly property int holdDelay: (root.cfg.holdDelay !== undefined) ? parseInt(root.cfg.holdDelay) : 1500

            property int heldIndex: -1

            Timer {
                id: holdTimer
                interval: carousel.holdDelay
                onTriggered: {
                    if (carousel.enableHoldExpand)
                        carousel.heldIndex = root._currentView.currentIndex;
                }
            }

            property int confirmingIndex: -1

            function confirmPick(idx, path) {
                confirmingIndex = idx;
                confirmTimer.start();
                if (path) {
                    const screenName = overlay.screen ? overlay.screen.name : "";
                    root.wallpaperPicked(path, screenName);
                }
            }

            Timer {
                id: confirmTimer
                interval: 300
                onTriggered: {
                    carousel.confirmingIndex = -1;
                    root.close();
                }
            }

            // ── Shared delegate ───────────────────────────────────────────────
            Component {
                id: carouselDelegate

                Item {
                    id: delegateRoot
                    width: carousel.itemWidth
                    height: carousel.itemHeight
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

                    required property int index
                    required property string fileName
                    required property string fileUrl

                    readonly property bool _effectivelyInfinite: root._isInfinite && !carousel.searchActive

                    readonly property bool isCurrent: _effectivelyInfinite ? PathView.isCurrentItem : ListView.isCurrentItem

                    readonly property int distFromCenter: {
                        if (_effectivelyInfinite) {
                            const n = stableModel.count;
                            if (n <= 1)
                                return 0;
                            const d = Math.abs(index - pathView.currentIndex);
                            return Math.min(d, n - d);
                        }
                        return Math.abs(index - listView.currentIndex);
                    }

                    readonly property real falloff: 1.0 / (1.0 + distFromCenter * distFromCenter)

                    readonly property real _dupeFade: {
                        if (!_effectivelyInfinite)
                            return 1.0;
                        const base = carousel._baseWallpaperCount;
                        if (base <= 0 || base >= stableModel.count)
                            return 1.0;
                        const n = stableModel.count;
                        const cur = pathView.currentIndex;
                        const wpOffset = ((index % base) - (cur % base) + base) % base;
                        const leftCount = Math.floor(base / 2);
                        const rightCount = Math.floor((base - 1) / 2);
                        let target;
                        if (wpOffset === 0)
                            target = cur;
                        else if (wpOffset <= rightCount)
                            target = (cur + wpOffset) % n;
                        else if (base - wpOffset <= leftCount)
                            target = (cur - (base - wpOffset) + n) % n;
                        else
                            return 0.0;
                        return index === target ? 1.0 : 0.0;
                    }

                    z: carousel.confirmingIndex === index ? 100 : isCurrent ? 10 : Math.max(1, 10 - distFromCenter)

                    function pickWallpaper() {
                        if (carousel.confirmingIndex >= 0)
                            return;
                        carousel.confirmPick(index, root.wallpaperFolder + "/" + fileName);
                    }

                    MouseArea {
                        id: delegateMouseArea
                        x: carousel.skewFactor * carousel.itemHeight / 2
                        width: parent.width
                        height: parent.height
                        hoverEnabled: true
                        onClicked: delegateRoot.pickWallpaper()
                    }

                    // Room to open up beside the selected tile so its scaled edge meets the
                    // inner edge of its neighbours (which are drawn at 0.75 + (selectedScale -
                    // 0.75) * 0.5 of their size). Counting the scale keeps a big selected tile
                    // from sitting on top of them; at the default scale it comes to about 0.
                    readonly property real extraSpace: {
                        const widthFactor = carousel.expandSelected ? carousel.expandMultiplier : 1;
                        const neighbourScale = 0.75 + (carousel.selectedScale - 0.75) * 0.5;
                        return Math.max(0, carousel.itemWidth * (widthFactor * carousel.selectedScale + neighbourScale - 2));
                    }
                    readonly property real heldExtraSpace: carousel.width * carousel.holdExpandRatio - carousel.itemWidth

                    readonly property real visualXOffset: {
                        if (extraSpace <= 0 && carousel.heldIndex < 0)
                            return 0;
                        if (carousel.heldIndex === index)
                            return 0;
                        if (distFromCenter === 0)
                            return 0;
                        const space = (carousel.heldIndex >= 0) ? heldExtraSpace : extraSpace;
                        let signedDist = 0;
                        if (_effectivelyInfinite) {
                            let d = index - pathView.currentIndex;
                            const h = stableModel.count / 2;
                            if (d > h)
                                d -= stableModel.count;
                            else if (d < -h)
                                d += stableModel.count;
                            signedDist = d;
                        } else {
                            signedDist = index - listView.currentIndex;
                        }
                        return signedDist > 0 ? (space / 2) : -(space / 2);
                    }

                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.horizontalCenterOffset: visualXOffset

                        readonly property bool isConfirmed: carousel.confirmingIndex === delegateRoot.index
                        readonly property bool isHeld: carousel.heldIndex === delegateRoot.index

                        width: isHeld ? (carousel.width * carousel.holdExpandRatio) : ((carousel.expandSelected && isCurrent) ? (carousel.itemWidth * carousel.expandMultiplier) : carousel.itemWidth)
                        height: isHeld ? (carousel.height * carousel.holdExpandRatio) : parent.height

                        Behavior on anchors.horizontalCenterOffset {
                            NumberAnimation {
                                duration: 400
                                easing.type: Easing.InOutCubic
                            }
                        }
                        Behavior on width {
                            NumberAnimation {
                                duration: 400
                                easing.type: Easing.InOutCubic
                            }
                        }
                        Behavior on height {
                            NumberAnimation {
                                duration: 400
                                easing.type: Easing.InOutCubic
                            }
                        }

                        readonly property bool isOtherConfirming: carousel.confirmingIndex >= 0 && !isConfirmed
                        readonly property bool isHovered: delegateMouseArea.containsMouse && carousel.confirmingIndex < 0

                        readonly property real baseScale: 0.75
                        readonly property real scaleRange: carousel.selectedScale - 0.75

                        scale: isConfirmed ? 1.6 : isOtherConfirming ? (baseScale + scaleRange * delegateRoot.falloff) * 0.8 : isHovered ? baseScale + (scaleRange + 0.20) * delegateRoot.falloff : baseScale + scaleRange * delegateRoot.falloff
                        opacity: (isConfirmed ? 0.0 : isOtherConfirming ? 0.0 : isHovered ? 1.0 : 0.1 + 0.9 * delegateRoot.falloff) * delegateRoot._dupeFade
                        layer.enabled: opacity < 1 && opacity > 0 && !isConfirmed

                        Behavior on scale {
                            NumberAnimation {
                                duration: 300
                                easing.type: Easing.OutBack
                            }
                        }
                        Behavior on opacity {
                            NumberAnimation {
                                duration: 300
                            }
                        }

                        transform: Matrix4x4 {
                            property real s: carousel.skewFactor
                            matrix: Qt.matrix4x4(1, s, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                        }

                        ClippingRectangle {
                            anchors.fill: parent
                            color: "transparent"
                            radius: carousel.enableRounding ? carousel.cornerRadius : 0
                            antialiasing: carousel.enableRounding

                            Image {
                                anchors.fill: parent
                                source: delegateRoot.fileUrl
                                sourceSize: (carousel.heldIndex === delegateRoot.index) ? Qt.size(width, height) : Qt.size(carousel.decodeWidth, carousel.decodeHeight)
                                // Must match innerImage and the pre-cache window: fillMode is part of
                                // Qt's image cache key, so any other mode decodes the file again.
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                visible: innerImage.status === Image.Ready
                            }

                            Item {
                                anchors.fill: parent
                                anchors.margins: carousel.borderWidth
                                visible: innerImage.status === Image.Ready

                                Rectangle {
                                    anchors.fill: parent
                                    color: "black"
                                }
                                clip: true

                                Image {
                                    id: innerImage
                                    anchors.centerIn: parent
                                    anchors.horizontalCenterOffset: -50
                                    width: parent.width + (parent.height * Math.abs(carousel.skewFactor)) + 50
                                    height: parent.height
                                    fillMode: Image.PreserveAspectCrop
                                    source: delegateRoot.fileUrl
                                    sourceSize: (carousel.heldIndex === delegateRoot.index) ? Qt.size(width, height) : Qt.size(carousel.decodeWidth, carousel.decodeHeight)
                                    asynchronous: true

                                    transform: Matrix4x4 {
                                        property real s: -carousel.skewFactor
                                        matrix: Qt.matrix4x4(1, s, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── PathView — looping ────────────────────────────────────────────
            PathView {
                id: pathView
                anchors.fill: parent
                visible: root._isInfinite && !carousel.searchActive

                model: (root._isInfinite && !carousel.searchActive) ? stableModel : null
                delegate: carouselDelegate

                pathItemCount: Math.max(1, Math.min(stableModel.count, Math.ceil(width / carousel.itemWidth) + 4))
                cacheItemCount: 4

                preferredHighlightBegin: 0.5
                preferredHighlightEnd: 0.5
                highlightRangeMode: PathView.StrictlyEnforceRange

                highlightMoveDuration: carousel.initialFocusSet ? 150 : 0
                movementDirection: PathView.Shortest

                focus: root._isInfinite && !carousel.searchVisible && overlay.visible

                Keys.onPressed: event => {
                    if (carousel.confirmingIndex >= 0) {
                        event.accepted = true;
                        return;
                    }
                    if (root._rouletteActive) {
                        root.stopRoulette();
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_Escape) {
                        root.close();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier)) {
                        carousel.searchVisible = true;
                        searchInput.forceActiveFocus();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_R && !(event.modifiers & Qt.ControlModifier)) {
                        root.spin(!!(event.modifiers & Qt.ShiftModifier));
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
                        decrementCurrentIndex();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
                        incrementCurrentIndex();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (currentItem)
                            currentItem.pickWallpaper();
                        event.accepted = true;
                    }
                }

                onCountChanged: carousel.tryFocus()
                onCurrentIndexChanged: {
                    carousel.heldIndex = -1;
                    holdTimer.restart();
                    root._followViewIndex(currentIndex);
                }

                readonly property real _pathLen: pathItemCount * carousel.itemWidth
                readonly property real _pathX0: (width - _pathLen) / 2
                path: Path {
                    startX: pathView._pathX0
                    startY: pathView.height / 2 - carousel.itemHeight / 2
                    PathLine {
                        x: pathView._pathX0 + pathView._pathLen
                        y: pathView.height / 2 - carousel.itemHeight / 2
                    }
                }
            }

            // ── ListView — wrap / standard ────────────────────────────────────
            ListView {
                id: listView
                anchors.fill: parent
                visible: !root._isInfinite || carousel.searchActive

                model: carousel.searchActive ? filteredModel : (root._isInfinite ? null : stableModel)
                delegate: carouselDelegate

                spacing: 0
                orientation: ListView.Horizontal
                clip: false
                cacheBuffer: 5000

                highlightRangeMode: ListView.StrictlyEnforceRange
                preferredHighlightBegin: (width / 2) - (carousel.itemWidth / 2)
                preferredHighlightEnd: (width / 2) + (carousel.itemWidth / 2)

                highlightMoveDuration: carousel.initialFocusSet ? 150 : 0

                focus: !root._isInfinite && !carousel.searchVisible && overlay.visible

                Keys.onPressed: event => {
                    if (carousel.confirmingIndex >= 0) {
                        event.accepted = true;
                        return;
                    }
                    if (root._rouletteActive) {
                        root.stopRoulette();
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_Escape) {
                        root.close();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier)) {
                        carousel.searchVisible = true;
                        searchInput.forceActiveFocus();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_R && !(event.modifiers & Qt.ControlModifier)) {
                        root.spin(!!(event.modifiers & Qt.ShiftModifier));
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
                        if (currentIndex > 0)
                            decrementCurrentIndex();
                        else if (root._wrapsIndex)
                            currentIndex = count - 1;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
                        if (currentIndex < count - 1)
                            incrementCurrentIndex();
                        else if (root._wrapsIndex)
                            currentIndex = 0;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Home) {
                        currentIndex = 0;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_End) {
                        currentIndex = count - 1;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (currentItem)
                            currentItem.pickWallpaper();
                        event.accepted = true;
                    }
                }

                onCountChanged: carousel.tryFocus()
                onCurrentIndexChanged: {
                    carousel.heldIndex = -1;
                    holdTimer.restart();
                    root._followViewIndex(currentIndex);
                }
            }
        }

        // ── Search bar ────────────────────────────────────────────────────────
        Item {
            id: searchBar
            visible: carousel.searchVisible
            anchors.top: parent.top
            anchors.topMargin: 24
            anchors.horizontalCenter: parent.horizontalCenter
            width: searchRow.width
            height: searchBox.height
            z: 200

            MouseArea {
                anchors.fill: parent
            }

            Row {
                id: searchRow
                spacing: 8

                Rectangle {
                    id: searchBox
                    width: 360
                    height: 40
                    radius: root.uiRadius
                    color: root.searchBackgroundColor
                    border.color: searchInput.activeFocus ? root.searchFocusBorderColor : root.searchBorderColor
                    border.width: 1

                    Behavior on border.color {
                        ColorAnimation {
                            duration: 150
                        }
                    }

                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: root.uiSpacing
                        anchors.rightMargin: root.uiSpacing
                        verticalAlignment: Text.AlignVCenter
                        text: "Search wallpapers..."
                        color: root.searchPlaceholderColor
                        font.family: root.fontFamily
                        font.pixelSize: root.fontSizeLarge
                        visible: searchInput.text.length === 0
                    }

                    TextInput {
                        id: searchInput
                        anchors.fill: parent
                        anchors.leftMargin: root.uiSpacing
                        anchors.rightMargin: root.uiSpacing
                        verticalAlignment: TextInput.AlignVCenter
                        color: root.searchTextColor
                        font.family: root.fontFamily
                        font.pixelSize: root.fontSizeLarge
                        clip: true

                        onTextChanged: {
                            carousel._searchText = text;
                            root._applySearch();
                        }

                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Escape && carousel.schemeMenuOpen) {
                                carousel.schemeMenuOpen = false;
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Escape) {
                                if (text.length > 0) {
                                    text = "";
                                } else {
                                    carousel.searchVisible = false;
                                    carousel.schemeMenuOpen = false;
                                    root._currentView.forceActiveFocus();
                                }
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Tab && root.paletteSchemes.length > 0) {
                                root.cycleScheme(+1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Backtab && root.paletteSchemes.length > 0) {
                                root.cycleScheme(-1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Left) {
                                root._currentView.decrementCurrentIndex();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Right) {
                                root._currentView.incrementCurrentIndex();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                const v = root._currentView;
                                if (v.currentItem)
                                    v.currentItem.pickWallpaper();
                                event.accepted = true;
                            }
                        }
                    }
                }

                Rectangle {
                    id: schemeChip
                    visible: root.paletteSchemes.length > 0
                    width: 190
                    height: searchBox.height
                    radius: root.uiRadius
                    color: root.searchBackgroundColor
                    border.color: carousel.schemeMenuOpen ? root.searchFocusBorderColor : root.searchBorderColor
                    border.width: 1

                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: root.uiSpacing
                        anchors.rightMargin: root.uiSpacing
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        text: "Palette: " + root._schemeLabel(root._schemeSelection) + "  \u25BE"
                        color: root.searchTextColor
                        font.family: root.fontFamily
                        font.pixelSize: root.fontSizeMedium
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: carousel.schemeMenuOpen = !carousel.schemeMenuOpen
                    }
                }
            }

            Rectangle {
                id: schemeMenu
                visible: carousel.schemeMenuOpen && root.paletteSchemes.length > 0
                anchors.top: searchRow.bottom
                anchors.topMargin: 6
                anchors.right: searchRow.right
                width: schemeChip.width
                height: schemeColumn.implicitHeight + 8
                radius: root.uiRadius
                color: root.searchBackgroundColor
                border.color: root.searchBorderColor
                border.width: 1

                MouseArea {
                    anchors.fill: parent   // swallow clicks so they don't close the overlay
                }

                Column {
                    id: schemeColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: 4

                    Repeater {
                        model: root.paletteSchemes

                        Rectangle {
                            id: schemeRow
                            required property var modelData
                            readonly property bool selected: modelData.value === root._schemeSelection

                            width: schemeColumn.width
                            height: 28
                            color: rowMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent"

                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: root.uiSpacing
                                anchors.rightMargin: root.uiSpacing
                                verticalAlignment: Text.AlignVCenter
                                text: (schemeRow.selected ? "\u2713  " : "     ") + schemeRow.modelData.label
                                color: schemeRow.selected ? root.searchFocusBorderColor : root.searchTextColor
                                font.family: root.fontFamily
                                font.pixelSize: root.fontSizeMedium
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectScheme(schemeRow.modelData.value)
                            }
                        }
                    }
                }
            }
        }

        // ── Invalid override directory ─────────────────────────────────────────
        Column {
            anchors.centerIn: parent
            spacing: root.uiSpacing
            visible: overlay.visible && (root.cfg.wallpaperDirectory ?? "").trim() && folderModel.status !== FolderListModel.Ready

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Directory not found"
                font.family: root.fontFamily
                font.pixelSize: root.fontSizeTitle
                font.bold: true
                color: root.onScrimTextColor
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "The configured directory '" + (root.cfg.wallpaperDirectory ?? "") + "' does not exist.\nCheck the path in Wallpaper Carousel settings."
                font.family: root.fontFamily
                font.pixelSize: root.fontSizeMedium
                color: root.onScrimSecondaryTextColor
                horizontalAlignment: Text.AlignHCenter
                lineHeight: 1.4
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Press Escape to close"
                font.family: root.fontFamily
                font.pixelSize: root.fontSizeSmall
                color: root.onScrimTertiaryTextColor
            }
        }

        // ── Empty folder ──────────────────────────────────────────────────────
        Column {
            anchors.centerIn: parent
            spacing: root.uiSpacing
            visible: overlay.visible && folderModel.status === FolderListModel.Ready && folderModel.count === 0

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.hasWallpaperConfigured ? "No images found in wallpaper folder" : "No wallpaper configured"
                font.family: root.fontFamily
                font.pixelSize: root.fontSizeTitle
                font.bold: true
                color: root.onScrimTextColor
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.hasWallpaperConfigured ? "The folder '" + root.wallpaperFolder + "' is empty.\nAdd images or choose a different wallpaper directory." : root.shellSettingsHint
                font.family: root.fontFamily
                font.pixelSize: root.fontSizeMedium
                color: root.onScrimSecondaryTextColor
                horizontalAlignment: Text.AlignHCenter
                lineHeight: 1.4
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Press Escape to close"
                font.family: root.fontFamily
                font.pixelSize: root.fontSizeSmall
                color: root.onScrimTertiaryTextColor
            }
        }
    }

    // ── Pre-cache window ──────────────────────────────────────────────────────
    PanelWindow {
        id: cacheWindow
        visible: true
        color: "transparent"
        implicitWidth: 1
        implicitHeight: 1

        WlrLayershell.namespace: root.wlrNamespace + ":precache"
        WlrLayershell.layer: WlrLayershell.Background
        WlrLayershell.exclusiveZone: 0
        anchors {
            top: true
            left: true
        }

        Item {
            width: 1
            height: 1
            clip: true

            Repeater {
                model: cacheModel
                Image {
                    width: carousel.itemWidth
                    height: carousel.itemHeight
                    asynchronous: true
                    source: model.url
                    sourceSize: Qt.size(carousel.decodeWidth, carousel.decodeHeight)
                    fillMode: Image.PreserveAspectCrop
                }
            }

            // Pre-scan and cache other monitor directories (provided by wrapper)
            Repeater {
                model: root.extraDirectories
                Item {
                    property string dir: modelData
                    FolderListModel {
                        id: extraFolderModel
                        folder: "file://" + dir
                        nameFilters: root._nameFilters
                        showDirs: false
                        sortField: FolderListModel.Name
                        onStatusChanged: {
                            if (status === FolderListModel.Ready)
                                root._folderCache[dir] = root._readFolderModel(extraFolderModel);
                        }
                        onCountChanged: {
                            if (status === FolderListModel.Ready)
                                root._folderCache[dir] = root._readFolderModel(extraFolderModel);
                        }
                    }
                    Repeater {
                        model: extraFolderModel
                        Image {
                            width: carousel.itemWidth
                            height: carousel.itemHeight
                            asynchronous: true
                            source: fileUrl
                            sourceSize: Qt.size(carousel.decodeWidth, carousel.decodeHeight)
                            fillMode: Image.PreserveAspectCrop
                        }
                    }
                }
            }
        }
    }
}
