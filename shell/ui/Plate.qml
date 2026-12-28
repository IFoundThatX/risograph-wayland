import QtQuick
import qs.services

// Display type on a card strip, the desk's masthead and box name: legible
// over any wallpaper. From side to side it stands in the middle by what is
// drawn, and up and down by its capitals, as every label does: there is as
// much room above them as under the line, enough for a tail (g, p). So the
// strip is as tall for one name as for the next. Text too long for the room
// there is, is set smaller, and its paddings with it.
Item {
    id: root

    property string text: ""
    property int size: 76
    property real tracking: -size * 0.027
    property int padX: Theme.border + Math.round(fitted * 0.34)
    property int padY: Theme.border + Math.round(fitted * 0.3)
    property color fill: Theme.card
    property color ink: Theme.fg
    property int elev: Theme.elevLarge
    property real room: Infinity       // the width there is for the strip

    readonly property int fitted: Math.floor(size * Math.min(1, (room - 2 * Theme.border) / (full.tightBoundingRect.width + 2 * size * 0.34)))
    // As tall as it is with its text at the size asked for.
    readonly property int fullHeight: Math.ceil(capital.tightBoundingRect.height + 2 * (Theme.border + size * 0.3))

    implicitWidth: Math.ceil(drawn.to - drawn.from) + 2 * padX
    implicitHeight: label.height + 2 * padY

    TextMetrics {
        id: full
        text: root.text
        font.family: Theme.display
        font.pixelSize: root.size
        font.weight: Theme.bold
        font.letterSpacing: root.tracking
    }
    TextMetrics {
        id: capital
        text: "H"
        font: full.font
    }
    Drawn { id: drawn; word: label }

    Raised {
        anchors.fill: parent
        elev: root.elev
        fill: root.fill

        Label {
            id: label
            x: Math.round((parent.width - drawn.from - drawn.to) / 2)
            y: root.padY
            text: root.text
            color: root.ink
            size: root.fitted
            font.family: Theme.display
            font.letterSpacing: root.tracking * root.fitted / root.size
        }
    }
}
