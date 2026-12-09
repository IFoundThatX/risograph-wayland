import QtQuick
import qs.services

// A notice's remaining time as a row of halftone dots, burning down from the
// right. It steps (a dot at a time) rather than sliding, so a six-second
// notice costs a dozen small repaints, not 360 frames.
Row {
    id: root

    property real progress: 1           // 1 full .. 0 spent
    property int count: 12
    property color color: Theme.fgDim
    property real dot: 4
    readonly property int lit: Math.ceil(Math.max(0, Math.min(1, progress)) * count)

    spacing: dot

    Repeater {
        model: root.count

        delegate: Rectangle {
            required property int index
            width: root.dot
            height: root.dot
            radius: root.dot / 2
            color: root.color
            opacity: index < root.lit ? 0.9 : 0.15
            scale: index < root.lit ? 1 : 0.6
            Behavior on scale { NumberAnimation { duration: Motion.fast } }
        }
    }
}
