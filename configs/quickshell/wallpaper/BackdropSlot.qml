import QtQuick
import QtQuick.Effects

// One of the two full-screen layers of the wallpaper preview behind the carousel.
// Shows one wallpaper, cropped to the screen, and can erode it into blowing sand:
// `progress` 0 is the whole image, 1 is nothing left (see sand.frag). Everything
// under it shows through as the sand clears, so the preview stacks two of these.
Item {
    id: slot

    property string url: ""             // image to show; "" unloads it
    property real progress: 0
    property real blurAmount: 0         // 0..1, applied before the sand is cut out
    property vector2d wind: Qt.vector2d(0.9929, -0.1191)   // direction the sand travels

    // True once the image for `url` is decoded and can be shown.
    readonly property bool ready: slot.url !== "" && image.status === Image.Ready && image.source.toString() === slot.url
    signal loaded
    signal failed

    function clear() {
        progress = 0;
        opacity = 1;
        url = "";
    }

    // The wallpaper as it should look (cropped, blurred), drawn once into a texture
    // that the shader samples. Sampling it blurred keeps the sand grains crisp.
    Item {
        id: holder
        anchors.fill: parent
        layer.enabled: slot.blurAmount > 0
        layer.effect: MultiEffect {
            blurEnabled: true
            blur: slot.blurAmount
            blurMax: 64
            saturation: 0.1
        }

        Image {
            id: image
            anchors.centerIn: parent
            // Oversized when blurred so the blur has no transparent edge to bleed in from.
            width: parent.width * (slot.blurAmount > 0 ? 1.12 : 1)
            height: parent.height * (slot.blurAmount > 0 ? 1.12 : 1)
            source: slot.url
            fillMode: Image.PreserveAspectCrop
            // Capped: a dimmed preview does not need a 4K decode, and there are two of these.
            sourceSize: slot.width > 0 && slot.height > 0 ? Qt.size(Math.min(slot.width, 1600), Math.min(slot.height, 900)) : Qt.size(1280, 720)
            asynchronous: true
            cache: false
            onStatusChanged: {
                if (status === Image.Ready)
                    slot.loaded();
                else if (status === Image.Error)
                    slot.failed();
            }
        }
    }

    ShaderEffectSource {
        id: tex
        sourceItem: holder
        hideSource: true
        live: true
    }

    ShaderEffect {
        id: fx
        anchors.fill: parent
        visible: slot.ready

        property variant source: tex
        property real progress: slot.progress
        property vector2d size: Qt.vector2d(width, height)
        property real grain: Math.max(2, Math.round(height / 540))
        property vector2d wind: slot.wind

        fragmentShader: Qt.resolvedUrl("sand.frag.qsb")

        onStatusChanged: {
            if (status === ShaderEffect.Error)
                console.warn("wallpaper: sand shader failed to load: " + log);
        }
    }
}
