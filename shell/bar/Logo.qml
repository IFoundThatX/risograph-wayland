import QtQuick
import qs.services
import qs.ink

// The masthead: the skull tile, turned -3deg as the site's logo, and the
// wordmark beside it. Hover turns the tile the other way (+3deg); a click
// opens the menu. A new theme spins the tile once, as if freshly pressed.
Item {
    id: root

    readonly property string word: Settings.masthead.trim().substring(0, 16)
    readonly property int tile: 26
    readonly property bool hovered: mouse.containsMouse

    implicitWidth: tile + 2 + (word !== "" ? mark.implicitWidth + 10 : 0)
    implicitHeight: tile + 2

    Item {
        id: tileBox
        width: root.tile + 2
        height: root.tile + 2
        rotation: root.hovered ? 3 : -3

        Behavior on rotation {
            NumberAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.out }
        }

        readonly property real lift: mouse.pressed ? 1.5 : root.hovered ? -1 : 0

        Rectangle {
            x: 2
            y: 2
            width: root.tile
            height: root.tile
            radius: 4
            color: Theme.shadow
        }

        Rectangle {
            id: face
            x: tileBox.lift
            y: tileBox.lift
            width: root.tile
            height: root.tile
            radius: 4
            color: Theme.alert
            border.width: 2
            border.color: Theme.line

            Behavior on x { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }

            Icon {
                anchors.centerIn: parent
                name: "skull"
                size: 16
                color: Theme.onAlert
            }
        }

        RotationAnimation on rotation {
            id: spin
            running: false
            from: -363
            to: -3
            duration: Motion.enabled ? 900 : 0
            easing.type: Easing.OutBack
            easing.overshoot: 1.2
        }
    }

    Text {
        id: mark
        visible: root.word !== ""
        x: root.tile + 11
        anchors.verticalCenter: tileBox.verticalCenter
        text: root.word
        color: Theme.fg
        font.family: Theme.display
        font.pixelSize: 17
        font.weight: Font.Bold
        font.letterSpacing: -0.3
    }

    Splat { id: splat; x: tileBox.width / 2; y: tileBox.height / 2; color: Theme.hilite }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => {
            splat.burst()
            Riso.toggle(m.button === Qt.RightButton ? "power" : "menu", "")
        }
    }

    Connections {
        target: Theme
        function onSerialChanged() { if (Motion.enabled) spin.restart() }
    }
}
