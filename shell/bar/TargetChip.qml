import QtQuick
import qs.services
import qs.ui

// The box: name, address, difficulty, time on it and the flags taken.
// The whole chip opens the target panel.
Raised {
    id: root

    elev: Theme.elevSmall
    radius: Theme.radiusTile
    interactive: true
    implicitHeight: 32
    implicitWidth: (Target.active ? row.implicitWidth : idle.implicitWidth) + 24
    fill: hovered ? Theme.accent : Theme.card
    onClicked: Ui.toggle("target")

    Row {
        id: row
        visible: Target.active
        anchors.centerIn: parent
        spacing: 10

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "crosshair"
            size: 16
            color: Theme.red
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: Target.name !== ""
            text: Target.name
            color: Theme.fg
            font.family: Theme.display
            font.pixelSize: 15
            font.weight: Font.Bold
            elide: Text.ElideRight
            width: Math.min(implicitWidth, 180)
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Target.ip
            color: Theme.red
            font.family: Theme.mono
            font.pixelSize: 14
            font.weight: Font.Bold
        }
        Stamp {
            anchors.verticalCenter: parent.verticalCenter
            visible: Target.level !== ""
            text: Target.level
            star: true
            size: 10.5
            fill: Theme.levelColor(Target.level)
            ink: Theme.levelText(Target.level)
            rotation: -Theme.tilt
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            visible: Target.started > 0
            spacing: 4
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "timer"
                size: 13
                color: Theme.mutedFg
            }
            Meta {
                anchors.verticalCenter: parent.verticalCenter
                text: Target.clock
                caps: false
            }
        }
        Stamp {
            anchors.verticalCenter: parent.verticalCenter
            visible: Target.ownUser > 0
            text: "user"
            icon: "check"
            size: 10.5
            fill: Theme.cyan
            ink: Theme.stampInk
        }
        Stamp {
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
        id: idle
        visible: !Target.active
        anchors.centerIn: parent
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
            text: "SUPER T"
            size: 9.5
            quiet: true
        }
    }
}
