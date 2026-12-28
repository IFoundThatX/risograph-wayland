import QtQuick
import qs.services

// .input: a raised text field; focus turns the frame and its shadow cyan,
// an invalid value red. The site's selection: yellow ink under near-black
// type. A text too long for it, as a whole IPv6 address is, is set smaller.
Raised {
    id: root

    property alias text: input.text
    property alias input: input
    property string placeholder: ""
    property string icon: ""
    property string hint: ""         // a faded keycap on the right
    property bool mono: false
    property bool invalid: false

    signal accepted()

    focusRing: input.activeFocus
    edge: invalid ? Theme.red : (focusRing ? Theme.cyan : Theme.line)
    shadow: edge
    implicitHeight: Theme.control
    implicitWidth: Theme.span(2)

    readonly property int inset: Theme.border + Theme.apart
    // Where the icon and the text start: the launcher sets them over its
    // rows'. The keycap ends as far from the other side.
    property int iconX: inset
    property int textX: icon !== "" ? iconX + lead.width + Theme.near : inset

    function focusField(): void {
        input.forceActiveFocus();
    }

    Icon {
        id: lead
        visible: root.icon !== ""
        x: root.iconX
        anchors.verticalCenter: parent.verticalCenter
        name: root.icon
        size: 17
        color: Theme.mutedFg
    }

    // On the line a label in the middle of the field would stand on.
    TextInput {
        id: input
        x: root.textX
        y: empty.y + empty.baselineOffset - baselineOffset
        width: parent.width - x - (root.hint !== "" ? kbd.width + kbd.anchors.rightMargin + Theme.near : root.inset)
        clip: true
        color: Theme.fg
        selectionColor: Theme.yellow
        selectedTextColor: Theme.stampInk
        selectByMouse: true
        font.family: root.mono ? Theme.mono : Theme.sans
        font.pixelSize: full.advanceWidth > width - Theme.hair ? Theme.sizeSmall : Theme.sizeText
        font.weight: root.mono ? Theme.bold : Font.Medium
        cursorDelegate: Caret {
            width: Theme.hair
            visible: input.activeFocus
            blinking: input.activeFocus
        }
        onAccepted: root.accepted()
    }
    // What is typed, at its usual size. The caret stands after it.
    TextMetrics {
        id: full
        text: input.text
        font.family: input.font.family
        font.weight: input.font.weight
        font.pixelSize: Theme.sizeText
    }
    Label {
        id: empty
        x: input.x
        anchors.verticalCenter: parent.verticalCenter
        width: input.width
        opacity: input.text === "" ? 1 : 0
        text: root.placeholder
        color: Theme.mutedFg
        font: input.font
        elide: Text.ElideRight
    }

    // As far from the right as the icon is from the left.
    Kbd {
        id: kbd
        visible: root.hint !== ""
        anchors.right: parent.right
        anchors.rightMargin: root.iconX
        anchors.verticalCenter: parent.verticalCenter
        text: root.hint
        quiet: true
    }
}
