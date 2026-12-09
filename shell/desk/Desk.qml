import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// The desk: one per output, on the background layer, under every window.
//
// It is the sheet the windows are cut from: the paper colour, the theme's
// wallpaper composition over it (cross-faded when the theme or the picture
// changes), and, under each visible window, the hard offset shadow the
// site's cards cast: the misregistered plate, 4px right and down, no blur.
// The shadows are printed here rather than by the compositor, so sway needs
// no effects and renders on the CPU: in the gaps between tiles, each window
// stands off the paper. A new window's shadow slides out from under it.
PanelWindow {
    id: desk

    required property var modelData
    screen: modelData

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "riso-desk"
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Theme.bg

    // ---- the picture ----
    // Two images take turns: the new one loads unseen, then fades in over
    // the old, which is then let go.
    property int front: 0
    readonly property string want: Display.wallpaper !== ""
        ? "file://" + Display.wallpaper + "?" + Display.generation : ""
    onWantChanged: swap()
    Component.onCompleted: swap()

    function swap() {
        const next = front === 0 ? pic1 : pic0
        if (want === "") {
            pic0.source = ""
            pic1.source = ""
            return
        }
        next.source = want
    }

    function shown(img) {
        if (img.source.toString() !== want) return
        const old = img === pic0 ? pic1 : pic0
        img.z = 1
        old.z = 0
        front = img === pic0 ? 0 : 1
        fade.target = img
        fade.restart()
    }

    NumberAnimation {
        id: fade
        property: "opacity"
        from: 0
        to: 1
        duration: Motion.slow
        easing.type: Easing.OutCubic
        onFinished: {
            const old = target === pic0 ? pic1 : pic0
            old.source = ""
        }
    }

    Image {
        id: pic0
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        smooth: false
        sourceSize: Qt.size(desk.width * (desk.screen ? desk.screen.devicePixelRatio : 1),
                            desk.height * (desk.screen ? desk.screen.devicePixelRatio : 1))
        opacity: 0
        onStatusChanged: if (status === Image.Ready) desk.shown(pic0)
    }

    Image {
        id: pic1
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        smooth: false
        sourceSize: pic0.sourceSize
        opacity: 0
        onStatusChanged: if (status === Image.Ready) desk.shown(pic1)
    }

    // ---- the shadows ----
    Item {
        anchors.fill: parent
        z: 2

        Repeater {
            model: ScriptModel {
                values: Wm.views.filter(v => v.output === (desk.screen ? desk.screen.name : ""))
                objectProp: "id"
            }

            Rectangle {
                id: shadow
                required property var modelData
                readonly property var v: modelData
                readonly property int offset: 4

                x: v.x - (desk.screen ? desk.screen.x : 0) + lift
                y: v.y - (desk.screen ? desk.screen.y : 0) + lift
                width: v.w
                height: v.h
                color: Theme.shadow

                // printed in: from under the window out to its offset
                property real lift: Motion.enabled ? 0 : offset
                Component.onCompleted: if (Motion.enabled) liftIn.start()
                NumberAnimation {
                    id: liftIn
                    target: shadow
                    property: "lift"
                    to: shadow.offset
                    duration: Motion.pop
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Motion.popCurve
                }
            }
        }
    }
}
