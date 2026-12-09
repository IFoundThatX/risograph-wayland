import QtQuick
import Quickshell
import qs.services
import qs.ink

// One balloon, inside the notices surface (Balloons.qml): in the top-right
// corner of the output you are on, under the bar, below the newer balloons.
//
// It arrives with the site's pop-in (up 10px from a -1deg tilt, on the
// overshooting curve), slides when the stack shifts, re-stamps when its
// notice is replaced, and leaves the site's way: tipping 1deg as it drops
// 8px and fades, in 200ms.
Item {
    id: win

    required property var modelData
    readonly property var notice: modelData
    // room around the card for the tilt and the starburst
    readonly property int margin: 16

    width: 360 + margin * 2
    height: Math.max(40, loader.height + margin * 2)
    x: 0
    y: 10 + slot - margin

    // where in the stack it sits; eases when a balloon above it leaves
    property real slot: Notices.offsetOf(notice)
    Behavior on slot {
        enabled: win.entered
        NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard }
    }
    property bool entered: false

    Binding {
        target: win.notice
        property: "height"
        value: loader.height
    }

    Binding {
        target: win.notice
        property: "hovered"
        value: loader.item ? loader.item.hovered : false
    }

    Item {
        id: sheet
        x: win.margin
        y: win.margin
        width: 360
        height: loader.height
        opacity: 0
        transform: [
            Translate { id: shift; y: 10 },
            Rotation { id: tilt; origin.x: sheet.width / 2; origin.y: sheet.height / 2; angle: -1 },
            Scale { id: stamp; origin.x: sheet.width / 2; origin.y: sheet.height / 2 }
        ]

        Loader {
            id: loader
            width: 360
            height: item ? item.implicitHeight : 0
            sourceComponent: win.notice.kind === "tty" ? tty : card
        }
    }

    Component {
        id: card
        NoticeCard { notice: win.notice; now: clock.date.getTime(); roomy: win.margin > 0 }
    }
    Component {
        id: tty
        TtyCard { notice: win.notice }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // ---- motion ----

    ParallelAnimation {
        id: enter
        running: true
        NumberAnimation { target: sheet; property: "opacity"; from: 0; to: 1; duration: Motion.fast }
        NumberAnimation { target: shift; property: "y"; from: 10; to: 0; duration: Motion.pop; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve }
        NumberAnimation { target: tilt; property: "angle"; from: -1; to: 0; duration: Motion.pop; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve }
        onFinished: win.entered = true
    }

    SequentialAnimation {
        id: restamp
        NumberAnimation { target: stamp; properties: "xScale,yScale"; to: 1.035; duration: Motion.quick; easing.type: Easing.OutQuad }
        NumberAnimation { target: stamp; properties: "xScale,yScale"; to: 1; duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve }
    }

    ParallelAnimation {
        id: leave
        NumberAnimation { target: sheet; property: "opacity"; to: 0; duration: Motion.enabled ? 200 : 0; easing.type: Easing.InQuad }
        NumberAnimation { target: shift; property: "y"; to: 8; duration: Motion.enabled ? 200 : 0; easing.type: Easing.InQuad }
        NumberAnimation { target: tilt; property: "angle"; to: 1; duration: Motion.enabled ? 200 : 0; easing.type: Easing.InQuad }
        onFinished: Notices.reap(win.notice)
    }

    Connections {
        target: win.notice
        function onLeavingChanged() {
            if (win.notice.leaving) {
                enter.stop()
                leave.start()
            }
        }
        function onGenerationChanged() { if (Motion.enabled) restamp.restart() }
    }
}
