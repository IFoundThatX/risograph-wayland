import QtQuick
import qs.services

// One of a set (platform, difficulty, theme): flat and framed when idle,
// raised and filled when chosen, cyan when it has the keyboard.
Raised {
    id: root

    property string text: ""
    property string icon: ""
    property bool chosen: false
    property color chosenFill: Theme.accent
    property color chosenInk: Theme.fg
    property color dot: "transparent"
    property bool star: false

    interactive: true
    activeFocusOnTab: true
    focusRing: activeFocus
    lifted: false
    elev: chosen ? Theme.elevSmall : 0
    radius: Theme.radiusSmall
    fill: chosen ? chosenFill : (hovered ? Theme.accent : Theme.card)
    edge: focusRing ? Theme.cyan : (chosen ? Theme.line : Qt.rgba(Theme.line.r, Theme.line.g, Theme.line.b, 0.55))
    implicitHeight: 32
    implicitWidth: row.implicitWidth + 22

    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6

        Rectangle {
            visible: root.dot.a > 0
            anchors.verticalCenter: parent.verticalCenter
            width: 9
            height: 9
            radius: 4.5
            color: root.dot
            border.width: 1.5
            border.color: Theme.line
        }
        Icon {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: 14
            color: label.color
        }
        Text {
            visible: root.star
            anchors.verticalCenter: parent.verticalCenter
            text: "★"
            opacity: 0.6
            color: label.color
            font.pixelSize: 12
        }
        Text {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: root.chosen ? root.chosenInk : Theme.mutedFg
            font.family: Theme.sans
            font.pixelSize: 12
            font.weight: Font.Bold
            font.capitalization: Font.AllUppercase
            font.letterSpacing: 0.3
        }
    }
}
