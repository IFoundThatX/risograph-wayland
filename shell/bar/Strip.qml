import QtQuick
import qs.services
import qs.ui

// What stands on the bar, from edge to edge: logo and workspaces on the
// left, the box in the middle, LHOST and the clock on the right.
Item {
    id: root

    // The screen's name, and the workspaces it has.
    property string output: ""
    property alias tabs: spaces.spaces

    // The box stands in the middle of the screen, so each end has half of
    // what the box leaves. On a narrow screen, with a recording, Quiet and
    // many workspaces, an end that takes more gives way before the box
    // moves aside: on the right first the day, then the name of LHOST's
    // interface; on the left the air around the workspaces' numbers. All
    // from widths that do not change when they go, or they would come and
    // go in turns.
    readonly property real half: (width - chip.whole) / 2 - Theme.gutter
    readonly property real leftWhole: logo.width + Theme.gutter + spaces.whole + (Sway.mode !== "default" ? Theme.gutter + mode.width : 0)
    readonly property real rightWhole: lhost.whole + Theme.gutter + status.whole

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
            tight: root.leftWhole > root.half
            output: root.output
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
            named: root.rightWhole - status.dayRoom <= root.half
        }
        Status {
            id: status
            anchors.verticalCenter: parent.verticalCenter
            dated: root.rightWhole <= root.half
        }
    }

    // Centred on the screen, but never over the two ends: it gets the room
    // between them and gives way to fit.
    TargetChip {
        id: chip
        anchors.verticalCenter: parent.verticalCenter
        readonly property real lo: left.width + Theme.gutter
        readonly property real hi: root.width - right.width - Theme.gutter - width
        room: root.width - left.width - right.width - 2 * Theme.gutter
        x: Math.round(Math.max(lo, Math.min((root.width - width) / 2, hi)))
    }
}
