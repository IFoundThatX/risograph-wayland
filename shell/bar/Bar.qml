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

        Row {
            id: left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.gutter

            Logo {
                anchors.verticalCenter: parent.verticalCenter
            }
            Workspaces {
                anchors.verticalCenter: parent.verticalCenter
                // None for a moment when the screen is unplugged.
                output: root.modelData ? root.modelData.name : ""
            }
            Stamp {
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
                anchors.verticalCenter: parent.verticalCenter
            }
            Status {
                anchors.verticalCenter: parent.verticalCenter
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
