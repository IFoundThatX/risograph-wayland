import QtQuick
import qs.services

// The site's terminal title bar (code blocks, the case file): the three
// dots and a label in capitals, on the constant terminal colour, with a 2px
// rule under it. Put it at the top of a Raised. Children go at its right end
// (the key sheet's path, which keeps its case), and for a moment a message in
// their place. Both ends stand over what the panel holds.
Head {
    id: root

    property string label: ""
    property real size: Theme.sizeSmall
    property Said said: null         // a message while the panel is open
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
            anchors.right: root.said ? message.left : trail.left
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
            opacity: root.said ? 0 : 1
        }
        // The value takes the room the label leaves, and at least that of an
        // address: of a long path the middle goes, of what a notice says the
        // end. It is cut here and not by its Text, which would leave a gap at
        // the end of the line.
        TextMetrics {
            id: fitted
            // A level keeps room for 100%, and the words before it stand.
            text: !root.said ? "" : (root.said.meter ? root.said.big.padStart(4) : root.said.big)
            font: value.font
            elide: root.said && root.said.kind === "notice" ? Text.ElideRight : Text.ElideMiddle
            elideWidth: Math.max(120, line.width - name.x - name.implicitWidth - Theme.gutter - value.x)
        }
        Row {
            id: message
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.near
            visible: root.said !== null

            Icon {
                beside: true
                anchors.verticalCenter: parent.verticalCenter
                name: root.said ? root.said.icon : ""
                color: Theme.dotYellow
            }
            Meta {
                anchors.verticalCenter: parent.verticalCenter
                text: root.said ? root.said.title : ""
                color: Theme.termText
            }
            Meta {
                id: value
                anchors.verticalCenter: parent.verticalCenter
                visible: text !== ""
                text: fitted.elidedText
                caps: false
                color: Theme.dotYellow
            }
        }
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: Theme.border
        color: Theme.line
    }
}
