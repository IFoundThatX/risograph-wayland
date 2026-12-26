import QtQuick
import qs.services
import qs.ui

// Recording, Quiet, the clock and the power button: the bar's right end.
Row {
    id: root

    spacing: Theme.gutter

    // Whether the day is there, how much it takes, and how wide all this is
    // with it: Strip.qml decides.
    property bool dated: true
    readonly property real dayRoom: day.width + time.spacing
    readonly property real whole: (Rec.recording ? rec.width + spacing : 0) + (Settings.dnd ? quiet.width + spacing : 0)
        + dayRoom + clock.width + spacing + power.width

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
        // By the air of a nought, whichever figure it ends with: by its own
        // the text would twitch from one second to the next.
        behind: ending.after
        Drawn { id: ending; word: running; text: running.text.replace(/[0-9]/g, "0") }

        Rectangle {
            id: dot
            anchors.verticalCenter: parent.verticalCenter
            width: running.cap
            height: width
            radius: rec.hovered ? 1 : width / 2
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
            id: running
            anchors.verticalCenter: parent.verticalCenter
            text: "REC " + Rec.clock
            color: Theme.redInk
            caps: false
        }
    }

    // Quiet: notifications held, with the count of those that arrived. A
    // click lets them through again: the bell under the pointer.
    BarChip {
        id: quiet
        visible: Settings.dnd
        anchors.verticalCenter: parent.verticalCenter
        onClicked: Riso.run(["dnd", "off"])
        before: bell.beside ? bell.air : 0
        behind: bell.beside ? last.after : 0
        Drawn { id: last; word: held }

        Icon {
            id: bell
            beside: Notifs.held > 0
            anchors.verticalCenter: parent.verticalCenter
            name: quiet.hovered ? "bell" : "bell-off"
            color: quiet.hovered ? Theme.fg : Theme.mutedFg
        }
        Meta {
            id: held
            anchors.verticalCenter: parent.verticalCenter
            visible: Notifs.held > 0
            text: Notifs.held
            color: Theme.fg
        }
    }

    Row {
        id: time
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.apart

        Meta {
            id: day
            visible: root.dated
            anchors.baseline: clock.baseline
            text: Time.day
        }
        Label {
            id: clock
            anchors.verticalCenter: parent.verticalCenter
            text: Time.hhmm
            size: Theme.sizeTitle
            font.family: Theme.display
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
        }
    }
}
