import QtQuick
import qs.services

// .btn: capitals in a raised frame. "default" is the red primary button,
// "outline" the card one; `small` is the 2px tier (h-9). As wide as its
// label, or as wide as it is made: a label too long for that is cut, or the
// note after it, when there is one.
Raised {
    id: root

    property string text: ""
    property string icon: ""
    property string variant: "outline"
    property bool small: false
    property string note: ""     // a name after the label, quieter and as written
    property string key: ""      // a keycap hint after the label
    property bool caps: true     // false for a label with a time in it, as written

    interactive: true
    activeFocusOnTab: true
    focusRing: activeFocus
    elev: small ? Theme.elevSmall : Theme.elevMedium
    fill: shade(variant === "default" ? Theme.red : (hovered ? Theme.accent : Theme.card))
    edge: shade(focusRing ? Theme.cyan : Theme.line)
    shadow: edge
    implicitHeight: small ? Theme.controlSmall : Theme.control
    implicitWidth: Math.ceil(label.implicitWidth + beside + (note !== "" ? row.spacing + after.implicitWidth : 0)) + around

    // At half strength while it is of no use.
    function shade(c: color): color { return enabled ? c : Theme.faint(c); }

    readonly property int around: 2 * (Theme.border + (small ? Theme.apart : Theme.gutter))
    readonly property real beside: (icon !== "" ? sign.width + row.spacing : 0) + (key !== "" ? cap.width + row.spacing : 0)

    Keys.onReturnPressed: if (enabled) clicked()
    Keys.onEnterPressed: if (enabled) clicked()
    Keys.onSpacePressed: if (enabled) clicked()

    Drawn { id: drawn; word: label }
    Drawn { id: noted; word: after }
    Row {
        id: row
        readonly property real before: root.icon !== "" ? sign.air : drawn.before
        readonly property real behind: root.key !== "" ? 0 : (root.note !== "" ? noted.after : drawn.after)
        x: Math.round((parent.width - width - before + behind) / 2)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.near
        opacity: root.enabled ? 1 : 0.5

        Icon {
            id: sign
            beside: true
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: root.small ? 15 : 17
            color: label.color
        }
        Label {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            visible: text !== ""
            width: Math.min(Math.ceil(implicitWidth), root.width - root.around - root.beside)
            elide: Text.ElideRight
            color: root.variant === "default" ? Theme.redInk : Theme.fg
            size: root.small ? Theme.sizeSmall : Theme.sizeText
            font.capitalization: root.caps ? Font.AllUppercase : Font.MixedCase
            font.letterSpacing: size * 0.025
        }
        // On the label's line, in the room it leaves.
        Label {
            id: after
            anchors.baseline: label.baseline
            text: root.note
            visible: text !== ""
            width: Math.max(0, Math.min(Math.ceil(implicitWidth), root.width - root.around - root.beside - label.width - row.spacing))
            elide: Text.ElideRight
            color: root.variant === "default" ? Theme.redInk : Theme.mutedFg
            size: Theme.sizeSmall
            font.weight: Font.Medium
        }
        Kbd {
            id: cap
            visible: root.key !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.key
            quiet: true
        }
    }
}
