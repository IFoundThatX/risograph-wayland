import QtQuick
import qs.services
import qs.ui

// LHOST: the address a reverse shell calls back to. Cyan shield when it is
// a VPN; a click copies it, and under the pointer its icon says so.
BarChip {
    id: root

    interactive: Net.online
    onClicked: Riso.run(["copy", "lhost"])

    Icon {
        anchors.verticalCenter: parent.verticalCenter
        name: !Net.online ? "unplug" : (root.hovered ? "clipboard-copy" : (Net.vpn ? "shield-check" : "network"))
        size: 15
        color: !Net.online ? Theme.red : (Net.vpn ? Theme.cyan : (root.hovered ? Theme.fg : Theme.mutedFg))
    }
    Meta {
        anchors.verticalCenter: parent.verticalCenter
        text: Net.online ? Net.iface : "offline"
        color: !Net.online ? Theme.red : Theme.mutedFg
    }
    Meta {
        anchors.verticalCenter: parent.verticalCenter
        visible: Net.online
        text: Net.lhost
        color: Theme.fg
        caps: false
        size: 14
        tracking: 0
    }
}
