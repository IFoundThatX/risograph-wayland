import QtQuick
import qs.services

// .meta: the label line (dates, counts, captions). Mono, bold, capitals.
Text {
    property real size: 11.5
    property real tracking: 0.04   // em
    property bool caps: true       // durations and paths keep their case

    color: Theme.mutedFg
    font.family: Theme.mono
    font.pixelSize: Math.round(size)
    font.weight: Font.Bold
    font.capitalization: caps ? Font.AllUppercase : Font.MixedCase
    font.letterSpacing: size * tracking
    elide: Text.ElideRight
    // Labels carry text from outside (app names, PAM, file names): shown as
    // written, never read as markup that could load a picture.
    textFormat: Text.PlainText
}
