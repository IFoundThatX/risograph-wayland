import QtQuick
import qs.services

// A key, as the cheat sheet prints it: a small stamp standing on a thicker
// bottom edge.
Item {
    id: root

    property string text: ""
    property color fill: Theme.surface
    property color ink: Theme.fg
    property color edge: Theme.line
    property bool lit: false

    implicitWidth: Math.max(22, label.implicitWidth + 12)
    implicitHeight: 22

    Rectangle {
        y: 3
        width: parent.width
        height: parent.height - 3
        radius: 4
        color: root.edge
    }

    Rectangle {
        width: parent.width
        height: parent.height - 3
        radius: 4
        color: root.lit ? Theme.hilite : root.fill
        border.width: 2
        border.color: root.edge

        Text {
            id: label
            anchors.centerIn: parent
            text: root.text
            color: root.lit ? Theme.onHilite : root.ink
            font.family: Theme.mono
            font.pixelSize: 10
            font.weight: Font.Bold
            font.letterSpacing: 0.4
            font.capitalization: Font.AllUppercase
        }
    }
}
