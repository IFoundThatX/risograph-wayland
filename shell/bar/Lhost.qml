import QtQuick
import qs.services
import qs.ui

// LHOST: the address a reverse shell calls back to. Cyan shield when it is
// a VPN; a click copies it, and under the pointer its icon says so.
BarChip {
    id: root

    // Whether the interface's name is there, how much it takes, and how wide
    // the chip is with it: Bar.qml decides.
    property bool named: true
    readonly property real nameRoom: Net.online ? iface.implicitWidth + 8 : 0
    readonly property real whole: 2 * padX + sign.width + 8 + iface.implicitWidth + (Net.online ? 8 + address.implicitWidth : 0)

    interactive: Net.online
    onClicked: Riso.run(["copy", "lhost"])

    Icon {
        id: sign
        anchors.verticalCenter: parent.verticalCenter
        name: !Net.online ? "unplug" : (root.hovered ? "clipboard-copy" : (Net.vpn ? "shield-check" : "network"))
        size: 15
        color: !Net.online ? Theme.red : (Net.vpn ? Theme.cyan : (root.hovered ? Theme.fg : Theme.mutedFg))
    }
    Meta {
        id: iface
        anchors.verticalCenter: parent.verticalCenter
        visible: root.named || !Net.online
        text: Net.online ? Net.iface : "offline"
        color: !Net.online ? Theme.red : Theme.mutedFg
    }
    Meta {
        id: address
        anchors.verticalCenter: parent.verticalCenter
        visible: Net.online
        text: Net.lhost
        color: Theme.fg
        caps: false
        size: 14
        tracking: 0
    }
}
