import QtQuick
import qs.services

// .btn: capitals in a raised frame. "default" is the red primary button,
// "outline" the card one; `small` is the 2px tier (h-9).
Raised {
    id: root

    property string text: ""
    property string icon: ""
    property string variant: "outline"
    property bool small: false
    property string key: ""      // a keycap hint after the label

    interactive: true
    activeFocusOnTab: true
    focusRing: activeFocus
    elev: small ? Theme.elevSmall : Theme.elevMedium
    fill: variant === "default" ? Theme.red : (hovered ? Theme.accent : Theme.card)
    opacity: enabled ? 1 : 0.5
    implicitHeight: small ? 32 : 38
    implicitWidth: row.implicitWidth + (small ? 22 : 30)

    Keys.onReturnPressed: if (enabled) clicked()
    Keys.onEnterPressed: if (enabled) clicked()
    Keys.onSpacePressed: if (enabled) clicked()

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 7

        Icon {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: root.small ? 14 : 16
            color: label.color
        }
        Text {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            visible: text !== ""
            color: root.variant === "default" ? Theme.redInk : Theme.fg
            font.family: Theme.sans
            font.pixelSize: root.small ? 12 : 14
            font.weight: Font.Bold
            font.capitalization: Font.AllUppercase
            font.letterSpacing: root.small ? 0.3 : 0.35
        }
        Kbd {
            visible: root.key !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.key
            size: 10
            quiet: true
        }
    }
}
