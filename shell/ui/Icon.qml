import QtQuick
import qs.services
import "Icons.js" as Icons

// A Lucide icon, drawn from the subset font (fonts/lucide-riso.ttf).
Text {
    property string name: ""
    property real size: 16

    text: Icons.glyph(name)
    width: size
    height: size
    font.family: Theme.icons
    font.pixelSize: Math.round(size)
    color: Theme.fg
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
}
