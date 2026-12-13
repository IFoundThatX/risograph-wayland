import QtQuick
import qs.services

// Keycaps: mono, bold, each in a small raised frame, a few px apart, the
// same on every surface. `text` is one cap; `keys` a combination, a cap
// per key, where "|" reads "or" between two of them and "…" is a faded cap
// for a run (1 … 0). A `caption` after the caps says what they do.
Row {
    id: root

    property string text: ""
    property var keys: []
    property real size: 10
    property bool quiet: false     // a faded hint, as the search field's ESC
    property string caption: ""

    spacing: Theme.elevSmall + 4

    Repeater {
        model: root.keys.length > 0 ? root.keys : (root.text !== "" ? [root.text] : [])

        Raised {
            id: cap
            required property string modelData
            readonly property bool or: modelData === "|"
            readonly property bool faded: root.quiet || modelData === "…"

            anchors.verticalCenter: parent.verticalCenter
            width: or ? label.implicitWidth + 4 : Math.max(height, label.implicitWidth + 12)
            height: Math.round(root.size * 2)
            elev: or || faded ? 0 : Theme.elevSmall
            border: or ? 0 : Theme.border
            radius: Theme.radiusSmall
            fill: or ? "transparent" : (faded ? Theme.muted : Theme.card)
            edge: faded ? Theme.alpha(Theme.line, 0.4) : Theme.line

            Text {
                id: label
                anchors.centerIn: parent
                text: cap.or ? "or" : cap.modelData
                color: cap.or || cap.faded ? Theme.mutedFg : Theme.fg
                font.family: Theme.mono
                font.pixelSize: Math.round(root.size)
                font.weight: cap.or ? Font.Normal : Font.Bold
            }
        }
    }

    Meta {
        visible: root.caption !== ""
        anchors.verticalCenter: parent.verticalCenter
        leftPadding: 2
        text: root.caption
        size: root.size
    }
}
