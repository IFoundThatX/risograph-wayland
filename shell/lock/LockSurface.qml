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
        pitch: 12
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
    readonly property bool explained: lock.message !== "" && lock.detail !== ""
    Column {
        id: center
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round((parent.height - height + Theme.elevLarge + (root.explained ? footer.spacing + detail.height : 0)) / 2)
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
                width: stampRow.implicitWidth + 2 * (border + Theme.pad)
                height: word.cap + 2 * (border + Theme.gutter)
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
                    spacing: Theme.apart
                    Icon {
                        beside: true
                        anchors.verticalCenter: parent.verticalCenter
                        name: "lock"
                        size: 27
                        color: Theme.stampInk
                    }
                    Label {
                        id: word
                        anchors.verticalCenter: parent.verticalCenter
                        text: "CLASSIFIED"
                        color: Theme.stampInk
                        size: 34
                        font.family: Theme.display
                        font.letterSpacing: Theme.hair
                    }
                }
            }
        }

        Sheet {
            id: card
            anchors.horizontalCenter: parent.horizontalCenter
            width: Theme.span(2) + 2 * inset
            // The persona, not the account: the video shows this.
            label: "locked · " + Settings.masthead

            transform: Translate { id: shake; x: 0 }

            Column {
                width: parent.width
                spacing: Theme.pad

                Column {
                    width: parent.width
                    spacing: Theme.gutter
                    // In the middle by what is drawn: every figure takes as
                    // much width, and a 1 has more air around it than a 5.
                    Label {
                        id: clock
                        x: Math.round((parent.width - face.from - face.to) / 2)
                        text: Time.hhmm
                        size: 72
                        font.family: Theme.display
                        font.letterSpacing: -2
                        font.features: { "tnum": 1 }
                        Drawn { id: face; word: clock; font.features: clock.font.features }
                    }
                    Meta {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Time.longDate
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
                        readonly property int block: 11
                        x: field.input.x
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.tight
                        Repeater {
                            model: Math.max(0, Math.min(root.lock.typed.length, Math.floor((field.input.width - caret.width) / (blocks.block + blocks.spacing))))
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: blocks.block
                                height: 15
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
                            height: 19
                        }
                    }
                    // Stamped across the field's edge, clear of the blocks
                    // under it and of the keycap beside it.
                    Stamp {
                        visible: root.capsOn
                        x: field.input.x + field.input.width - width
                        anchors.verticalCenter: parent.top
                        text: "Caps Lock"
                        icon: "arrow-up"
                        fill: Theme.yellow
                        ink: Theme.stampInk
                        rotation: Theme.tilt
                    }
                    // After the caret, not under it.
                    Label {
                        anchors.left: blocks.right
                        anchors.leftMargin: Theme.near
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
                    spacing: Theme.gutter

                    // As tall as the letters that stand in it: a refusal is
                    // stamped over them, and the card does not move for it.
                    Item {
                        width: parent.width
                        height: hint.height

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
                            id: hint
                            // The box as far as it fits whole: the address
                            // goes before its name is cut.
                            readonly property string box: {
                                const all = ["case", Target.name, Target.ip].filter(s => s !== "");
                                const ways = [all, all.slice(0, 2), all.slice(-1)].map(s => s.join(" · "));
                                return ways.find(s => s.length * letter.advanceWidth <= width) || ways[2];
                            }
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideMiddle
                            visible: root.lock.message === ""
                            text: root.lock.checking ? "checking…" : (Target.active ? box : "type to unlock")
                            TextMetrics { id: letter; font: hint.font; text: "0" }
                        }
                    }
                    // PAM's own words: a locked or expired account wants more
                    // than another try.
                    Meta {
                        id: detail
                        width: parent.width
                        visible: root.explained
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
