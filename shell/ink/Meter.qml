import QtQuick
import qs.services

// A level printed as a row of halftone dots. Dots that ink in pop as they
// land; `over` (above 100%) prints in the alert ink.
Row {
    id: root

    property real value: 0              // 0..1, may exceed 1
    property int count: 20
    property real dot: 8
    property color inkColor: Theme.accent
    property color blankColor: Theme.alpha(Theme.line, 0.45)
    property color overColor: Theme.alert
    property bool muted: false
    readonly property int lit: Math.max(0, Math.min(count, Math.round(Math.min(value, 1) * count)))

    spacing: dot * 0.5

    Repeater {
        model: root.count

        delegate: Rectangle {
            id: d
            required property int index
            readonly property bool inked: index < root.lit

            width: root.dot
            height: root.dot
            radius: root.dot / 2
            anchors.verticalCenter: parent.verticalCenter
            color: !inked ? root.blankColor
                 : root.muted ? Theme.alpha(root.inkColor, 0.35)
                 : (root.value > 1 && index >= root.count - Math.round((root.value - 1) * root.count)) ? root.overColor
                 : root.inkColor

            onInkedChanged: if (inked && Motion.enabled) landing.restart()

            NumberAnimation {
                id: landing
                target: d; property: "scale"
                from: 1.7; to: 1; duration: Motion.base
                easing.type: Easing.OutBack; easing.overshoot: 2.5
            }
        }
    }
}
