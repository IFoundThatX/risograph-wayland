import QtQuick
import qs.services

// Keycaps: mono, bold, each in a small raised frame, a few px apart, the
// same on every surface. `text` is one cap; `keys` a combination, a cap
// per key, where "|" reads "or" between two of them and "…" is a faded cap
// for a run (1 … 0). A `caption` after the caps says what they do. The quiet
// ones are faded: a hint in a field, or a key with nothing to do now.
Row {
    id: root

    property string text: ""
    property var keys: []
    property real size: Theme.sizeTiny
    property bool quiet: false
    property string caption: ""

    // The same gap after a cap's shadow as inside its frame.
    spacing: Theme.elevSmall + Theme.tight

    Repeater {
        model: root.keys.length > 0 ? root.keys : (root.text !== "" ? [root.text] : [])

        Raised {
            id: cap
            required property string modelData
            readonly property bool or: modelData === "|"
            readonly property bool faded: root.quiet || modelData === "…"
            readonly property int around: 2 * (Theme.border + Theme.tight)

            anchors.verticalCenter: parent.verticalCenter
            // By the room its letters take in the line, not by what is drawn of
            // the last one: SPACE is as wide as ENTER.
            readonly property int taken: Math.ceil(drawn.advanceWidth / drawn.scale - 0.05)
            width: or ? taken + Theme.tight : Math.max(height, taken + around)
            height: label.cap + around
            elev: or || faded ? 0 : Theme.elevSmall
            border: or ? 0 : Theme.border
            radius: Theme.radiusSmall
            fill: or ? "transparent" : (faded ? Theme.muted : Theme.card)
            edge: faded ? Theme.alpha(Theme.line, 0.4) : Theme.line

            Drawn { id: drawn; word: label }
            Label {
                id: label
                x: Math.round((parent.width - width - drawn.before + drawn.after) / 2)
                anchors.verticalCenter: parent.verticalCenter
                // The run's dots sit on the line: up to the middle of the cap.
                anchors.verticalCenterOffset: cap.modelData === "…" ? 1 - this.cap / 2 : 0
                text: cap.or ? "or" : cap.modelData
                color: cap.or || cap.faded ? Theme.mutedFg : Theme.fg
                size: root.size
                font.family: Theme.mono
                font.weight: cap.or ? Font.Normal : Theme.bold
            }
        }
    }

    Meta {
        visible: root.caption !== ""
        anchors.verticalCenter: parent.verticalCenter
        leftPadding: Theme.hair
        text: root.caption
        color: root.quiet ? Theme.faint(Theme.mutedFg) : Theme.mutedFg
    }
}
