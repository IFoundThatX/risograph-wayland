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

    Drawn { id: drawn; word: label }
    Row {
        id: row
        readonly property real before: root.dot.a > 0 ? 0 : root.icon !== "" ? sign.air : root.star ? rating.air : drawn.before
        x: Math.round((parent.width - width - before + drawn.after) / 2)
        anchors.verticalCenter: parent.verticalCenter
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
            id: sign
            beside: true
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: root.iconSize
            color: root.ink
        }
        // In the label's face and on its baseline: the default font's star
        // hangs below the capitals. As wide as it is drawn, like an icon.
        Label {
            id: rating
            readonly property real air: star.from - Math.round(star.from)
            visible: root.star
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(star.to) - Math.round(star.from)
            leftPadding: -Math.round(star.from)
            text: "★"
            opacity: 0.6
            color: root.ink
            size: root.size
            Drawn { id: star; word: rating }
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
