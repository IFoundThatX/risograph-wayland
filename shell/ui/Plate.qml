import QtQuick
import qs.services

// Display type on a card strip, the desk's masthead and box name: legible
// over any wallpaper. The padding is measured from the letters' ink, not
// from the font's line box, so a name sits centred in its strip whatever
// the font's ascent and descent, and the strip's edge lines up with what is
// above and below it. Text too long for the room there is, is set smaller,
// and its paddings with it.
Item {
    id: root

    property string text: ""
    property int size: 76
    property real tracking: -size * 0.027
    property int padX: Math.round(fitted * 0.3)
    property int padY: Math.round(fitted * 0.24)
    property color fill: Theme.card
    property color ink: Theme.fg
    property int elev: Theme.elevLarge
    property real room: Infinity       // the width there is for the strip

    readonly property int fitted: Math.floor(size * Math.min(1, room / (full.tightBoundingRect.width + 2 * size * 0.3)))
    readonly property int fullHeight: Math.ceil(full.tightBoundingRect.height + 2 * size * 0.24)

    implicitWidth: Math.ceil(drawn.to - drawn.from) + 2 * padX
    implicitHeight: Math.ceil(drawn.bottom - drawn.top) + 2 * padY

    TextMetrics {
        id: full
        text: root.text
        font.family: Theme.display
        font.pixelSize: root.size
        font.weight: Theme.bold
        font.letterSpacing: root.tracking
    }
    Drawn { id: drawn; word: label }

    Raised {
        anchors.fill: parent
        elev: root.elev
        fill: root.fill

        Text {
            id: label
            x: Math.round((parent.width - drawn.from - drawn.to) / 2)
            y: Math.round((parent.height - drawn.top - drawn.bottom) / 2) - baselineOffset
            text: root.text
            color: root.ink
            font.family: Theme.display
            font.pixelSize: root.fitted
            font.weight: Theme.bold
            font.letterSpacing: root.tracking * root.fitted / root.size
        }
    }
}
