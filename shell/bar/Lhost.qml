import QtQuick
import qs.services
import qs.ui

// LHOST: the address a reverse shell calls back to. Cyan shield when it is
// a VPN; a click copies it.
Raised {
    id: root

    elev: Theme.elevSmall
    radius: Theme.radiusTile
    interactive: Net.online
    implicitHeight: 32
    implicitWidth: row.implicitWidth + 22
    fill: hovered ? Theme.accent : Theme.card
    onClicked: Riso.run(["copy", "lhost"])

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: !Net.online ? "unplug" : (Net.vpn ? "shield-check" : "network")
            size: 15
            color: !Net.online ? Theme.red : (Net.vpn ? Theme.cyan : Theme.mutedFg)
        }
        Meta {
            anchors.verticalCenter: parent.verticalCenter
            text: Net.online ? Net.iface : "offline"
            color: !Net.online ? Theme.red : Theme.mutedFg
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: Net.online
            text: Net.lhost
            color: Theme.fg
            font.family: Theme.mono
            font.pixelSize: 14
            font.weight: Font.Bold
        }
    }
}
