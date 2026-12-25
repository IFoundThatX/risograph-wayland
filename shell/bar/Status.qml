import QtQuick
import qs.services
import qs.ui

// Recording, Quiet, the clock and the power button: the bar's right end.
Row {
    id: root

    spacing: Theme.gutter

    // Whether the day is there, how much it takes, and how wide all this is
    // with it: Bar.qml decides.
    property bool dated: true
    readonly property real dayRoom: day.implicitWidth + time.spacing
    readonly property real whole: (Rec.recording ? rec.width + spacing : 0) + (Settings.dnd ? quiet.width + spacing : 0)
        + dayRoom + clock.implicitWidth + spacing + power.width

    // REC: red, with a hard-blinking dot and the running time. A click
    // stops it: a stop, not a toggle, which would start a new recording on
    // a click that lands just after the file is saved. Under the pointer the
    // dot is a stop button's square.
    BarChip {
        id: rec
        visible: Rec.recording
        anchors.verticalCenter: parent.verticalCenter
        fill: Theme.red
        onClicked: Rec.stop()

        Rectangle {
            id: dot
            anchors.verticalCenter: parent.verticalCenter
            width: 8
            height: 8
            radius: rec.hovered ? 1 : 4
            color: Theme.redInk
            SequentialAnimation on opacity {
                running: Rec.recording && !rec.hovered
                onStopped: dot.opacity = 1
                loops: Animation.Infinite
                PropertyAction { value: 1 }
                PauseAnimation { duration: 600 }
                PropertyAction { value: 0.15 }
                PauseAnimation { duration: 500 }
            }
        }
        Meta {
            anchors.verticalCenter: parent.verticalCenter
            text: "REC " + Rec.clock
            color: Theme.redInk
            caps: false
            size: 12
            tracking: 0
        }
    }

    // Quiet: notifications held, with the count of those that arrived. A
    // click lets them through again: the bell under the pointer.
    BarChip {
        id: quiet
        visible: Settings.dnd
        anchors.verticalCenter: parent.verticalCenter
        onClicked: Riso.run(["dnd", "off"])

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: quiet.hovered ? "bell" : "bell-off"
            size: 16
            color: quiet.hovered ? Theme.fg : Theme.mutedFg
        }
        Meta {
            anchors.verticalCenter: parent.verticalCenter
            visible: Notifs.held > 0
            text: Notifs.held
            color: Theme.fg
        }
    }

    Row {
        id: time
        anchors.verticalCenter: parent.verticalCenter
        spacing: 9

        // On the clock's baseline: the two fonts' line boxes differ.
        Meta {
            id: day
            visible: root.dated
            anchors.baseline: clock.baseline
            text: Time.day
        }
        Text {
            id: clock
            anchors.verticalCenter: parent.verticalCenter
            text: Time.hhmm
            color: Theme.fg
            font.family: Theme.display
            font.pixelSize: 18
            font.weight: Font.Bold
            font.features: { "tnum": 1 }
        }
    }

    BarChip {
        id: power
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: implicitHeight
        onClicked: Ui.toggle("power")

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "power"
            size: 15
            color: Theme.fg
        }
    }
}
