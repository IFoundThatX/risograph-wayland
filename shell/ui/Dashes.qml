import QtQuick
import qs.services

// The site's dashed rule: a dash on either end, so that it begins and ends
// with what is above and below it, and between them one about every 10px, on
// whole pixels. `lit` of them, from the left, are in the ink; the others are
// spent (the time a notification has left).
Item {
    id: root

    property color ink: Theme.alpha(Theme.line, 0.5)
    property color spent: ink
    readonly property int count: Math.max(2, Math.round((width - Theme.tight) / 10) + 1)
    property int lit: count

    implicitHeight: Theme.hair

    Repeater {
        model: root.count
        Rectangle {
            required property int index
            x: Math.round(index * (root.width - width) / (root.count - 1))
            width: Theme.tight
            height: root.height
            color: index < root.lit ? root.ink : root.spent
        }
    }
}
