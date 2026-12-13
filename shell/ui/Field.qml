import QtQuick
import qs.services

// .input: a raised text field; focus turns the frame and its shadow cyan,
// an invalid value red. The site's selection: yellow ink under near-black
// type.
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
    implicitHeight: 42
    implicitWidth: 240

    function focusField(): void {
        input.forceActiveFocus();
    }

    Icon {
        id: lead
        visible: root.icon !== ""
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        name: root.icon
        size: 16
        color: Theme.mutedFg
    }

    TextInput {
        id: input
        anchors.verticalCenter: parent.verticalCenter
        x: lead.visible ? lead.x + lead.width + 10 : 12
        width: parent.width - x - (kbd.visible ? kbd.width + 20 : 12)
        clip: true
        color: Theme.fg
        selectionColor: Theme.yellow
        selectedTextColor: Theme.stampInk
        selectByMouse: true
        font.family: root.mono ? Theme.mono : Theme.sans
        font.pixelSize: 15
        font.weight: root.mono ? Font.Bold : Font.Medium
        cursorDelegate: Caret {
            width: 2
            visible: input.activeFocus
            blinking: input.activeFocus
        }
        onAccepted: root.accepted()

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text === ""
            text: root.placeholder
            color: Theme.mutedFg
            font: input.font
            elide: Text.ElideRight
            width: parent.width
        }
    }

    Kbd {
        id: kbd
        visible: root.hint !== ""
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        text: root.hint
        quiet: true
    }
}
