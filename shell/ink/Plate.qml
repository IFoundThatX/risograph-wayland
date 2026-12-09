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

    Rectangle {
        x: root.tx + root.register
        y: root.ty + root.register
        width: root.tw
        height: root.th
        radius: root.radius
        color: root.ghost
        visible: root.tw > 0

        Behavior on x { NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard } }
        Behavior on y { NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard } }
        Behavior on width { NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard } }
        Behavior on height { NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard } }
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

        Behavior on x { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: root.springy ? Motion.popCurve : Motion.standard } }
        Behavior on y { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: root.springy ? Motion.popCurve : Motion.standard } }
        Behavior on width { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard } }
        Behavior on height { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard } }
    }
}
