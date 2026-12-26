import QtQuick
import qs.services
import "Icons.js" as Icons

// A Lucide icon, drawn from the subset font (fonts/lucide-riso.ttf). Odd
// sizes stand in the middle of the odd controls: 15 beside small type, 17
// beside the larger.
Text {
    id: root

    property string name: ""
    property real size: 15
    // Beside a word: as wide as what is drawn, to the nearest pixel. The
    // drawings fill their square to different widths (an x half of it), and the
    // gap to the word would differ from one icon to the next.
    property bool beside: false
    readonly property int from: beside ? Math.round(drawn.tightBoundingRect.x) : 0
    readonly property int to: beside ? Math.round(drawn.tightBoundingRect.x + drawn.tightBoundingRect.width) : size
    readonly property real air: drawn.tightBoundingRect.x - from    // what is left before it

    text: Icons.glyph(name)
    width: to - from
    height: size
    leftPadding: -from
    font.family: Theme.icons
    font.pixelSize: Math.round(size)
    color: Theme.fg
    horizontalAlignment: beside ? Text.AlignLeft : Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter

    TextMetrics {
        id: drawn
        font: root.font
        text: root.text
    }
}
