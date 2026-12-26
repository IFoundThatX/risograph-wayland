import QtQuick
import qs.services
import qs.ui

// The box: name, address, difficulty, time on it and the flags taken.
// The whole chip opens the target panel.
BarChip {
    id: root

    // The width the bar can spare between its two ends (Strip.qml sets it).
    // When that is short the chip gives way instead of covering them: an IPv6
    // address loses its middle first, down to an IPv4's width, then the
    // difficulty goes, then a long name all but some ten letters, then the
    // time on the box, then the name elides on and goes, then the address
    // does (the target panel shows them all). The crosshair and the flags
    // taken stay to the last, and when even they do not fit, the whole chip
    // goes.
    property real room: Infinity
    // With all of its parts: the bar's ends give way for that much.
    readonly property real whole: around + (Target.active ? base + flagsWidth + nameWidth + levelWidth + timeWidth : none.implicitWidth)

    // What is there is decided here, from how wide each part is, and none of
    // them is asked whether it is shown: while the chip is hidden Qt says no
    // for all, so a chip that was too wide for one moment (a recording begins,
    // a workspace opens) would never find its way back.
    readonly property real space: room - around
    readonly property real addressWidth: Math.ceil(uncutAddress.advanceWidth - address.font.letterSpacing)
    readonly property real addressLeast: Math.min(addressWidth, 128)
    readonly property real base: crosshair.width + row.spacing + addressWidth
    readonly property real flagsWidth: (Target.ownUser > 0 ? row.spacing + user.width : 0)
        + (Target.ownRoot > 0 ? row.spacing + rooted.width : 0)
    readonly property real nameWidth: Target.name !== "" ? Math.min(Math.ceil(uncut.advanceWidth), 180) + row.spacing : 0
    readonly property real levelWidth: Target.level !== "" ? row.spacing + level.width : 0
    readonly property real timeWidth: Target.started > 0 ? row.spacing + timer.implicitWidth : 0
    readonly property real least: crosshair.width + row.spacing + addressLeast + flagsWidth
        + Math.min(nameWidth, 96 + row.spacing)
    readonly property bool timeFits: timeWidth > 0 && least + timeWidth <= space
    readonly property bool levelFits: levelWidth > 0
        && base - addressWidth + addressLeast + flagsWidth + nameWidth + timeWidth + levelWidth <= space
    // What the name and the address share, and the part of each. Where there
    // is room for a name there is some for the address.
    readonly property real textRoom: space - crosshair.width - row.spacing - flagsWidth
        - (levelFits ? levelWidth : 0) - (timeFits ? timeWidth : 0)
    readonly property real nameRoom: Math.min(180, textRoom - row.spacing - addressLeast)
    readonly property bool nameFits: Target.name !== "" && nameRoom >= Math.min(uncut.advanceWidth, 32)
    readonly property real addressRoom: textRoom - (nameFits ? boxName.width + row.spacing : 0)
    readonly property bool addressFits: addressRoom >= Math.min(addressWidth, 48)

    visible: space >= (Target.active ? crosshair.width + flagsWidth : none.implicitWidth)
    onClicked: Ui.toggle("target")

    // What it ends with: a stamp or a keycap goes to its own edge, a word
    // keeps air behind it, and so does the crosshair when it is alone.
    readonly property bool framed: !Target.active || flagsWidth > 0 || (levelFits && !timeFits)
    before: Target.active ? crosshair.air : idle.air
    behind: framed ? 0 : (addressFits ? ending.after : crosshair.air)
    Drawn { id: ending; word: root.timeFits ? time : address }

    // Lower than elsewhere: there is air between it and the chip's own frame.
    component Tag: Stamp {
        padY: Theme.hair
    }

    // The name and the address are elided here, not by their Text: an eliding
    // Text keeps the width it was given, which leaves a gap after what is
    // left. Each is measured whole apart: the room for it must not depend on
    // how it was cut to fit that room.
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
    TextMetrics {
        id: uncutAddress
        text: Target.ip
        font: address.font
    }
    // The end of an IPv6 address tells one box from the next.
    TextMetrics {
        id: fittedAddress
        text: Target.ip
        font: address.font
        elide: Text.ElideMiddle
        elideWidth: root.addressRoom
    }

    Row {
        id: row
        visible: Target.active
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.near

        Icon {
            id: crosshair
            beside: true
            anchors.verticalCenter: parent.verticalCenter
            name: "crosshair"
            color: Theme.red
        }
        Label {
            id: boxName
            anchors.verticalCenter: parent.verticalCenter
            visible: root.nameFits
            text: fitted.elidedText
            // Never wider than the room it was fitted to: the rendered text can
            // come out a fraction of a pixel wider.
            width: Math.min(Math.ceil(implicitWidth), Math.max(0, root.nameRoom))
            size: Theme.sizeTitle
            font.family: Theme.display
        }
        // On the name's baseline: letters of two sizes.
        Meta {
            id: address
            anchors.baseline: boxName.baseline
            visible: root.addressFits
            text: root.addressRoom < root.addressWidth ? fittedAddress.elidedText : Target.ip
            width: Math.min(Math.ceil(implicitWidth), Math.max(0, root.addressRoom))
            color: Theme.red
            caps: false
            size: Theme.sizeText
        }
        Tag {
            id: level
            anchors.verticalCenter: parent.verticalCenter
            visible: root.levelFits
            text: Target.level
            star: true
            fill: Theme.levelColor(Target.level)
            ink: Theme.levelText(Target.level)
            rotation: -Theme.tilt
        }
        Row {
            id: timer
            anchors.verticalCenter: parent.verticalCenter
            visible: root.timeFits
            spacing: Theme.tight
            Icon {
                beside: true
                anchors.verticalCenter: parent.verticalCenter
                name: "timer"
                color: Theme.mutedFg
            }
            Meta {
                id: time
                anchors.verticalCenter: parent.verticalCenter
                text: Target.clock
                caps: false
            }
        }
        Tag {
            id: user
            anchors.verticalCenter: parent.verticalCenter
            visible: Target.ownUser > 0
            text: "user"
            icon: "check"
            fill: Theme.cyan
            ink: Theme.stampInk
        }
        Tag {
            id: rooted
            anchors.verticalCenter: parent.verticalCenter
            visible: Target.ownRoot > 0
            text: "root"
            icon: "crown"
            fill: Theme.red
            ink: Theme.redInk
        }
    }

    Row {
        id: none
        visible: !Target.active
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.near

        Icon {
            id: idle
            beside: true
            anchors.verticalCenter: parent.verticalCenter
            name: "crosshair"
            color: Theme.mutedFg
        }
        Meta {
            anchors.verticalCenter: parent.verticalCenter
            text: "No target"
        }
        Kbd {
            anchors.verticalCenter: parent.verticalCenter
            keys: ["SUPER", "T"]
            quiet: true
        }
    }
}
