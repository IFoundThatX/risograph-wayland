import QtQuick
import qs.services

// Display type on a card strip, the desk's masthead and box name: legible
// over any wallpaper. The padding is measured from the letters' ink, not
// from the font's line box, so a name sits centred in its strip whatever
// the font's ascent and descent, and the strip's edge lines up with what is
// above and below it. Text too long for the room there is, is set smaller.
Item {
    id: root

    property string text: ""
    property int size: 76
    property real tracking: -2
    property int padX: 24
    property int padY: 18
    property color fill: Theme.card
    property color ink: Theme.fg
    property int elev: Theme.elevLarge
    property real room: Infinity       // the width there is for the strip

    readonly property int fitted: Math.floor(size * Math.min(1, (room - 2 * padX) / full.tightBoundingRect.width))
    readonly property int fullHeight: Math.ceil(full.tightBoundingRect.height) + 2 * padY
    readonly property rect inkRect: metrics.tightBoundingRect

    implicitWidth: Math.ceil(inkRect.width) + 2 * padX
    implicitHeight: Math.ceil(inkRect.height) + 2 * padY

    TextMetrics {
        id: full
        text: root.text
        font.family: Theme.display
        font.pixelSize: root.size
        font.weight: Font.Bold
        font.letterSpacing: root.tracking
    }
    TextMetrics {
        id: metrics
        text: root.text
        font: label.font
    }

    Raised {
        anchors.fill: parent
        elev: root.elev
        fill: root.fill

        Text {
            id: label
            x: Math.round(root.padX - root.inkRect.x)
            y: Math.round(root.padY - (baselineOffset + root.inkRect.y))
            text: root.text
            color: root.ink
            font.family: Theme.display
            font.pixelSize: root.fitted
            font.weight: Font.Bold
            font.letterSpacing: root.tracking * root.fitted / root.size
        }
    }
}
