import QtQuick
import qs.services

// The site's terminal title bar (code blocks, the case file): the three
// dots and a label in capitals, on the constant terminal colour, with a 2px
// rule under it. Put it at the top of a Raised. Children go at its right end
// (the key sheet's path, which keeps its case). Both ends stand over what the
// panel holds.
Head {
    id: root

    property string label: ""
    property real size: Theme.sizeSmall
    default property alias trailing: trail.data

    implicitHeight: name.cap + 2 * Theme.apart + Theme.border

    Item {
        id: line
        x: Theme.pad
        width: parent.width - 2 * x
        height: parent.height - Theme.border

        Dots {
            id: dots
            anchors.verticalCenter: parent.verticalCenter
            size: name.cap + Theme.hair
        }
        Meta {
            id: name
            anchors.left: dots.right
            anchors.leftMargin: Theme.gutter
            anchors.right: trail.left
            anchors.rightMargin: Theme.gutter
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            size: root.size
            color: Theme.termText
        }
        Row {
            id: trail
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.near
        }
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: Theme.border
        color: Theme.line
    }
}
