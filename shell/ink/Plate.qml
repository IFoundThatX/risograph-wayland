import QtQuick
import qs.services

// The selection plate, printed in two inks that are not quite in register.
//
// A yellow plate marks what is selected; a second plate in another ink sits
// a few pixels down-right, which at rest reads as the plate's hard shadow.
// When the selection moves, the yellow plate springs to it at once and the
// second ink follows a beat later: the misregistration shows for a moment,
// then the plates come back into register.
Item {
    id: root

    property real tx: 0
    property real ty: 0
    property real tw: 0
    property real th: 0
    property color fill: Theme.hilite
    property color ghost: Theme.accent
    property color edge: Theme.line
    property real register: 3
    property int radius: 3
    property int rule: 2
    property bool springy: true

    // Its first placement is not a move: the plate is simply put there
    // (sliding in from the corner would read as a glitch), and moves from
    // there on.
    property bool placed: false
    onTwChanged: if (!placed && tw > 0) Qt.callLater(() => { root.placed = true })

    Rectangle {
        x: root.tx + root.register
        y: root.ty + root.register
        width: root.tw
        height: root.th
        radius: root.radius
        color: root.ghost
        visible: root.tw > 0

        Behavior on x { enabled: root.placed; NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard } }
        Behavior on y { enabled: root.placed; NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard } }
        Behavior on width { enabled: root.placed; NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard } }
        Behavior on height { enabled: root.placed; NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard } }
    }

    Rectangle {
        x: root.tx
        y: root.ty
        width: root.tw
        height: root.th
        radius: root.radius
        color: root.fill
        border.width: root.rule
        border.color: root.edge
        visible: root.tw > 0

        Behavior on x { enabled: root.placed; NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: root.springy ? Motion.popCurve : Motion.standard } }
        Behavior on y { enabled: root.placed; NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: root.springy ? Motion.popCurve : Motion.standard } }
        Behavior on width { enabled: root.placed; NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard } }
        Behavior on height { enabled: root.placed; NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard } }
    }
}
