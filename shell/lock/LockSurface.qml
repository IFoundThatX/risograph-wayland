import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.ui
import qs.desk

// One screen of the lock: the wallpaper under ink and a red halftone (the
// site's CLASSIFIED overlay), the stamp, the clock and the password.
WlSessionLockSurface {
    id: root

    required property var lock

    // Caps Lock, as far as it shows: Qt does not say, but a letter that
    // comes out large without Shift, or small with it, does. The key itself
    // then turns it over.
    property bool capsKnown: false
    property bool capsOn: false
    function noteCaps(event: var): void {
        const c = event.text;
        if (event.key === Qt.Key_CapsLock) {
            if (capsKnown) capsOn = !capsOn;
        } else if (c.length === 1 && c.toLowerCase() !== c.toUpperCase()) {
            capsKnown = true;
            capsOn = (c === c.toUpperCase()) !== ((event.modifiers & Qt.ShiftModifier) !== 0);
        }
    }

    color: Theme.bg

    Wallpaper {
        anchors.fill: parent
        source: Walls.current
    }
    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.ink, 0.72)
    }
    Halftone {
        anchors.fill: parent
        dot: Theme.alpha(Theme.dotRed, 0.32)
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
        Keys.onPressed: event => {
            root.noteCaps(event);
            event.accepted = false;
        }
        Connections {
            target: root.lock
            function onTypedChanged() {
                if (root.lock.typed !== input.text) input.text = root.lock.typed;
            }
        }
    }
    Component.onCompleted: input.forceActiveFocus()

    // Centred on the faces: the card's shadow is not counted, nor PAM's
    // words under a refusal, which lengthen the card downwards instead of
    // lifting the whole lock.
    Column {
        id: center
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round((parent.height - height + Theme.elevLarge + (detail.visible ? footer.spacing + detail.height : 0)) / 2)
        spacing: Theme.gutter

        // CLASSIFIED: the site's lock stamp, big and tilted. Its box is the
        // tilted face's bounds, so the column holds what is seen.
        Item {
            readonly property real tilt: 6
            readonly property real angle: tilt * Math.PI / 180
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.ceil(stamp.width * Math.cos(angle) + stamp.height * Math.sin(angle))
            height: Math.ceil(stamp.height * Math.cos(angle) + stamp.width * Math.sin(angle))
            Raised {
                id: stamp
                anchors.centerIn: parent
                rotation: -parent.tilt
                width: stampRow.implicitWidth + 44
                height: 62
                elev: Theme.elevMedium
                border: Theme.borderLarge
                radius: 5
                fill: Theme.paper
                edge: Theme.stampInk
                // The card's shadow colour: stamp ink would vanish into the
                // dark theme's backdrop.
                shadow: Theme.line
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

            transform: Translate { id: shake; x: 0 }

            Column {
                width: parent.width
                spacing: 18

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4
                    Text {
                        id: clock
                        anchors.horizontalCenter: parent.horizontalCenter
                        // The line box's leading trimmed: the digits' tops sit
                        // as far under the title bar as the footer's letters
                        // sit over the bottom border.
                        topPadding: Math.round(slot.slack - (clockFont.ascent + clockDigits.tightBoundingRect.y))
                        text: Time.hhmm
                        color: Theme.fg
                        font.family: Theme.display
                        font.pixelSize: 72
                        font.weight: Font.Bold
                        font.letterSpacing: -2
                        font.features: { "tnum": 1 }

                        FontMetrics {
                            id: clockFont
                            font: clock.font
                        }
                        TextMetrics {
                            id: clockDigits
                            font: clock.font
                            text: "0123456789"
                        }
                    }
                    Meta {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Time.longDate
                        tracking: 0.1
                    }
                }

                // The password: one yellow block per character, as many as
                // fit before the keycap, in the frame of the launcher's field.
                Field {
                    id: field
                    width: parent.width
                    icon: "lock"
                    hint: "ENTER"
                    // The keys go to the hidden field above; this one's own
                    // input stays out of the way.
                    input.visible: false
                    focusRing: true
                    invalid: root.lock.message !== ""

                    Row {
                        id: blocks
                        readonly property int block: 10
                        x: field.input.x
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5
                        Repeater {
                            model: Math.max(0, Math.min(root.lock.typed.length, Math.floor((field.input.width - caret.width) / (blocks.block + blocks.spacing))))
                            Rectangle {
                                width: blocks.block
                                height: 14
                                radius: 2
                                color: Theme.yellow
                                border.width: 1.5
                                border.color: Theme.line
                            }
                        }
                        // Gone while PAM checks: the footer says so.
                        Caret {
                            id: caret
                            visible: !root.lock.checking
                            width: 9
                            height: 18
                        }
                    }
                    // Stamped across the field's edge, clear of the blocks
                    // under it and of the keycap beside it.
                    Stamp {
                        visible: root.capsOn
                        x: field.input.x + field.input.width - width
                        anchors.verticalCenter: parent.top
                        anchors.verticalCenterOffset: -4
                        text: "Caps Lock"
                        icon: "arrow-up"
                        fill: Theme.yellow
                        ink: Theme.stampInk
                        rotation: Theme.tilt
                    }
                    // After the caret, not under it.
                    Text {
                        anchors.left: blocks.right
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.lock.typed === ""
                        text: "Password"
                        color: Theme.mutedFg
                        font: field.input.font
                    }
                }

                Column {
                    id: footer
                    width: parent.width
                    spacing: 8

                    // As tall as the refusal stamp with its shadow.
                    Item {
                        id: slot
                        // From the footer's letters down to the slot's end.
                        readonly property real slack: height - hint.y - hint.baselineOffset
                        width: parent.width
                        height: refusal.height + Theme.elevSmall

                        Stamp {
                            id: refusal
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: root.lock.message !== ""
                            text: root.lock.message + (root.lock.fails > 1 ? " ×" + root.lock.fails : "")
                            icon: "circle-alert"
                            fill: Theme.red
                            ink: Theme.redInk
                            rotation: -Theme.tilt
                        }
                        Meta {
                            id: hint
                            anchors.centerIn: parent
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideMiddle
                            visible: root.lock.message === ""
                            text: root.lock.checking ? "checking…"
                                : (Target.active ? ["case", Target.name, Target.ip].filter(s => s !== "").join(" · ") : "type to unlock")
                        }
                    }
                    // PAM's own words: a locked or expired account wants more
                    // than another try.
                    Meta {
                        id: detail
                        width: parent.width
                        visible: root.lock.message !== "" && root.lock.detail !== ""
                        text: root.lock.detail
                        caps: false
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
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
