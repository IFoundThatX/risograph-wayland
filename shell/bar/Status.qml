import QtQuick
import qs.services
import qs.ui

// Recording, Quiet, the clock and the power button: the bar's right end.
Row {
    id: root

    spacing: 12

    // REC: a red stamp with a hard-blinking dot and the running time.
    Raised {
        visible: Rec.recording
        anchors.verticalCenter: parent.verticalCenter
        elev: Theme.elevSmall
        radius: Theme.radiusSmall
        interactive: true
        fill: Theme.red
        implicitWidth: rec.implicitWidth + 18
        implicitHeight: 26
        onClicked: Rec.toggle()

        Row {
            id: rec
            anchors.centerIn: parent
            spacing: 6

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 8
                height: 8
                radius: 4
                color: Theme.redInk
                SequentialAnimation on opacity {
                    running: Rec.recording
                    loops: Animation.Infinite
                    PropertyAction { value: 1 }
                    PauseAnimation { duration: 600 }
                    PropertyAction { value: 0.15 }
                    PauseAnimation { duration: 500 }
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "REC " + Rec.clock
                color: Theme.redInk
                font.family: Theme.mono
                font.pixelSize: 12
                font.weight: Font.Bold
            }
        }
    }

    // Quiet: notifications held, with the count of those that arrived.
    MouseArea {
        visible: Settings.dnd
        anchors.verticalCenter: parent.verticalCenter
        width: quiet.implicitWidth
        height: 30
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Riso.run(["dnd", "off"])

        Row {
            id: quiet
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "bell-off"
                size: 16
                color: Theme.mutedFg
            }
            Meta {
                anchors.verticalCenter: parent.verticalCenter
                visible: Notifs.held > 0
                text: Notifs.held
                color: Theme.fg
            }
        }
    }

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 9

        Meta {
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 1
            text: Time.day
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Time.hhmm
            color: Theme.fg
            font.family: Theme.display
            font.pixelSize: 18
            font.weight: Font.Bold
            font.features: { "tnum": 1 }
        }
    }

    Raised {
        anchors.verticalCenter: parent.verticalCenter
        width: 30
        height: 30
        elev: Theme.elevSmall
        radius: Theme.radiusTile
        interactive: true
        fill: hovered ? Theme.accent : Theme.card
        onClicked: Ui.toggle("power")

        Icon {
            anchors.centerIn: parent
            name: "power"
            size: 15
            color: Theme.fg
        }
    }
}
