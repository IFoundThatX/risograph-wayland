import QtQuick
import qs.services
import qs.ui

// The box: name, address, difficulty, time on it and the flags taken.
// The whole chip opens the target panel.
BarChip {
    id: root

    // The width the bar can spare between its two ends (Bar.qml sets it).
    // When that is short the chip gives way instead of covering them: the
    // difficulty goes first, then an IPv6 address loses its middle, down to
    // an IPv4's width, and a long name all but some ten letters, then the
    // time on the box goes, then the name elides on and goes, then the
    // address does (the target panel shows them all). The crosshair and the
    // flags taken stay to the last, and when even they do not fit, the whole
    // chip goes.
    property real room: Infinity
    // With all of its parts: the bar's ends give way for that much.
    readonly property real whole: 2 * padX + (Target.active ? base + flagsWidth + nameWidth + levelWidth + timeWidth : none.implicitWidth)

    readonly property real space: room - 2 * padX
    readonly property real base: crosshair.width + row.spacing + address.implicitWidth
    // Each part's width counts whether it is shown or not, and whether it
    // fits is decided here, not read back from its `visible`: that turns
    // false for every part while the chip is hidden, and the name would then
    // be given room that the shown chip does not have.
    readonly property real flagsWidth: (Target.ownUser > 0 ? row.spacing + user.width : 0)
        + (Target.ownRoot > 0 ? row.spacing + rooted.width : 0)
    readonly property real nameWidth: Target.name !== "" ? Math.min(uncut.advanceWidth, 180) + row.spacing : 0
    readonly property real levelWidth: Target.level !== "" ? row.spacing + level.width : 0
    readonly property real timeWidth: Target.started > 0 ? row.spacing + timer.implicitWidth : 0
    readonly property real least: crosshair.width + row.spacing + Math.min(address.implicitWidth, 128) + flagsWidth
        + Math.min(nameWidth, 96 + row.spacing)
    readonly property bool timeFits: timeWidth > 0 && least + timeWidth <= space
    readonly property bool levelFits: levelWidth > 0 && base + flagsWidth + nameWidth + timeWidth + levelWidth <= space
    // What the name and the address share, and the name's part of it.
    readonly property real textRoom: space - crosshair.width - row.spacing - flagsWidth
        - (levelFits ? levelWidth : 0) - (timeFits ? timeWidth : 0)
    readonly property real nameRoom: Math.min(180, textRoom - row.spacing - Math.min(address.implicitWidth, 128))

    visible: implicitWidth <= Math.ceil(room)
    onClicked: Ui.toggle("target")

    // The name is elided here, not by its Text: an eliding Text keeps the
    // width it was given, which leaves a gap after the ellipsis. The whole
    // name is measured apart: the room left for it must not depend on how
    // it was cut to fit that room.
    TextMetrics {
        id: uncut
        text: Target.name
        font: boxName.font
    }
    TextMetrics {
        id: fitted
        text: Target.name
        font: boxName.font
        elide: Text.ElideRight
        elideWidth: root.nameRoom
    }

    Row {
        id: row
        visible: Target.active
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        Icon {
            id: crosshair
            anchors.verticalCenter: parent.verticalCenter
            name: "crosshair"
            size: 16
            color: Theme.red
        }
        Text {
            id: boxName
            anchors.verticalCenter: parent.verticalCenter
            visible: Target.name !== "" && root.nameRoom >= Math.min(uncut.advanceWidth, 32)
            text: fitted.elidedText
            // Never wider than the room it was fitted to: the rendered text can
            // come out a fraction of a pixel wider, and the chip would hide.
            width: Math.min(implicitWidth, Math.max(0, root.nameRoom))
            color: Theme.fg
            font.family: Theme.display
            font.pixelSize: 15
            font.weight: Font.Bold
        }
        // On the name's baseline: the two fonts' line boxes differ.
        Meta {
            id: address
            readonly property real room: root.textRoom - (boxName.visible ? boxName.width + row.spacing : 0)
            anchors.baseline: boxName.baseline
            visible: room >= Math.min(implicitWidth, 48)
            width: Math.min(implicitWidth, Math.max(0, room))
            text: Target.ip
            // The end of an IPv6 address tells one box from the next.
            elide: Text.ElideMiddle
            color: Theme.red
            caps: false
            size: 14
            tracking: 0
        }
        Stamp {
            id: level
            anchors.verticalCenter: parent.verticalCenter
            visible: root.levelFits
            text: Target.level
            star: true
            size: 10.5
            fill: Theme.levelColor(Target.level)
            ink: Theme.levelText(Target.level)
            rotation: -Theme.tilt
        }
        Row {
            id: timer
            anchors.baseline: boxName.baseline
            baselineOffset: clock.y + clock.baselineOffset
            visible: root.timeFits
            spacing: 4
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "timer"
                size: 13
                color: Theme.mutedFg
            }
            Meta {
                id: clock
                anchors.verticalCenter: parent.verticalCenter
                text: Target.clock
                caps: false
            }
        }
        Stamp {
            id: user
            anchors.verticalCenter: parent.verticalCenter
            visible: Target.ownUser > 0
            text: "user"
            icon: "check"
            size: 10.5
            fill: Theme.cyan
            ink: Theme.stampInk
        }
        Stamp {
            id: rooted
            anchors.verticalCenter: parent.verticalCenter
            visible: Target.ownRoot > 0
            text: "root"
            icon: "crown"
            size: 10.5
            fill: Theme.red
            ink: Theme.redInk
        }
    }

    Row {
        id: none
        visible: !Target.active
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "crosshair"
            size: 15
            color: Theme.mutedFg
        }
        Meta {
            anchors.verticalCenter: parent.verticalCenter
            text: "No target"
        }
        Kbd {
            anchors.verticalCenter: parent.verticalCenter
            keys: ["SUPER", "T"]
            size: 9.5
            quiet: true
        }
    }
}
