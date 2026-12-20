import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// wallclock: a clock that follows your Noctalia wallpaper, colors and fonts,
// and settles into the calmest corner of the picture. One file, no helpers.
// Run with:  qs -p ~/.config/quickshell/wallclock
ShellRoot {
    id: root

    // ---- tweak me ------------------------------------------------------------
    readonly property string fontOverride: ""       // empty = follow Noctalia (clock widget > bar > shell)
    readonly property string onlyOutput: ""         // e.g. "eDP-1"; empty = every screen
    readonly property real timeScale: 0.17          // time height as a fraction of screen height
    readonly property var inset: ({ left: 44, top: 0, right: 0, bottom: 0 })  // px under shell chrome
    readonly property real marginFrac: 0.04         // gap to the usable-area edges
    readonly property var rowOrder: ["top", "bottom", "middle"]               // first calm row wins
    readonly property var colBias: ({ left: 0.10, center: 0.05, right: 0.0 }) // tiny tie-break: prefer the right

    readonly property real springStiffness: 800
    readonly property real springDamping: 0.5
    readonly property real springEpsilon: 0.0001
    readonly property int fadeMs: 0                 // instant color swap on reload

    // depth mask: a cutout of the wallpaper's subject is drawn above the clock (toggle in the edit panel)
    readonly property string maskModel: "u2netp"    // rembg model: u2netp (4 MB, fast) | silueta (43 MB) | isnet-general-use (170 MB, best)
    readonly property int maskKeep: 4               // cutouts kept on disk (newest N); older ones are deleted
    readonly property int maskFill: Image.PreserveAspectCrop  // must match how Noctalia fills your wallpaper

    readonly property bool pinToFace: false
    readonly property var faceAnchor: ({ x: 0.78, y: 0.22 })
    // --------------------------------------------------------------------------

    // <logic>
    function tomlScan(text) {
        const tables = {}
        let cur = "top"
        tables["top"] = {}
        for (const raw of text.split("\n")) {
            const line = raw.trim()
            if (line === "" || line[0] === "#") continue
            if (line.startsWith("[[")) { cur = null; continue }
            const h = line.match(/^\[([^\]]+)\]$/)
            if (h) { cur = h[1].replace(/"/g, ""); if (!tables[cur]) tables[cur] = {}; continue }
            const kv = line.match(/^([\w.-]+)\s*=\s*"((?:[^"\\]|\\.)*)"\s*$/)
            if (kv && cur !== null) {
                const v = kv[2].replace(/\\(.)/g, "$1")
                if (cur === "top") tables[kv[1]] = v
                else tables[cur][kv[1]] = v
            }
        }
        return tables
    }

    function merge(base, top) {
        const out = {}
        for (const k in base) out[k] = Object.assign({}, base[k])
        for (const k in top) out[k] = Object.assign(out[k] || {}, top[k])
        return out
    }

    function pickFont(cfg) {
        // 1. desktop clock widget
        for (const k in cfg) {
            if (/^desktop_widgets\.widget\.[^.]+$/.test(k) && cfg[k].type === "clock") {
                const s = cfg[k + ".settings"]
                const f = s && (s.font_family || s.font || s.fontFamily)
                if (f) return f
            }
        }
        // 2. bar (prefer bar.Utils explicitly, then any bar.* table)
        if (cfg["bar.Utils"] && cfg["bar.Utils"].font_family)
            return cfg["bar.Utils"].font_family
        for (const k in cfg) {
            if (/^bar\.[^.]+$/.test(k) && cfg[k].font_family)
                return cfg[k].font_family
        }
        // 3. shell
        if (cfg["shell"] && cfg["shell"].font_family) return cfg["shell"].font_family
        return ""
    }

    function wallFor(cfg, output) {
        for (const k of ["wallpaper.monitors." + output, "wallpaper.default", "wallpaper"])
            if (cfg[k] && cfg[k].path) return cfg[k].path
        return ""
    }

    function expandHome(p) { return p.replace(/^~(?=\/)/, Quickshell.env("HOME")) }

    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/wallclock"

    function hashStr(s) {
        let h = 5381
        for (let i = 0; i < s.length; i++) h = ((h * 33) ^ s.charCodeAt(i)) >>> 0
        return h.toString(16)
    }

    // Runs once per wallpaper: skips instantly if the cutout exists, else makes it with rembg,
    // then prunes old cutouts. $1=out  $2=wallpaper  $3=model  $4=keep+1
    readonly property string maskScript:
        'out="$1"; src="$2"; model="$3"; keep="$4"; dir=$(dirname "$out"); tmp="$dir/tmp-$$.png"\n' +
        'mkdir -p "$dir" || exit 1\n' +
        'trap \'rm -f "$tmp"\' EXIT\n' +
        'if [ ! -s "$out" ]; then\n' +
        '  command -v rembg >/dev/null || exit 127\n' +
        '  rembg i -m "$model" "$src" "$tmp" && mv "$tmp" "$out" || exit 1\n' +
        'fi\n' +
        'touch "$out"\n' +
        'ls -t "$dir"/mask-*.png 2>/dev/null | tail -n +"$keep" | xargs -r rm -f --\n'

    function scoreSpots(px, W, H, sw, sh, bw, bh, inset, marginFrac) {
        const n = W * H, S = W + 1
        function integral(a) {
            const I = new Float64Array(S * (H + 1))
            for (let y = 0; y < H; y++) {
                let row = 0
                for (let x = 0; x < W; x++) { row += a[y * W + x]; I[(y + 1) * S + x + 1] = I[y * S + x + 1] + row }
            }
            return I
        }
        function sum(I, x0, y0, x1, y1) { return I[y1 * S + x1] - I[y0 * S + x1] - I[y1 * S + x0] + I[y0 * S + x0] }

        const gray = new Float32Array(n)
        for (let i = 0; i < n; i++)
            gray[i] = 0.299 * px[4 * i] + 0.587 * px[4 * i + 1] + 0.114 * px[4 * i + 2]

        const tmp = new Float32Array(n), fine = new Float32Array(n), edge = new Float32Array(n)
        for (let y = 0; y < H; y++)
            for (let x = 0; x < W; x++) {
                const i = y * W + x
                tmp[i] = (gray[x > 0 ? i - 1 : i] + 2 * gray[i] + gray[x < W - 1 ? i + 1 : i]) / 4
            }
        for (let y = 0; y < H; y++)
            for (let x = 0; x < W; x++) {
                const i = y * W + x
                fine[i] = (tmp[y > 0 ? i - W : i] + 2 * tmp[i] + tmp[y < H - 1 ? i + W : i]) / 4
            }
        for (let y = 1; y < H - 1; y++)
            for (let x = 1; x < W - 1; x++) {
                const i = y * W + x
                const v = 8 * fine[i] - fine[i - 1] - fine[i + 1] - fine[i - W] - fine[i + W]
                          - fine[i - W - 1] - fine[i - W + 1] - fine[i + W - 1] - fine[i + W + 1]
                edge[i] = Math.min(255, Math.max(0, v))
            }

        const iG = integral(gray), coarse = new Float32Array(n), sq = new Float32Array(n)
        for (let y = 0; y < H; y++)
            for (let x = 0; x < W; x++) {
                const a = Math.max(0, x - 4), b = Math.max(0, y - 4), c = Math.min(W, x + 5), d = Math.min(H, y + 5)
                const v = sum(iG, a, b, c, d) / ((c - a) * (d - b))
                coarse[y * W + x] = v
                sq[y * W + x] = v * v
            }
        const iE = integral(edge), iC = integral(coarse), iS = integral(sq)

        const m = marginFrac * Math.min(sw, sh)
        const x0 = inset.left + m, x1 = sw - inset.right - m
        const y0 = inset.top + m, y1 = sh - inset.bottom - m
        const xs = { left: x0, center: (x0 + x1 - bw) / 2, right: x1 - bw }
        const ys = { top: y0, middle: (y0 + y1 - bh) / 2, bottom: y1 - bh }
        const k = W / sw, scores = {}
        for (const r in ys)
            for (const c in xs) {
                const a = Math.max(0, Math.round(xs[c] * k)), b = Math.max(0, Math.round(ys[r] * k))
                const e = Math.min(W, Math.round((xs[c] + bw) * k)), f = Math.min(H, Math.round((ys[r] + bh) * k))
                const area = Math.max(1, (e - a) * (f - b))
                const meanC = sum(iC, a, b, e, f) / area
                const std = Math.sqrt(Math.max(0, sum(iS, a, b, e, f) / area - meanC * meanC))
                scores[r + "-" + c] = sum(iE, a, b, e, f) / area / 4 + std / 40
            }
        return scores
    }

    function chooseSpot(scores, rows, bias) {
        let best = Infinity
        for (const k in scores) best = Math.min(best, scores[k])
        const limit = best * 1.5 + 0.3
        for (const r of rows) {
            let pick = "", low = Infinity
            for (const k in scores) {
                const rc = k.split("-")
                if (rc[0] !== r || scores[k] > limit) continue
                const v = scores[k] + bias[rc[1]]
                if (v < low) { low = v; pick = k }
            }
            if (pick !== "") return pick
        }
        return "top-right"
    }
    // </logic>

    // ---- Noctalia: state only  ----
    property var tState: ({})
    readonly property var cfg: tState
    readonly property string fontName: fontOverride !== "" ? fontOverride : (pickFont(cfg) || "sans-serif")

    FileView {
        id: stateFile
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/noctalia/settings.toml"
        watchChanges: true
        onFileChanged: reload()
        onLoadFailed: reload()
        onLoaded: root.tState = root.tomlScan(text())
    }
    Timer {
        interval: 100
        repeat: true
        running: true
        onTriggered: if (stateFile.path && stateFile.path !== "") stateFile.reload()
    }

    // ---- Noctalia palette ----
    FileView {
        id: palFile
        path: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/wallclock/colors.json"
        watchChanges: true
        onFileChanged: reload()
        onLoadFailed: reload()
        JsonAdapter {
            id: pal
            property string image: ""
            property string primary: "#cba6f7"
            property string on_surface: "#cdd6f4"
        }
    }
    Timer {
        interval: 50
        repeat: true
        running: true
        onTriggered: if (palFile.path && palFile.path !== "") palFile.reload()
    }

    // ---- user edits ----
    FileView {
        path: Quickshell.shellDir + "/settings.json"
        onAdapterUpdated: writeAdapter()
        onLoadFailed: reload()
        JsonAdapter {
            id: settings
            property string timeFormat: "HH:mm"
            property real sizeScale: 1.0
            property bool showDate: true
            property bool manual: false
            property bool mask: false
            property real manualX: 0.5
            property real manualY: 0.5
        }
    }

    readonly property bool usesSeconds: settings.timeFormat.replace(/'[^']*'/g, "").indexOf("s") >= 0
    function nudgeSize(d) {
        settings.sizeScale = Math.min(2.5, Math.max(0.4, Math.round((settings.sizeScale + d) * 100) / 100))
    }

    SystemClock { id: clock; precision: root.usesSeconds ? SystemClock.Seconds : SystemClock.Minutes }

    component ShadowText: Item {
        property alias text: main.text
        property alias color: main.color
        property alias font: main.font
        implicitWidth: main.implicitWidth
        implicitHeight: main.implicitHeight
        Text { text: main.text; font: main.font; color: "black"; opacity: 0.4; x: 2; y: 2 }
        Text {
            id: main
            Behavior on color { ColorAnimation { duration: root.fadeMs; easing.type: Easing.OutQuad } }
        }
    }

    component Chip: Rectangle {
        id: chip
        property string label
        property bool active: false
        signal clicked()
        implicitWidth: lbl.implicitWidth + 22
        implicitHeight: 28
        radius: 0
        color: active ? pal.primary : Qt.rgba(1, 1, 1, area.containsMouse ? 0.22 : 0.12)
        Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutQuad } }
        Text {
            id: lbl
            anchors.centerIn: parent
            text: chip.label
            color: chip.active ? "#111111" : pal.on_surface
            font.family: root.fontName
            font.pixelSize: 14
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: root.onlyOutput === "" || modelData.name === root.onlyOutput

            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: editing ? WlrLayer.Top : WlrLayer.Bottom
            WlrLayershell.keyboardFocus: editing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            WlrLayershell.namespace: "wallclock"
            mask: Region { item: win.editing ? editArea : box }

            readonly property string wallpaper: root.expandHome(root.wallFor(root.cfg, modelData.name)) || pal.image
            readonly property string fmt: settings.timeFormat !== "" ? settings.timeFormat : "HH:mm"
            readonly property int timePx: Math.floor(modelData.height * root.timeScale * settings.sizeScale)
            readonly property int datePx: Math.floor(timePx * 0.24)

            property bool editing: false
            property bool dragging: false
            property real dragX: 0
            property real dragY: 0
            property string pending: ""
            property var px: null
            property string curSpot: ""
            property real p: 1
            property point origin: Qt.point(0, 0)
            property string lastLoaded: ""
            property string lastScoredWall: ""
            property real lastScoredW: -1
            property real lastScoredH: -1

            readonly property point dest: dragging ? Qt.point(dragX, dragY)
                : root.pinToFace
                    ? Qt.point(Math.round(root.faceAnchor.x * width - box.width / 2),
                               Math.round(root.faceAnchor.y * height - box.height / 2))
                    : settings.manual ? Qt.point(Math.round(settings.manualX * width - box.width / 2),
                                                 Math.round(settings.manualY * height - box.height / 2))
                    : target(curSpot)

            function target(spot) {
                const rc = spot.split("-")
                const m = root.marginFrac * Math.min(width, height)
                const x0 = root.inset.left + m, x1 = width - root.inset.right - m
                const y0 = root.inset.top + m, y1 = height - root.inset.bottom - m
                const x = rc[1] === "left" ? x0 : rc[1] === "right" ? x1 - box.width : (x0 + x1 - box.width) / 2
                const y = rc[0] === "top" ? y0 : rc[0] === "bottom" ? y1 - box.height : (y0 + y1 - box.height) / 2
                return Qt.point(Math.round(x), Math.round(y))
            }

            function relocate(spot) {
                if (spot === curSpot) return
                if (curSpot === "") { curSpot = spot; fadeIn.start(); return }
                if (settings.manual) { curSpot = spot; return }
                origin = Qt.point(box.x, box.y)
                p = 0
                curSpot = spot
                spring.stop()
                spring.start()
            }

            function rescore() {
                if (!px || !visible || editing) return
                if (lastScoredWall === wallpaper
                    && lastScoredW === box.width
                    && lastScoredH === box.height) return
                lastScoredWall = wallpaper
                lastScoredW = box.width
                lastScoredH = box.height
                const s = root.scoreSpots(px, cv.width, cv.height, modelData.width, modelData.height,
                                          box.width, box.height, root.inset, root.marginFrac)
                relocate(root.chooseSpot(s, root.rowOrder, root.colBias))
            }

            function commitDrag() {
                settings.manualX = (box.x + box.width / 2) / width
                settings.manualY = (box.y + box.height / 2) / height
                settings.manual = true
                dragging = false
            }

            function goAuto() {
                origin = Qt.point(box.x, box.y)
                p = 0
                settings.manual = false
                spring.stop()
                spring.start()
                lastScoredWall = ""
                Qt.callLater(rescore)
            }

            function load() {
                if (wallpaper === "") return
                pending = "file://" + wallpaper
                cv.loadImage(pending)
                failCheck.restart()
            }
            onWallpaperChanged: {
                if (wallpaper === "") return
                if (wallpaper === lastLoaded) return
                lastLoaded = wallpaper
                load()
            }
            onEditingChanged: if (!editing) Qt.callLater(rescore)
            Component.onCompleted: { lastLoaded = wallpaper; load(); refreshMask() }

            // ---- depth mask ----
            property string maskUrl: ""
            property string maskFailedFor: ""
            readonly property string maskPath: wallpaper === "" ? ""
                : root.cacheDir + "/mask-" + root.hashStr(wallpaper) + ".png"

            function refreshMask() {
                if (!settings.mask || maskPath === "") { maskUrl = ""; return }
                if (maskUrl === "file://" + maskPath) return
                if (maskGen.running || maskFailedFor === maskPath) return
                maskGen.out = maskPath
                maskGen.command = ["sh", "-c", root.maskScript, "sh", maskPath, wallpaper,
                                   root.maskModel, String(root.maskKeep + 1)]
                maskGen.running = true
            }
            onMaskPathChanged: { maskUrl = ""; refreshMask() }

            Connections {
                target: settings
                function onMaskChanged() { win.maskFailedFor = ""; win.refreshMask() }
            }

            Process {
                id: maskGen
                property string out: ""
                onExited: code => {
                    if (code === 0) {
                        if (settings.mask && out === win.maskPath) win.maskUrl = "file://" + out
                    } else {
                        win.maskFailedFor = out
                        console.warn("wallclock: depth mask failed (exit " + code + "). Is rembg installed?  pipx install \"rembg[cpu,cli]\"")
                    }
                    win.refreshMask()   // wallpaper may have changed while we were working
                }
            }

            Connections {
                target: root
                function onFontNameChanged() { Qt.callLater(win.rescore) }
            }

            Timer {
                interval: 1500; running: true
                onTriggered: if (win.curSpot === "") win.relocate("top-right")
            }
            Timer {
                id: failCheck
                interval: 4000
                onTriggered: if (win.pending !== "")
                    console.warn("wallclock: cannot read " + win.pending + " (webp needs qt6-imageformats)")
            }

            Canvas {
                id: cv
                visible: false
                width: 120
                height: Math.round(120 * win.modelData.height / win.modelData.width)
                renderTarget: Canvas.Image
                renderStrategy: Canvas.Immediate
                onImageLoaded: requestPaint()
                onPaint: {
                    const url = win.pending
                    if (url === "" || !isImageLoaded(url)) return
                    const ctx = getContext("2d")
                    const size = ctx.createImageData(url)
                    const a = size.width / size.height
                    let dw = width, dh = height, dx = 0, dy = 0
                    if (a > width / height) { dw = height * a; dx = (width - dw) / 2 }
                    else { dh = width / a; dy = (height - dh) / 2 }
                    ctx.clearRect(0, 0, width, height)
                    ctx.drawImage(url, dx, dy, dw, dh)
                    win.px = ctx.getImageData(0, 0, width, height).data
                    unloadImage(url)
                    win.pending = ""
                    win.rescore()
                }
            }

            FrameAnimation {
                id: spring
                onTriggered: {
                    const t = elapsedTime, w = Math.sqrt(root.springStiffness), z = root.springDamping
                    let v
                    if (z >= 1) {
                        v = 1 - (1 + w * t) * Math.exp(-w * t)
                    } else {
                        const wd = w * Math.sqrt(1 - z * z)
                        v = 1 - Math.exp(-z * w * t) * (Math.cos(wd * t) + (z * w / wd) * Math.sin(wd * t))
                    }
                    if (Math.abs(1 - v) < root.springEpsilon) { win.p = 1; stop() }
                    else win.p = v
                }
            }

            NumberAnimation {
                id: fadeIn
                target: box; property: "opacity"
                from: 0; to: 1; duration: root.fadeMs; easing.type: Easing.OutQuad
            }

            TextMetrics {
                id: tmTime
                text: Qt.formatTime(new Date(2000, 0, 1, 20, 8, 38), win.fmt)
                font.family: root.fontName; font.pixelSize: win.timePx
            }
            TextMetrics {
                id: tmDate
                text: Qt.formatDate(clock.date, "dddd, d MMMM")
                font.family: root.fontName; font.pixelSize: win.datePx
            }

            Item {
                id: editArea
                x: root.inset.left; y: root.inset.top
                width: win.width - root.inset.left - root.inset.right
                height: win.height - root.inset.top - root.inset.bottom
                opacity: win.editing ? 1 : 0
                visible: opacity > 0
                focus: win.editing
                Behavior on opacity { NumberAnimation { duration: root.fadeMs; easing.type: Easing.OutQuad } }
                Keys.onEscapePressed: win.editing = false
                Rectangle { anchors.fill: parent; color: "black"; opacity: 0.3 }
                MouseArea { anchors.fill: parent; onClicked: win.editing = false }
            }

            Item {
                id: box
                opacity: 0
                z: 2
                width: settings.showDate ? Math.max(tmTime.advanceWidth, tmDate.advanceWidth) : tmTime.advanceWidth
                height: tmTime.height + (settings.showDate ? tmDate.height + 4 : 0)
                x: Math.max(root.inset.left, Math.min(win.width - root.inset.right - width,
                           win.origin.x + (win.dest.x - win.origin.x) * win.p))
                y: Math.max(root.inset.top, Math.min(win.height - root.inset.bottom - height,
                           win.origin.y + (win.dest.y - win.origin.y) * win.p))

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -12
                    radius: 0
                    color: "transparent"
                    border.width: 2
                    border.color: pal.primary
                    opacity: win.editing ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: root.fadeMs; easing.type: Easing.OutQuad } }
                }

                ShadowText {
                    id: timeText
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(clock.date, win.fmt)
                    color: pal.primary
                    font.family: root.fontName
                    font.pixelSize: win.timePx
                }
                ShadowText {
                    visible: settings.showDate
                    anchors.top: timeText.bottom
                    anchors.topMargin: 4
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: tmDate.text
                    color: pal.on_surface
                    font.family: root.fontName
                    font.pixelSize: win.datePx
                }

                MouseArea {
                    id: boxArea
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: win.editing ? Qt.SizeAllCursor : Qt.ArrowCursor
                    property double lastRight: 0
                    property real grabX: 0
                    property real grabY: 0
                    onClicked: mouse => {
                        if (mouse.button !== Qt.RightButton) return
                        const now = Date.now()
                        if (now - lastRight < 400) { win.editing = !win.editing; lastRight = 0 }
                        else lastRight = now
                    }
                    onPressed: mouse => {
                        if (!win.editing || mouse.button !== Qt.LeftButton) return
                        spring.stop()
                        win.p = 1
                        win.dragX = box.x; win.dragY = box.y
                        grabX = mouse.x; grabY = mouse.y
                        win.dragging = true
                    }
                    onPositionChanged: mouse => {
                        if (!win.dragging) return
                        win.dragX += mouse.x - grabX
                        win.dragY += mouse.y - grabY
                    }
                    onReleased: if (win.dragging) win.commitDrag()
                    onWheel: wheel => { if (win.editing) root.nudgeSize(wheel.angleDelta.y > 0 ? 0.05 : -0.05) }
                }
            }

            // Subject cutout, same size/fill as the wallpaper, drawn above the clock => clock sits "behind" it.
            // Decoded at screen size, uncached, and unloaded when the mask is off.
            Image {
                id: depth
                z: 3
                anchors.fill: parent
                source: win.maskUrl
                visible: status === Image.Ready && !win.editing
                asynchronous: true
                cache: false
                mipmap: false
                fillMode: root.maskFill
                sourceSize: Qt.size(win.modelData.width, win.modelData.height)
            }

            Rectangle {
                id: panel
                z: 5
                width: 340
                height: panelCol.implicitHeight + 28
                radius: 0
                color: Qt.rgba(0.06, 0.06, 0.07, 0.88)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.12)
                opacity: win.editing ? (win.dragging ? 0.3 : 1) : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: root.fadeMs; easing.type: Easing.OutQuad } }
                x: Math.max(root.inset.left + 8, Math.min(win.width - width - 8, box.x + box.width / 2 - width / 2))
                y: Math.max(8, Math.min(win.height - height - 8,
                       box.y + box.height / 2 < win.height / 2 ? box.y + box.height + 22 : box.y - height - 22))

                MouseArea { anchors.fill: parent }

                Column {
                    id: panelCol
                    x: 14; y: 14
                    width: parent.width - 28
                    spacing: 10

                    Text { text: "Edit clock"; color: pal.primary; font.family: root.fontName; font.pixelSize: 17 }

                    Text { text: "Time format"; color: pal.on_surface; opacity: 0.7; font.family: root.fontName; font.pixelSize: 13 }
                    Flow {
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: ["HH:mm", "h:mm AP", "HH:mm:ss", "h:mm:ss AP"]
                            Chip {
                                label: Qt.formatTime(clock.date, modelData)
                                active: settings.timeFormat === modelData
                                onClicked: { settings.timeFormat = modelData; fmtInput.text = modelData }
                            }
                        }
                    }
                    Rectangle {
                        width: parent.width; height: 30; radius: 0
                        color: Qt.rgba(1, 1, 1, 0.10)
                        border.width: fmtInput.activeFocus ? 2 : 0
                        border.color: pal.primary
                        TextInput {
                            id: fmtInput
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            text: settings.timeFormat
                            color: pal.on_surface
                            selectionColor: pal.primary
                            font.family: root.fontName
                            font.pixelSize: 14
                            onTextEdited: settings.timeFormat = text
                            onAccepted: editArea.forceActiveFocus()
                            Keys.onEscapePressed: win.editing = false
                            Text {
                                visible: fmtInput.text === ""
                                text: "custom, e.g. HH 'h' mm"
                                color: pal.on_surface; opacity: 0.4
                                font: fmtInput.font
                            }
                        }
                    }

                    Text { text: "Size"; color: pal.on_surface; opacity: 0.7; font.family: root.fontName; font.pixelSize: 13 }
                    Row {
                        spacing: 8
                        Chip { label: "−"; onClicked: root.nudgeSize(-0.1) }
                        Item {
                            width: 56; height: 28
                            Text {
                                anchors.centerIn: parent
                                text: Math.round(settings.sizeScale * 100) + "%"
                                color: pal.on_surface
                                font.family: root.fontName; font.pixelSize: 15
                            }
                        }
                        Chip { label: "+"; onClicked: root.nudgeSize(0.1) }
                        Chip { label: "reset"; onClicked: settings.sizeScale = 1.0 }
                    }

                    Text { text: "Position  (drag the clock, scroll to resize)"; color: pal.on_surface; opacity: 0.7; font.family: root.fontName; font.pixelSize: 13 }
                    Flow {
                        width: parent.width
                        spacing: 6
                        Chip {
                            label: settings.manual ? "Auto position" : "✓ Auto position"
                            active: !settings.manual
                            onClicked: if (settings.manual) win.goAuto()
                        }
                        Chip {
                            label: settings.showDate ? "Date: on" : "Date: off"
                            onClicked: settings.showDate = !settings.showDate
                        }
                        Chip {
                            label: settings.mask ? "✓ Depth mask" : "Depth mask"
                            active: settings.mask
                            onClicked: settings.mask = !settings.mask
                        }
                    }
                    Text {
                        readonly property bool failed: win.maskFailedFor !== "" && win.maskFailedFor === win.maskPath
                        visible: settings.mask && win.maskUrl === "" && (maskGen.running || failed)
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: failed ? "Mask failed. Is rembg installed? (see log)" : "Cutting out the subject…"
                        color: pal.on_surface; opacity: 0.6
                        font.family: root.fontName; font.pixelSize: 12
                    }

                    Chip { label: "Done"; active: true; onClicked: win.editing = false }
                }
            }
        }
    }
}
