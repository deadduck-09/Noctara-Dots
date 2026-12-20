import QtQuick
import QtQuick.Effects
import Quickshell.Wayland

// Optional backdrop: a blurred still of the screen, taken as the overlay opens.
//
// Kept in its own file and loaded by a Loader only when backdropMode is "desktop",
// so ScreencopyView does not exist at all otherwise. ScreencopyView relies on Qt
// internals, which makes it the piece most sensitive to a Qt version mismatch
// between Quickshell and the system.
Item {
    id: backdrop

    property var screenToCapture: null
    property bool shown: false
    readonly property bool hasContent: capture.hasContent
    signal captured

    visible: capture.hasContent
    opacity: backdrop.shown ? 1 : 0
    Behavior on opacity {
        NumberAnimation {
            duration: 150
        }
    }

    Item {
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            blurEnabled: true
            blur: 1.0
            blurMax: 64
            saturation: 0.1
        }

        ScreencopyView {
            id: capture
            anchors.centerIn: parent
            // Oversized so the blur has no transparent edge to bleed in from.
            width: parent.width * 1.06
            height: parent.height * 1.06
            captureSource: backdrop.screenToCapture
            live: false
            paintCursor: false
            onHasContentChanged: {
                if (hasContent)
                    backdrop.captured();
            }
        }
    }
}
