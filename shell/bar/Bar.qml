import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.ui

// The top bar: the site's navbar (card, 3px rule under it). Logo and
// workspaces on the left, the box in the middle, LHOST and the clock on
// the right.
PanelWindow {
    id: root

    required property var modelData

    screen: modelData
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.barHeight
    color: Theme.card
    WlrLayershell.namespace: "risograph-bar"
    WlrLayershell.layer: WlrLayer.Top

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: Theme.borderLarge
        color: Theme.line
    }

    Item {
        id: content
        anchors.fill: parent
        anchors.bottomMargin: Theme.borderLarge
        anchors.leftMargin: Theme.edge
        anchors.rightMargin: Theme.edge

        // On a narrow screen, with a recording, Quiet and many workspaces, the
        // ends give way before the box in the middle does: first the day,
        // then the name of LHOST's interface, then the air around the
        // workspaces' numbers. All three from widths that do not change when
        // they go, or they would come and go in turns.
        readonly property real lack: logo.width + spaces.whole + (mode.visible ? mode.width + Theme.gutter : 0)
            + chip.whole + lhost.whole + status.whole + 4 * Theme.gutter - width

        Row {
            id: left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.gutter

            Logo {
                id: logo
                anchors.verticalCenter: parent.verticalCenter
            }
            Workspaces {
                id: spaces
                anchors.verticalCenter: parent.verticalCenter
                tight: content.lack > status.dayRoom + lhost.nameRoom
                // None for a moment when the screen is unplugged.
                output: root.modelData ? root.modelData.name : ""
            }
            Stamp {
                id: mode
                anchors.verticalCenter: parent.verticalCenter
                visible: Sway.mode !== "default"
                text: Sway.mode
                fill: Theme.yellow
                ink: Theme.stampInk
                rotation: -Theme.tilt
            }
        }

        Row {
            id: right
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.gutter

            Lhost {
                id: lhost
                anchors.verticalCenter: parent.verticalCenter
                named: content.lack <= status.dayRoom
            }
            Status {
                id: status
                anchors.verticalCenter: parent.verticalCenter
                dated: content.lack <= 0
            }
        }

        // Centred on the screen, but never over the two ends: it gets the
        // room between them and gives way to fit.
        TargetChip {
            id: chip
            anchors.verticalCenter: parent.verticalCenter
            readonly property real lo: left.width + Theme.gutter
            readonly property real hi: content.width - right.width - Theme.gutter - width
            room: content.width - left.width - right.width - 2 * Theme.gutter
            x: Math.max(lo, Math.min((content.width - width) / 2, hi))
        }
    }
}
