import QtQuick
import qs.services

// .icon-tile: a square, raised, slightly tilted, an icon in the middle (the
// logo's skull tile, the launcher's action icons).
Raised {
    id: root

    property string icon: ""
    property color ink: Theme.fg
    property real iconSize: Math.round(width * 0.56)
    property real tilt: 0

    elev: Theme.elevSmall
    radius: Theme.radiusTile
    rotation: tilt
    implicitWidth: 36
    implicitHeight: 36

    Icon {
        anchors.centerIn: parent
        name: root.icon
        size: root.iconSize
        color: root.ink
    }

    Behavior on rotation { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
}
