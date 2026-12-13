import QtQuick
import qs.services

// The site's terminal title bar (code blocks, the case file): the three
// dots and a label in capitals, on the constant terminal colour, with a 2px
// rule under it. Put it at the top of a Raised; it rounds its top corners
// to sit inside the frame. Children go at its right end (the key sheet's
// path, which keeps its case).
Rectangle {
    id: root

    property string label: ""
    property real inset: Theme.border      // the frame it sits in
    default property alias trailing: trail.data

    x: inset
    y: inset
    width: parent ? parent.width - 2 * inset : 0
    implicitHeight: 34
    color: Theme.term
    topLeftRadius: Math.max(0, Theme.radius - inset)
    topRightRadius: Math.max(0, Theme.radius - inset)
    antialiasing: true

    Dots {
        id: dots
        x: 13
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -1
    }

    Meta {
        anchors.left: dots.right
        anchors.leftMargin: 14
        anchors.right: trail.left
        anchors.rightMargin: 10
        anchors.verticalCenter: dots.verticalCenter
        text: root.label
        color: Theme.termText
        size: 11
        tracking: 0.08
    }

    // As far in from the right as the dots are from the left.
    Row {
        id: trail
        anchors.right: parent.right
        anchors.rightMargin: dots.x
        anchors.verticalCenter: dots.verticalCenter
        spacing: 6
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: Theme.border
        color: Theme.line
    }
}
