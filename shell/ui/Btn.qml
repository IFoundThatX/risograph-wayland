import QtQuick
import qs.services

// .btn: capitals in a raised frame. "default" is the red primary button,
// "outline" the card one; `small` is the 2px tier (h-9). As wide as its
// label, or as wide as it is made: a label too long for that is cut.
Raised {
    id: root

    property string text: ""
    property string icon: ""
    property string variant: "outline"
    property bool small: false
    property string over: ""     // a caption over the label: a name, as written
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
    implicitWidth: Math.ceil(Math.max(label.implicitWidth, over !== "" ? caption.implicitWidth : 0) + beside) + around

    // At half strength while it is of no use.
    function shade(c: color): color { return enabled ? c : Theme.faint(c); }

    readonly property int around: 2 * (Theme.border + (small || over !== "" ? Theme.apart : Theme.gutter))
    readonly property real beside: (icon !== "" ? sign.width + row.spacing : 0) + (key !== "" ? cap.width + row.spacing : 0)
    readonly property real most: width - around - beside

    // A name too long for its button is set smaller before it is cut.
    TextMetrics {
        id: named
        text: root.text
        font.family: Theme.sans
        font.weight: Font.DemiBold
        font.pixelSize: Theme.sizeSmall
    }

    Keys.onReturnPressed: if (enabled) clicked()
    Keys.onEnterPressed: if (enabled) clicked()
    Keys.onSpacePressed: if (enabled) clicked()

    Drawn { id: drawn; word: label }
    Drawn { id: drawnOver; word: caption }
    // In the middle by what is drawn: from the icon, or the first letter, to the
    // end of the longer line.
    Row {
        id: row
        readonly property real before: root.icon !== "" ? sign.air : drawn.before
        readonly property real behind: root.key !== "" ? 0
            : words.width - Math.max(label.width - drawn.after, root.over !== "" ? caption.width - drawnOver.after : 0)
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
        Column {
            id: words
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.tight

            Meta {
                id: caption
                text: root.over
                visible: text !== ""
                size: Theme.sizeTiny
            }
            // Of a name the end tells as much as the beginning.
            Label {
                id: label
                text: root.text
                visible: text !== ""
                width: Math.min(Math.ceil(implicitWidth), root.most)
                elide: root.over !== "" ? Text.ElideMiddle : Text.ElideRight
                color: root.variant === "default" ? Theme.redInk : Theme.fg
                size: root.over !== "" && named.advanceWidth > root.most ? Theme.sizeTiny
                    : (root.small || root.over !== "" ? Theme.sizeSmall : Theme.sizeText)
                font.capitalization: root.caps && root.over === "" ? Font.AllUppercase : Font.MixedCase
                font.letterSpacing: root.over !== "" ? 0 : size * 0.025
                font.weight: root.over !== "" ? Font.DemiBold : Theme.bold
            }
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
