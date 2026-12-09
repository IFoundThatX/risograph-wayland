import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// The desk: one per output, on the background layer, under every window.
//
// It is the sheet the windows are cut from: the paper colour, the theme's
// wallpaper composition over it, and, under each visible window, the hard
// offset shadow the site's cards cast: the misregistered plate, 4px right
// and down, no blur. The shadows are printed here rather than by the
// compositor, so sway needs no effects and renders on the CPU: in the gaps
// between tiles, each window stands off the paper.
//
// Everything here is drawn for what it costs a VM. Whatever changes on the
// desk, sway composites again with every window over it, and a VM's display
// ships it to the host. So nothing here ever fades the whole screen:
//
//   - a new picture is rolled on, top to bottom, in bands: each band is
//     printed once, and only the band changes in each frame
//   - a shadow is only the L of it that shows (a strip down the right edge
//     and one along the bottom), not a window-sized block under the window:
//     when a window opens or a tile is resized, a few thin strips change,
//     not the whole area under it; a new window's shadow grows out from
//     under it
//   - the paper under the picture takes the theme's final colour at once;
//     the picture covers it anyway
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
    color: Theme.target("BG")

    readonly property real dpr: desk.screen ? desk.screen.devicePixelRatio : 1
    readonly property size pixels: Qt.size(desk.width * dpr, desk.height * dpr)

    // ---- the picture ----
    // `pic` shows the picture. A new one is rolled on over it, band by band,
    // and then becomes `pic` (the same pixels, shared through the image
    // cache, so nothing is decoded twice).
    readonly property string want: Display.picture
    property string incoming: ""
    property real inked: 0              // how far down the roller has got, 0..1
    readonly property int bandHeight: 40
    readonly property int bands: Math.max(1, Math.ceil(desk.height / bandHeight))
    readonly property int bandsInked: Math.floor(inked * bands + 0.001)

    onWantChanged: take()
    Component.onCompleted: take()

    function take() {
        settle()                        // a roll under way finishes at once
        if (want === "") {
            pic.source = ""
            return
        }
        if (want !== pic.source.toString()) incoming = want
    }

    // the new picture is decoded: roll it on (over plain paper, or with
    // MOTION=off, it is simply there)
    function roll() {
        if (!Motion.enabled || pic.source.toString() === "") settle()
        else roller.restart()
    }

    // Done, or cut short by yet another picture: the new one becomes the
    // picture, and the bands go.
    function settle() {
        roller.stop()
        if (incoming !== "") pic.source = incoming
        incoming = ""
        inked = 0
    }

    // one hidden copy says when the new picture is ready
    Image {
        id: probe
        visible: false
        source: desk.incoming
        sourceSize: desk.pixels
        asynchronous: true
        onStatusChanged: if (status === Image.Ready && desk.incoming !== "") desk.roll()
    }

    Image {
        id: pic
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: false
        sourceSize: desk.pixels
    }

    NumberAnimation {
        id: roller
        target: desk
        property: "inked"
        from: 0
        to: 1
        duration: Motion.slow
        easing.type: Easing.InOutQuad
        onFinished: desk.settle()
    }

    Repeater {
        model: desk.incoming !== "" ? desk.bands : 0

        Item {
            required property int index
            y: index * desk.bandHeight
            width: desk.width
            height: Math.min(desk.bandHeight, desk.height - y)
            clip: true
            visible: index < desk.bandsInked

            Image {
                y: -parent.y
                width: desk.width
                height: desk.height
                source: desk.incoming
                sourceSize: desk.pixels
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: false
            }
        }
    }

    // the roller's edge, riding the line between the new ink and the old
    Rectangle {
        visible: roller.running && desk.bandsInked > 0 && desk.bandsInked < desk.bands
        y: desk.bandsInked * desk.bandHeight - height
        width: desk.width
        height: 3
        color: Theme.target("LINE")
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

            Item {
                id: shadow
                required property var modelData
                readonly property var v: modelData
                readonly property int offset: 4
                readonly property int px: v.x - (desk.screen ? desk.screen.x : 0)
                readonly property int py: v.y - (desk.screen ? desk.screen.y : 0)

                // grows out from under a new window; a moved or resized
                // window takes its shadow along at once, as sway moves it
                property real lift: Motion.enabled ? 0 : offset
                readonly property int depth: Math.round(lift)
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

                // down the right edge, the corner included
                Rectangle {
                    x: shadow.px + shadow.v.w
                    y: shadow.py + shadow.depth
                    width: shadow.depth
                    height: shadow.v.h
                    color: Theme.shadow
                }
                // along the bottom
                Rectangle {
                    x: shadow.px + shadow.depth
                    y: shadow.py + shadow.v.h
                    width: Math.max(0, shadow.v.w - shadow.depth)
                    height: shadow.depth
                    color: Theme.shadow
                }
            }
        }
    }
}
