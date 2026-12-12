import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.ui

// One screen of the lock: the wallpaper under ink and a red halftone (the
// site's CLASSIFIED overlay), the stamp, the clock and the password.
WlSessionLockSurface {
    id: root

    required property var lock

    color: Theme.bg

    Image {
        anchors.fill: parent
        source: Walls.current ? "file://" + Walls.current : ""
        sourceSize: Qt.size(root.width, root.height)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Theme.ink.r, Theme.ink.g, Theme.ink.b, 0.72)
    }
    Halftone {
        anchors.fill: parent
        dot: Qt.rgba(Theme.dotRed.r, Theme.dotRed.g, Theme.dotRed.b, 0.32)
        spacing: 12
        dotRadius: 2
    }

    // Keys go to the hidden field; the dots show what it holds.
    TextInput {
        id: input
        // Invisible items get no keys: this one is only transparent.
        focus: true
        opacity: 0
        width: 1
        height: 1
        echoMode: TextInput.Password
        enabled: !root.lock.checking
        onTextChanged: root.lock.typed = text
        onAccepted: root.lock.submit()
        Keys.onEscapePressed: text = ""
        Connections {
            target: root.lock
            function onTypedChanged() {
                if (root.lock.typed !== input.text) input.text = root.lock.typed;
            }
        }
    }
    Component.onCompleted: input.forceActiveFocus()

    Column {
        id: center
        anchors.centerIn: parent
        spacing: 34

        // CLASSIFIED: the site's lock stamp, big.
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: stamp.width
            height: stamp.height
            rotation: -6
            Raised {
                id: stamp
                width: stampRow.implicitWidth + 44
                height: 62
                elev: Theme.elevMedium
                border: Theme.borderLarge
                radius: 5
                fill: Theme.paper
                edge: Theme.stampInk
                shadow: Theme.stampInk
                Row {
                    id: stampRow
                    anchors.centerIn: parent
                    spacing: 12
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "lock"
                        size: 26
                        color: Theme.stampInk
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "CLASSIFIED"
                        color: Theme.stampInk
                        font.family: Theme.display
                        font.pixelSize: 34
                        font.weight: Font.Bold
                        font.letterSpacing: 2
                    }
                }
            }
        }

        Sheet {
            id: card
            anchors.horizontalCenter: parent.horizontalCenter
            width: 440
            // The persona, not the account: the video shows this.
            label: "locked · " + Settings.masthead
            pad: 24

            transform: Translate { id: shake; x: 0 }

            Column {
                width: parent.width
                spacing: 18

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Time.hhmm
                        color: Theme.fg
                        font.family: Theme.display
                        font.pixelSize: 72
                        font.weight: Font.Bold
                        font.letterSpacing: -2
                        font.features: { "tnum": 1 }
                    }
                    Meta {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Time.longDate
                        tracking: 0.1
                    }
                }

                // The password: one yellow block per character.
                Raised {
                    width: parent.width
                    height: 46
                    focusRing: true
                    edge: root.lock.message !== "" ? Theme.red : Theme.cyan
                    shadow: root.lock.message !== "" ? Theme.red : Theme.cyan

                    Icon {
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        name: "lock"
                        size: 16
                        color: Theme.mutedFg
                    }
                    // After the caret, not under it.
                    Text {
                        x: 42 + 9 + 8
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.lock.typed === ""
                        text: root.lock.checking ? "Checking…" : "Password"
                        color: Theme.mutedFg
                        font.family: Theme.sans
                        font.pixelSize: 15
                    }
                    Row {
                        x: 42
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5
                        Repeater {
                            model: Math.min(root.lock.typed.length, 24)
                            Rectangle {
                                width: 10
                                height: 14
                                radius: 2
                                color: Theme.yellow
                                border.width: 1.5
                                border.color: Theme.line
                            }
                        }
                        // The caret: a hard-blinking block.
                        Rectangle {
                            width: 9
                            height: 18
                            color: Theme.red
                            SequentialAnimation on opacity {
                                running: Theme.motion && !root.lock.checking
                                loops: Animation.Infinite
                                PropertyAction { value: 1 }
                                PauseAnimation { duration: 550 }
                                PropertyAction { value: 0 }
                                PauseAnimation { duration: 550 }
                            }
                        }
                    }
                    Kbd {
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: "ENTER"
                        size: 10
                        quiet: true
                    }
                }

                Item {
                    width: parent.width
                    height: 28
                    Stamp {
                        anchors.centerIn: parent
                        visible: root.lock.message !== ""
                        text: root.lock.message + (root.lock.fails > 1 ? " ×" + root.lock.fails : "")
                        icon: "circle-alert"
                        fill: Theme.red
                        ink: Theme.redInk
                        rotation: -Theme.tilt
                    }
                    Meta {
                        anchors.centerIn: parent
                        visible: root.lock.message === ""
                        text: Target.active ? "case · " + Target.title + " · " + Target.ip : "type to unlock"
                    }
                }
            }
        }
    }

    Connections {
        target: root.lock
        function onRejected() {
            if (Theme.motion) wobble.restart();
        }
    }
    SequentialAnimation {
        id: wobble
        NumberAnimation { target: shake; property: "x"; to: -12; duration: 50 }
        NumberAnimation { target: shake; property: "x"; to: 10; duration: 70 }
        NumberAnimation { target: shake; property: "x"; to: -6; duration: 60 }
        NumberAnimation { target: shake; property: "x"; to: 0; duration: 60 }
    }
}
