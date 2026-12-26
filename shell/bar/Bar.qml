import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// The top bar: the site's navbar (card, 3px rule under it). What stands on
// it is in Strip.qml.
PanelWindow {
    id: root

    required property var modelData

    screen: modelData
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.barHeight
    color: Theme.card
    WlrLayershell.namespace: "risograph-bar"
    WlrLayershell.layer: WlrLayer.Top

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: Theme.borderLarge
        color: Theme.line
    }

    Strip {
        anchors.fill: parent
        anchors.bottomMargin: Theme.borderLarge
        anchors.leftMargin: Theme.edge
        anchors.rightMargin: Theme.edge
        // None for a moment when the screen is unplugged.
        output: root.modelData ? root.modelData.name : ""
    }
}
