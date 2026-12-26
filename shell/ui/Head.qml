import QtQuick
import qs.services

// The coloured head of a card, round at its two upper corners to sit inside
// the frame. Children go on it.
//
// Three plain rectangles, not one with a radius for some of its corners: in
// a virtual machine without 3D, Qt cuts such corners out of the window, and
// the wallpaper shines through them. The first, in the frame's colour, is
// what stands between the round corner and the frame.
Item {
    id: root

    property real inset: Theme.border      // the frame it sits in
    property color color: Theme.term
    property color edge: Theme.line        // that frame's colour
    readonly property real radius: Math.max(0, Theme.radius - inset)

    x: inset
    y: inset
    width: parent ? parent.width - 2 * inset : 0

    Rectangle {
        width: parent.width
        height: root.radius
        color: root.edge
        antialiasing: true
    }
    Rectangle {
        width: parent.width
        height: 2 * root.radius
        radius: root.radius
        color: root.color
        antialiasing: true
    }
    Rectangle {
        y: root.radius
        width: parent.width
        height: parent.height - y
        color: root.color
        antialiasing: true
    }
}
