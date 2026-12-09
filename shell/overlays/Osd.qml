import QtQuick
import QtQuick.Window
import Quickshell
import qs.services
import qs.ink

// The on-screen display, low in the middle of the screen you are on.
//
//   volume   the level as a row of halftone dots, inked in as it rises,
//            red past 100%; the number rolls like a counter
//   switch   a setting stamped ON or OFF, hard enough to bounce
//   copy     what just went onto the clipboard
//
// It never takes the pointer (input passes through it) and it is unmapped
// whenever it is not showing.
Window {
    id: osd

    flags: Qt.ToolTip | Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput
    // Always created with an alpha channel: Qt picks the window's format once,
    // and this window is made before picom starts. Without a compositor the
    // paper below covers it whole (an X server without one shows no alpha).
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        visible: !Compositor.composited
        color: Theme.bg
    }
    width: 332 + pad * 2
    height: 80 + pad * 2
    visible: false

    readonly property var scr: Wm.focusedScreen
    x: scr ? scr.x + Math.round((scr.width - width) / 2) : 0
    y: scr ? scr.y + scr.height - height - 64 : 0

    property string kind: ""
    property real value: 0
    property bool muted: false
    property string label: ""

    Connections {
        target: Riso
        function onOsdShown(kind, value, muted, label) { osd.show(kind, value, muted, label) }
    }

    function show(k, v, m, l) {
        const fresh = !visible || leave.running
        const sameKind = k === kind
        kind = k
        value = v
        muted = m
        label = l
        linger.interval = k === "volume" ? 1500 : 1300
        linger.restart()
        if (fresh) {
            leave.stop()
            visible = true
            enter.restart()
        } else if (k !== "volume" || !sameKind) {
            badge.thunk()
        }
    }

    Timer {
        id: linger
        onTriggered: leave.start()
    }

    readonly property int pad: Compositor.composited ? 14 : 0

    Item {
        id: sheet
        x: osd.pad
        y: osd.pad
        width: osd.width - osd.pad * 2
        height: osd.height - osd.pad * 2
        opacity: 0
        transform: [
            Translate { id: rise; y: 10 },
            Rotation { id: tilt; origin.x: sheet.width / 2; origin.y: sheet.height / 2; angle: -1.4 }
        ]

        Card {
            anchors.fill: parent
            elev: 4
            strip: osd.kind === "switch" ? (osd.value > 0 ? Theme.green : Theme.line)
                 : osd.kind === "copy" ? Theme.hilite : Theme.accent

            // ---- the level ----
            Item {
                anchors.fill: parent
                visible: osd.kind === "volume" || osd.kind === "brightness"

                Rectangle {
                    id: tile
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40
                    height: 40
                    radius: 5
                    color: osd.muted ? Theme.surfaceAlt : Theme.hilite
                    border.width: 2
                    border.color: Theme.line
                    rotation: -3

                    Icon {
                        anchors.centerIn: parent
                        name: osd.kind === "brightness" ? "sun"
                            : osd.muted || osd.value <= 0 ? "volume-x" : osd.value < 0.5 ? "volume-1" : "volume-2"
                        size: 20
                        color: osd.muted ? Theme.fgDim : Theme.onHilite
                    }
                }

                Column {
                    x: tile.x + tile.width + 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Text {
                        text: osd.muted ? "MUTED" : osd.kind === "brightness" ? "BRIGHTNESS" : "VOLUME"
                        color: Theme.fgDim
                        font.family: Theme.mono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        font.letterSpacing: 1.4
                    }

                    Meter {
                        value: osd.value
                        count: 18
                        dot: 9
                        muted: osd.muted
                        inkColor: Theme.accent
                    }
                }

                Ticker {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(osd.value * 100) + "%"
                    color: osd.value > 1 ? Theme.alert : Theme.fg
                    family: Theme.display
                    pixelSize: 24
                    weight: Font.Bold
                    tracking: -0.5
                    uppercase: false
                }
            }

            // ---- a switch, or a copy ----
            Item {
                anchors.fill: parent
                visible: osd.kind !== "volume" && osd.kind !== "brightness"

                Icon {
                    id: glyph
                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    name: osd.kind === "copy" ? "copy" : osd.value > 0 ? "toggle-right" : "toggle-left"
                    size: 26
                    color: Theme.fg
                }

                Text {
                    x: glyph.x + glyph.width + 14
                    width: parent.width - x - badge.width - 30
                    anchors.verticalCenter: parent.verticalCenter
                    text: osd.label
                    color: Theme.fg
                    font.family: osd.kind === "copy" ? Theme.mono : Theme.display
                    font.pixelSize: osd.kind === "copy" ? 13 : 17
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }

                Stamp {
                    id: badge
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: osd.kind === "copy" ? "COPIED" : osd.value > 0 ? "ON" : "OFF"
                    fill: osd.kind === "copy" ? Theme.hilite : osd.value > 0 ? Theme.green : Theme.surfaceAlt
                    ink: osd.kind === "copy" ? Theme.onHilite : osd.value > 0 ? Theme.ink : Theme.fg
                    fontSize: 13
                    faceHeight: 30
                    padding: 12
                    rotation: -1.4
                }
            }
        }
    }

    ParallelAnimation {
        id: enter
        NumberAnimation { target: sheet; property: "opacity"; from: 0; to: 1; duration: Motion.fast }
        NumberAnimation { target: rise; property: "y"; from: 10; to: 0; duration: Motion.pop; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve }
        NumberAnimation { target: tilt; property: "angle"; from: -2.4; to: -1.4; duration: Motion.pop; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve }
        ScriptAction { script: if (osd.kind !== "volume") badge.thunk() }
    }

    ParallelAnimation {
        id: leave
        NumberAnimation { target: sheet; property: "opacity"; to: 0; duration: Motion.enabled ? 200 : 0; easing.type: Easing.InQuad }
        NumberAnimation { target: rise; property: "y"; to: 8; duration: Motion.enabled ? 200 : 0; easing.type: Easing.InQuad }
        NumberAnimation { target: tilt; property: "angle"; to: -0.4; duration: Motion.enabled ? 200 : 0; easing.type: Easing.InQuad }
        onFinished: osd.visible = false
    }
}
