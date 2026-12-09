import QtQuick
import qs.services

// An ink splat for a click that did something: a ring spreads from the point
// and a few droplets fly off. Parent it to the thing that was hit and call
// burst(); nothing is drawn between bursts.
Item {
    id: root

    property color color: Theme.hilite
    property real reach: 26

    property real travel: 0
    property real dropOpacity: 0

    width: 0
    height: 0
    visible: anim.running

    function burst() {
        if (Motion.enabled) anim.restart()
    }

    Rectangle {
        id: ring
        width: root.reach * 2
        height: width
        x: -width / 2
        y: -height / 2
        radius: width / 2
        color: "transparent"
        border.width: 3
        border.color: root.color
        scale: 0.2
    }

    Repeater {
        model: 7

        delegate: Rectangle {
            required property int index
            readonly property real angle: index / 7 * Math.PI * 2 + 0.4
            width: 5 - index % 3
            height: width
            radius: width / 2
            color: root.color
            opacity: root.dropOpacity
            x: Math.cos(angle) * root.travel * root.reach * (1 - index % 2 * 0.25) - width / 2
            y: Math.sin(angle) * root.travel * root.reach * (1 - index % 2 * 0.25) - height / 2
        }
    }

    ParallelAnimation {
        id: anim
        NumberAnimation { target: ring; property: "scale"; from: 0.2; to: 1; duration: Motion.slow; easing.type: Easing.OutCubic }
        NumberAnimation { target: ring; property: "opacity"; from: 1; to: 0; duration: Motion.slow; easing.type: Easing.InQuad }
        NumberAnimation { target: root; property: "travel"; from: 0.3; to: 1.15; duration: Motion.slow; easing.type: Easing.OutQuart }
        NumberAnimation { target: root; property: "dropOpacity"; from: 1; to: 0; duration: Motion.slow; easing.type: Easing.InQuad }
    }
}
