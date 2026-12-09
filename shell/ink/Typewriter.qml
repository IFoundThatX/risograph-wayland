import QtQuick
import qs.services

// Text that types itself in, like the site's tty panel (a stepped reveal with
// a block caret), whenever it changes. The layout takes the full width at once,
// so neighbours never shuffle while it types.
Item {
    id: root

    property string text: ""
    property color color: Theme.fg
    property string family: Theme.display
    property int pixelSize: 14
    property int weight: Font.DemiBold
    property real tracking: 0
    property bool uppercase: false
    property int shown: text.length
    readonly property bool typing: type.running

    implicitWidth: metrics.advanceWidth + caretMetrics.advanceWidth
    implicitHeight: label.implicitHeight

    TextMetrics {
        id: metrics
        text: root.text
        font: label.font
    }
    TextMetrics {
        id: caretMetrics
        text: "▋"
        font: label.font
    }

    Text {
        id: label
        width: root.width
        elide: Text.ElideRight
        text: root.text.substring(0, root.shown) + (root.typing ? "▋" : "")
        color: root.color
        font.family: root.family
        font.pixelSize: root.pixelSize
        font.weight: root.weight
        font.letterSpacing: root.tracking
        font.capitalization: root.uppercase ? Font.AllUppercase : Font.MixedCase
    }

    onTextChanged: {
        type.stop()
        if (!Motion.enabled || text.length === 0) {
            shown = text.length
            return
        }
        shown = 0
        type.to = text.length
        type.duration = Math.min(450, 60 + text.length * 16)
        type.start()
    }

    NumberAnimation {
        id: type
        target: root
        property: "shown"
        from: 0
    }
}
