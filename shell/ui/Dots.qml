import QtQuick
import qs.services

// The terminal window's three dots: red, yellow, cyan.
Row {
    id: root

    property real size: 10

    spacing: Math.round(size * 0.6)

    Repeater {
        model: [Theme.dotRed, Theme.dotYellow, Theme.dotCyan]
        Rectangle {
            required property color modelData
            width: root.size
            height: root.size
            radius: root.size / 2
            color: modelData
            antialiasing: true
        }
    }
}
