import QtQuick
import Quickshell
import qs.services
import qs.ink

// One output's lock sheet: a classified file left on the desk.
//
// The clock rolls its digits above a card stamped SESSION LOCKED. What you
// type is never drawn: each character is one redaction bar, stamped down as
// you type, struck off as you delete. A wrong password slams a red DENIED
// across the card and shakes it; the right one stamps GRANTED and the sheet
// lifts away. Escape clears what you typed.
Item {
    id: sheet

    required property var lock

    // ---- the paper ----
    Rectangle {
        anchors.fill: parent
        color: Theme.bg
    }
    Halftone {
        anchors.fill: parent
        role: "FG"
        strength: 0.07
        step: 11
        radius: 1.2
    }
    Grain { anchors.fill: parent }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // the keys go here; nothing it holds is ever drawn
    TextInput {
        id: field
        focus: true
        visible: false
        echoMode: TextInput.Password
        text: sheet.lock.buffer
        onTextEdited: sheet.lock.buffer = text
        Keys.onReturnPressed: sheet.lock.submit()
        Keys.onEnterPressed: sheet.lock.submit()
        Keys.onEscapePressed: sheet.lock.buffer = ""
        Component.onCompleted: forceActiveFocus()
    }
    // a click anywhere gives the keys back to the field
    MouseArea {
        anchors.fill: parent
        onClicked: field.forceActiveFocus()
    }

    Column {
        id: stack
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.22)
        spacing: 26

        // ---- the clock ----
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4

            Ticker {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Settings.clock12 ? Qt.formatTime(clock.date, "h:mm AP") : Qt.formatTime(clock.date, "hh:mm")
                family: Theme.display
                pixelSize: 96
                weight: Font.Bold
                tracking: -2
                uppercase: true
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDate(clock.date, "dddd d MMMM yyyy").toUpperCase()
                color: Theme.fgDim
                font.family: Theme.mono
                font.pixelSize: 13
                font.weight: Font.Bold
                font.letterSpacing: 2
            }
        }

        // ---- the card ----
        Item {
            id: cardBox
            anchors.horizontalCenter: parent.horizontalCenter
            width: 480
            height: 176

            transform: [
                Translate { id: drop; y: 16 },
                Translate { id: shakeX; x: 0 },
                Rotation { id: tilt; origin.x: cardBox.width / 2; origin.y: cardBox.height / 2; angle: -1 }
            ]
            opacity: 0

            Card {
                anchors.fill: parent
                elev: 6
                rule: 3
                fill: Theme.surface
                strip: sheet.lock.phase === "denied" ? Theme.alert
                     : sheet.lock.phase === "granted" ? Theme.green : Theme.ink

                Column {
                    x: 28
                    y: 34
                    width: parent.width - 56
                    spacing: 16

                    Text {
                        text: Paths.user + " @ " + Riso.host()
                        color: Theme.fg
                        font.family: Theme.display
                        font.pixelSize: 22
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                        width: parent.width
                    }

                    // the redactions: one bar per character typed
                    Item {
                        width: parent.width
                        height: 30

                        Row {
                            id: bars
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5

                            Repeater {
                                model: Math.min(sheet.lock.buffer.length, 22)
                                Rectangle {
                                    id: bar
                                    required property int index
                                    width: 12 + (index * 7) % 9
                                    height: 22
                                    radius: 2
                                    color: Theme.fg
                                    rotation: ((index * 5) % 7 - 3) * 0.6
                                    scale: 1
                                    Component.onCompleted: if (Motion.enabled) slam.start()
                                    SequentialAnimation {
                                        id: slam
                                        NumberAnimation { target: bar; property: "scale"; from: 1.5; to: 1; duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve }
                                    }
                                }
                            }

                            // the caret: a block, blinking only while waiting for you
                            Rectangle {
                                width: 10
                                height: 22
                                color: Theme.accent
                                visible: sheet.lock.phase !== "checking" && sheet.lock.phase !== "granted"
                                opacity: blink.on ? 1 : 0.15
                                Timer {
                                    id: blink
                                    property bool on: true
                                    interval: 600
                                    repeat: true
                                    running: Motion.enabled && sheet.visible && sheet.lock.phase !== "checking"
                                    onTriggered: on = !on
                                    onRunningChanged: on = true
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 2
                        color: Theme.line
                    }

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        color: sheet.lock.phase === "denied" ? Theme.alert : Theme.fgDim
                        font.family: Theme.mono
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        font.letterSpacing: 1.4
                        text: {
                            const l = sheet.lock
                            if (l.phase === "checking") return "CHECKING…"
                            if (l.phase === "granted") return "WELCOME BACK"
                            if (l.phase === "prompt") return (l.note || "ANSWER").toUpperCase() + "  ·  ENTER"
                            if (l.phase === "denied")
                                return "DENIED" + (l.note ? "  ·  " + l.note.toUpperCase() : "")
                                     + (l.failures > 1 ? "  ·  " + l.failures + " TRIES" : "")
                            return l.buffer === "" ? "TYPE THE PASSWORD  ·  ENTER" : "ENTER  ·  ESC CLEARS"
                        }
                    }
                }
            }

            // the folder tab
            Stamp {
                id: tab
                x: 22
                y: -15
                text: "SESSION LOCKED"
                icon: "lock"
                fill: Theme.hilite
                ink: Theme.onHilite
                elev: 2
                fontSize: 11
                faceHeight: 24
                rotation: -1.4
            }

            // the verdicts
            Stamp {
                id: deniedStamp
                anchors.right: parent.right
                anchors.rightMargin: 26
                anchors.top: parent.top
                anchors.topMargin: 26
                text: "DENIED"
                fill: Theme.alert
                ink: Theme.onAlert
                fontSize: 18
                faceHeight: 38
                padding: 14
                elev: 3
                rotation: -8
                opacity: 0
            }
            Stamp {
                id: grantedStamp
                anchors.right: parent.right
                anchors.rightMargin: 26
                anchors.top: parent.top
                anchors.topMargin: 26
                text: "GRANTED"
                fill: Theme.green
                ink: Theme.ink
                fontSize: 18
                faceHeight: 38
                padding: 14
                elev: 3
                rotation: -6
                opacity: 0
            }
        }
    }

    // ---- motion ----

    ParallelAnimation {
        id: enter
        running: true
        NumberAnimation { target: cardBox; property: "opacity"; from: 0; to: 1; duration: Motion.fast }
        NumberAnimation { target: drop; property: "y"; from: 16; to: 0; duration: Motion.pop; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve }
        NumberAnimation { target: tilt; property: "angle"; from: -1; to: 0; duration: Motion.pop; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve }
        SequentialAnimation {
            PauseAnimation { duration: Motion.enabled ? 140 : 0 }
            ScriptAction { script: tab.thunk() }
        }
    }

    SequentialAnimation {
        id: shake
        NumberAnimation { target: shakeX; property: "x"; to: -9; duration: 50 }
        NumberAnimation { target: shakeX; property: "x"; to: 8; duration: 90 }
        NumberAnimation { target: shakeX; property: "x"; to: -5; duration: 80 }
        NumberAnimation { target: shakeX; property: "x"; to: 0; duration: 70 }
    }

    SequentialAnimation {
        id: deny
        ScriptAction { script: { grantedStamp.opacity = 0; deniedStamp.scale = 1.6 } }
        ParallelAnimation {
            NumberAnimation { target: deniedStamp; property: "opacity"; to: 1; duration: Motion.quick }
            NumberAnimation { target: deniedStamp; property: "scale"; to: 1; duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve }
            ScriptAction { script: shake.restart() }
        }
        PauseAnimation { duration: Motion.enabled ? 1400 : 0 }
        NumberAnimation { target: deniedStamp; property: "opacity"; to: 0; duration: Motion.base }
    }

    SequentialAnimation {
        id: grant
        ScriptAction { script: { deniedStamp.opacity = 0; grantedStamp.scale = 1.6 } }
        ParallelAnimation {
            NumberAnimation { target: grantedStamp; property: "opacity"; to: 1; duration: Motion.quick }
            NumberAnimation { target: grantedStamp; property: "scale"; to: 1; duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve }
        }
        ParallelAnimation {
            NumberAnimation { target: cardBox; property: "opacity"; to: 0; duration: Motion.enabled ? 200 : 0; easing.type: Easing.InQuad }
            NumberAnimation { target: drop; property: "y"; to: 8; duration: Motion.enabled ? 200 : 0; easing.type: Easing.InQuad }
        }
    }

    Connections {
        target: sheet.lock
        function onDenied() {
            if (Motion.enabled) deny.restart()
            else deniedStamp.opacity = 1
        }
        function onNudged() { if (Motion.enabled) shake.restart() }
        function onGranted() {
            if (Motion.enabled) grant.restart()
            else grantedStamp.opacity = 1
        }
    }
}
