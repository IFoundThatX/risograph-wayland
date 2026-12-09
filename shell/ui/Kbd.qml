import QtQuick
import qs.services

// A keycap: mono, bold, in a small raised frame.
Raised {
    id: root

    property string text: ""
    property real size: 11
    property bool quiet: false     // the search field's faded hint

    elev: quiet ? 0 : Theme.elevSmall
    radius: Theme.radiusSmall
    fill: quiet ? Theme.muted : Theme.card
    edge: quiet ? Qt.rgba(Theme.line.r, Theme.line.g, Theme.line.b, 0.4) : Theme.line
    implicitWidth: Math.max(implicitHeight, label.implicitWidth + 12)
    implicitHeight: Math.round(size * 2)

    Text {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.quiet ? Theme.mutedFg : Theme.fg
        font.family: Theme.mono
        font.pixelSize: Math.round(root.size)
        font.weight: Font.Bold
    }
}
