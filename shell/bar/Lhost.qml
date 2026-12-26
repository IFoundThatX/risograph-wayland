import QtQuick
import qs.services
import qs.ui

// LHOST: the address a reverse shell calls back to. Cyan shield when it is
// a VPN; a click copies it, and under the pointer its icon says so.
BarChip {
    id: root

    // Whether the interface's name is there, and how wide the chip is with it:
    // Strip.qml decides.
    property bool named: true
    readonly property real whole: around + sign.width + Theme.near + iface.width + (Net.online ? Theme.near + address.width : 0)

    interactive: Net.online
    onClicked: Riso.run(["copy", "lhost"])
    before: sign.air
    behind: ending.after
    Drawn { id: ending; word: Net.online ? address : iface }

    Icon {
        id: sign
        beside: true
        anchors.verticalCenter: parent.verticalCenter
        name: !Net.online ? "unplug" : (root.hovered ? "clipboard-copy" : (Net.vpn ? "shield-check" : "network"))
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
        size: Theme.sizeText
    }
}
