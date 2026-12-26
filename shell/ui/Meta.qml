import QtQuick
import qs.services

// .meta: the label line (dates, counts, captions). Mono, bold, capitals.
Label {
    property bool caps: true       // durations and paths keep their case

    size: Theme.sizeSmall
    color: Theme.mutedFg
    font.family: Theme.mono
    font.capitalization: caps ? Font.AllUppercase : Font.MixedCase
    // To the next whole pixel per letter (8 at 12px, 9 at 14px): every letter
    // is then drawn alike, and as sharp.
    font.letterSpacing: Math.ceil(Math.round(size) * 0.6) - Math.round(size) * 0.6
    elide: Text.ElideRight
}
