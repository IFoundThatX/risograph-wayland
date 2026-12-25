import QtQuick
import qs.services

// The site's elevation: one hard, zero-blur shadow, elev px down-right in
// the line colour. Interactive ones lift on hover (the face moves up by
// elev/2, the shadow stays: 1.5x) and press flat on click. Focus turns the
// border and the shadow cyan. Children go on the face.
Item {
    id: root

    property int elev: Theme.elevMedium
    property color fill: Theme.card
    property color edge: focusRing ? Theme.cyan : Theme.line
    property color shadow: focusRing ? Theme.cyan : Theme.line
    property int border: Theme.border
    property real radius: Theme.radius
    property bool lifted: interactive && enabled && area.containsMouse
    property bool pressed: interactive && enabled && area.pressed
    property bool focusRing: false
    property bool clipFace: false
    // A whole-surface click target (cards with buttons inside keep it off).
    property bool interactive: false
    readonly property bool hovered: area.containsMouse
    default property alias content: face.data

    signal clicked()

    readonly property real shift: pressed ? elev : (lifted ? -elev / 2 : 0)

    transform: Baseline { on: root.rotation !== 0 }

    Rectangle {
        x: root.elev
        y: root.elev
        width: root.width
        height: root.height
        radius: root.radius
        color: root.shadow
        visible: root.elev > 0
        antialiasing: true
    }

    Rectangle {
        id: face
        x: root.shift
        y: root.shift
        width: root.width
        height: root.height
        radius: root.radius
        color: root.fill
        border.width: root.border
        border.color: root.edge
        clip: root.clipFace
        antialiasing: true

        Behavior on x { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
    }

    // On the frame, not the face: a lifted face must not slide out from
    // under the pointer and drop the hover.
    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.interactive && root.enabled
        hoverEnabled: enabled
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
