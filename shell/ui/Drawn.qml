import QtQuick

// What is drawn of a line of text, and the air the font keeps around it:
// before its first letter and after its last. The two are not the same, nor
// from one word to the next, so a word in the middle of a small box goes by
// its drawing. Its top and bottom are told from the baseline, upwards less
// than nothing. Measured many times larger: at its own size the numbers come
// in whole pixels.
TextMetrics {
    required property Text word

    readonly property int scale: 16
    readonly property real from: tightBoundingRect.x / scale
    readonly property real to: from + tightBoundingRect.width / scale
    readonly property real top: tightBoundingRect.y / scale
    readonly property real bottom: top + tightBoundingRect.height / scale
    readonly property real before: from
    // Of a word that is cut short, the room it leaves.
    readonly property real after: word.width - (word.truncated ? word.contentWidth : to)

    text: word.text
    font.family: word.font.family
    font.weight: word.font.weight
    font.capitalization: word.font.capitalization
    font.pixelSize: word.font.pixelSize * scale
    font.letterSpacing: word.font.letterSpacing * scale
}
