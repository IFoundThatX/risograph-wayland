import QtQuick
import qs.services
import qs.ink

// The login sheet: the site's tty panel. A black card that types its lines
// out one after another behind a block caret, then leaves the caret blinking.
Item {
    id: root

    required property var notice
    readonly property var lines: notice.lines || []
    readonly property int total: lines.reduce((n, l) => n + l.text.length, 0)
    property real typed: Motion.enabled ? 0 : total
    property bool caretOn: true
    property bool hovered: mouse.containsMouse

    implicitWidth: 360
    implicitHeight: column.implicitHeight + 26 + card.elev + card.rule * 2

    function tone(t) {
        switch (t) {
        case "prompt": return Theme.hilite
        case "accent": return Theme.accent
        case "hilite": return Theme.hilite
        case "alert": return Theme.alert
        case "dim": return Theme.alpha(Theme.paper, 0.55)
        default: return Theme.paper
        }
    }

    Card {
        id: card
        anchors.fill: parent
        elev: 4
        lift: root.hovered ? -2 : 0
        fill: Theme.ink
        edge: Theme.line
        grain: false
        Behavior on lift { NumberAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.out } }

        // the halftone in the corner, as the site's panels wear it
        Halftone {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: 120
            height: 64
            role: "PAPER"
            strength: 0.18
            opacity: 0.8
        }

        Column {
            id: column
            x: 14
            y: 12
            width: parent.width - 28
            spacing: 3

            Text {
                text: "TTY1 — RISOGRAPH " + Riso.version
                color: Theme.alpha(Theme.paper, 0.45)
                font.family: Theme.mono
                font.pixelSize: 9
                font.weight: Font.Bold
                font.letterSpacing: 1.2
                bottomPadding: 4
            }

            Repeater {
                model: root.lines

                delegate: Text {
                    id: lineText
                    required property var modelData
                    required property int index
                    readonly property int start: {
                        let n = 0
                        for (let i = 0; i < index; i++) n += root.lines[i].text.length
                        return n
                    }
                    readonly property int shown: Math.max(0, Math.min(modelData.text.length, Math.floor(root.typed) - start))
                    readonly property bool current: root.typed < root.total
                        ? (Math.floor(root.typed) >= start && Math.floor(root.typed) < start + modelData.text.length)
                        : index === root.lines.length - 1

                    width: parent.width
                    visible: root.typed >= start || index === 0
                    text: modelData.text.substring(0, shown) + (current && root.caretOn ? "▋" : "")
                    color: root.tone(modelData.tone)
                    font.family: Theme.mono
                    font.pixelSize: index === 0 ? 12 : 11
                    font.weight: modelData.tone === "accent" || index === 0 ? Font.Bold : Font.Normal
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: Notices.dismiss(root.notice)
        }
    }

    NumberAnimation on typed {
        running: Motion.enabled
        from: 0
        to: root.total
        duration: Math.min(2600, root.total * 22)
    }

    // the caret blinks (the site's caret-blink, 1s steps) while it is shown
    Timer {
        interval: 530
        repeat: true
        running: Motion.enabled && !root.notice.leaving
        onTriggered: root.caretOn = !root.caretOn
    }
}
