import QtQuick
import qs.services

// .stamp: a small raised label, capitals in a 2px frame (difficulty,
// platform, flags). `star` puts the site's faded ★ before a difficulty.
Raised {
    id: root

    property string text: ""
    property string icon: ""
    property bool star: false
    property color ink: Theme.fg
    property color dot: "transparent"    // the platform badge's colour dot
    property real size: 12

    elev: Theme.elevSmall
    radius: Theme.radiusSmall
    implicitWidth: row.implicitWidth + 16
    implicitHeight: Math.round(size * 1.95)

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5

        Rectangle {
            visible: root.dot.a > 0
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(root.size * 0.75)
            height: width
            radius: width / 2
            color: root.dot
            border.width: 1.5
            border.color: Theme.line
        }
        Icon {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: root.size + 1
            color: root.ink
        }
        Text {
            visible: root.star
            anchors.verticalCenter: parent.verticalCenter
            text: "★"
            opacity: 0.6
            color: root.ink
            font.pixelSize: Math.round(root.size)
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: root.ink
            font.family: Theme.sans
            font.pixelSize: Math.round(root.size)
            font.weight: Font.Bold
            font.capitalization: Font.AllUppercase
            font.letterSpacing: root.size * 0.025
        }
    }
}
