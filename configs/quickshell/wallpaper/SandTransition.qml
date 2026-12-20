import QtQuick
import Quickshell
import Quickshell.Wayland

// Sand transition layer for one screen.
//
// Noctalia draws the wallpaper on a layer-shell surface at the Background layer and
// its transition pool has no sand effect, so this draws its own: a click-through
// window one layer up (Bottom: above the wallpaper, below every window and the bar)
// that shows the OLD wallpaper and lets it erode into blowing sand, uncovering the
// new wallpaper underneath. See sand.frag for the effect itself.
//
// Sequence, driven by Carousel:
//   prepare(path)  when the carousel opens: load the current wallpaper, nothing shown
//   play(delay)    when a wallpaper is picked: cover the screen with the old image
//                  right away, then start the dissolve `delay` ms later (time for
//                  Noctalia to swap the wallpaper underneath)
//   release()      when the carousel closes: drop the image unless a dissolve runs
PanelWindow {
    id: win

    property string wlrNamespace: "plugins:wallpaperCarousel:sand"
    property string oldPath: ""
    property int duration: 2200
    readonly property bool playing: anim.running || startTimer.running || _covering
    property bool _covering: false

    function prepare(path) {
        stop();
        oldPath = path || "";
    }

    // True if the screen is now covered and will dissolve.
    function play(delay) {
        if (oldImage.status !== Image.Ready || fx.status === ShaderEffect.Error)
            return false;
        anim.stop();
        fx.progress = 0;
        _covering = true;
        visible = true;
        startTimer.interval = Math.max(0, delay);
        startTimer.restart();
        return true;
    }

    function stop() {
        anim.stop();
        startTimer.stop();
        _covering = false;
        visible = false;
        fx.progress = 0;
    }

    function release() {
        if (!playing)
            oldPath = "";
    }

    visible: false
    color: "transparent"
    mask: Region {}                 // empty input region: clicks go straight through

    WlrLayershell.namespace: win.wlrNamespace
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.exclusiveZone: -1

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }

    Timer {
        id: startTimer
        onTriggered: anim.restart()
    }

    NumberAnimation {
        id: anim
        target: fx
        property: "progress"
        from: 0
        to: 1
        duration: win.duration
        easing.type: Easing.Linear
        onFinished: {
            win._covering = false;
            win.visible = false;
            win.oldPath = "";       // frees the screen-sized image
        }
    }

    // Same framing as Noctalia's default fill mode ("crop"). Other fill modes will
    // not line up exactly with the wallpaper underneath.
    Image {
        id: oldImage
        anchors.fill: parent
        source: win.oldPath === "" ? "" : "file://" + win.oldPath
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false                // do not leave a screen-sized pixmap in Qt's cache
        sourceSize: win.screen
            ? Qt.size(win.screen.width * win.screen.devicePixelRatio, win.screen.height * win.screen.devicePixelRatio)
            : Qt.size(0, 0)
    }

    // The effect samples the image as displayed (cropped), not the raw texture.
    ShaderEffectSource {
        id: oldTex
        sourceItem: oldImage
        hideSource: true
        live: true
    }

    ShaderEffect {
        id: fx
        anchors.fill: parent
        visible: win._covering

        property variant source: oldTex
        property real progress: 0
        property vector2d size: Qt.vector2d(width, height)
        property real grain: Math.max(2, Math.round(height / 540))
        // Direction the sand travels: to the right, drifting slightly up.
        property vector2d wind: Qt.vector2d(0.9929, -0.1191)

        fragmentShader: Qt.resolvedUrl("sand.frag.qsb")

        onStatusChanged: {
            if (status === ShaderEffect.Error) {
                console.warn("wallpaperCarousel: sand shader failed to load: " + log);
                win.stop();
            }
        }
    }
}
