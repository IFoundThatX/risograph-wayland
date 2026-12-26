import QtQuick
import qs.services

// Type cut to what is seen of it: the box goes from the top of the capitals
// to the baseline (the last one, of several lines) and ends with the last
// letter. What is centred on a label, or stands a gap away from it, does so
// by the letters and not by the air a font keeps around them, which is not
// the same above and below, nor from one font to the next. Tails (g, p) hang
// out of the box, as they hang below the line.
Text {
    id: root

    property real size: Theme.sizeText
    // The height of a capital, in whole pixels as the painter sets it.
    readonly property real cap: face.height > 0 ? face.tightBoundingRect("H").height : 0

    color: Theme.fg
    font.family: Theme.sans
    font.pixelSize: Math.round(size)
    font.weight: Theme.bold
    // Shown as written: names, file names and the like come from outside, and
    // none is read as markup that could load a picture.
    textFormat: Text.PlainText

    // In whole pixels: a frame that stands after a label, or under it, is on
    // the grid, and its lines are sharp.
    width: Math.ceil(implicitWidth)
    height: Math.ceil(implicitHeight)
    topPadding: cap - face.ascent
    bottomPadding: face.ascent - Math.ceil(face.height) * lineHeight
    rightPadding: -font.letterSpacing

    FontMetrics {
        id: face
        font: root.font
    }
}
