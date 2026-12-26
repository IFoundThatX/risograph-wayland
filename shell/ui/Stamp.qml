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
    property real size: Theme.sizeSmall
    property real iconSize: size + 1
    property int padX: Theme.near
    property int padY: Theme.tight
    property alias spacing: row.spacing

    elev: Theme.elevSmall
    radius: Theme.radiusSmall
    implicitWidth: Math.ceil(row.implicitWidth) + 2 * (Theme.border + padX)
    implicitHeight: label.cap + 2 * (Theme.border + padY)

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Theme.tight

        // As tall as the capitals beside it.
        Rectangle {
            visible: root.dot.a > 0
            anchors.verticalCenter: parent.verticalCenter
            width: label.cap
            height: width
            radius: width / 2
            color: root.dot
            border.width: 1.5
            border.color: Theme.line
        }
        Icon {
            beside: true
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: root.iconSize
            color: root.ink
        }
        // In the label's face and on its baseline: the default font's star
        // hangs below the capitals.
        Label {
            visible: root.star
            anchors.verticalCenter: parent.verticalCenter
            text: "★"
            opacity: 0.6
            color: root.ink
            size: root.size
        }
        Label {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: root.ink
            size: root.size
            font.capitalization: Font.AllUppercase
            font.letterSpacing: size * 0.025
        }
    }
}
