import QtQuick
import Quickshell
import qs.services
import qs.ui

// Lock, log out, restart, shut down: four tiles, arrows or the letter.
// Opening the panel is the confirmation; nothing here fires by accident
// from a search.
Sheet {
    id: root

    label: "session · " + (Quickshell.env("USER") || "")
    width: 4 * 132 + 3 * 14 + 2 * pad

    property int current: 0

    readonly property var items: [
        { key: "L", name: "Lock", icon: "lock", danger: false, run: () => Session.lock() },
        { key: "E", name: "Log out", icon: "log-out", danger: false, run: () => Sway.dispatch("exit") },
        { key: "R", name: "Restart", icon: "rotate-ccw", danger: true, run: () => Quickshell.execDetached(["systemctl", "reboot"]) },
        { key: "S", name: "Shut down", icon: "power", danger: true, run: () => Quickshell.execDetached(["systemctl", "poweroff"]) }
    ]

    function choose(i: int): void {
        const item = items[i];
        Ui.close();
        item.run();
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Left || event.key === Qt.Key_H || event.key === Qt.Key_Backtab) {
            current = (current + items.length - 1) % items.length;
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
            current = (current + 1) % items.length;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            choose(current);
        } else {
            const i = items.findIndex(it => it.key === event.text.toUpperCase());
            if (i < 0) return;
            choose(i);
        }
        event.accepted = true;
    }

    Row {
        spacing: 14
        Repeater {
            model: root.items
            Raised {
                id: tile
                required property var modelData
                required property int index
                readonly property bool selected: root.current === index

                width: 132
                height: 132
                interactive: true
                lifted: selected || hovered
                focusRing: selected
                fill: selected && modelData.danger ? Theme.red : (selected ? Theme.accent : Theme.card)
                onClicked: root.choose(index)

                Column {
                    anchors.centerIn: parent
                    spacing: 10
                    Icon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: tile.modelData.icon
                        size: 34
                        color: tile.selected && tile.modelData.danger ? Theme.onRed : Theme.fg
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tile.modelData.name
                        color: tile.selected && tile.modelData.danger ? Theme.onRed : Theme.fg
                        font.family: Theme.display
                        font.pixelSize: 16
                        font.weight: Font.Bold
                    }
                    Kbd {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tile.modelData.key
                        size: 10
                    }
                }
            }
        }
    }
}
