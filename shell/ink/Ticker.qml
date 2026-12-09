import QtQuick
import qs.services

// Text set like a numbering machine: each character is its own wheel, and
// only the characters that change roll over (the old one leaves upward, the
// new one comes up from below and settles with a little overshoot). The clock
// turns one or two wheels a minute; nothing else is redrawn.
Row {
    id: root

    property string text: ""
    property color color: Theme.fg
    property string family: Theme.mono
    property int pixelSize: 11
    property int weight: Font.Bold
    property real tracking: 0.6
    property bool uppercase: true

    Repeater {
        model: root.text.length

        delegate: Item {
            id: wheel

            required property int index
            readonly property string glyph: root.text.charAt(index)
            property string shown: glyph
            property string previous: ""

            width: now.implicitWidth
            height: now.implicitHeight
            clip: true

            Text {
                id: before
                text: wheel.previous
                color: root.color
                font: now.font
                visible: roll.running
            }

            Text {
                id: now
                text: wheel.shown
                color: root.color
                font.family: root.family
                font.pixelSize: root.pixelSize
                font.weight: root.weight
                font.letterSpacing: root.tracking
                font.capitalization: root.uppercase ? Font.AllUppercase : Font.MixedCase
            }

            onGlyphChanged: {
                previous = shown
                shown = glyph
                if (previous !== "" && previous !== " " && Motion.enabled)
                    roll.restart()
            }

            ParallelAnimation {
                id: roll
                NumberAnimation {
                    target: now; property: "y"
                    from: wheel.height; to: 0; duration: Motion.slow
                    easing.type: Easing.OutBack; easing.overshoot: 2.2
                }
                NumberAnimation {
                    target: before; property: "y"
                    from: 0; to: -wheel.height; duration: Motion.base
                    easing.type: Easing.InCubic
                }
            }
        }
    }
}
