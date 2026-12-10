import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// Notification cards, top right of the focused screen, newest on top.
// Only the cards take the pointer; the rest of the window lets it through.
PanelWindow {
    id: root

    screen: Ui.focusedScreen
    visible: Notifs.popups.length > 0 && !Session.locked
    anchors {
        top: true
        right: true
    }
    // The cards' faces keep the windows' gutter from the bar and the screen's
    // edge; the window has room around them for the hover lift and shadow.
    readonly property int room: 2
    margins {
        top: Theme.edge - room
        right: Theme.edge - Theme.elevMedium - room
    }
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    implicitWidth: room + 380 + Theme.elevMedium + room
    implicitHeight: Math.max(1, room + column.implicitHeight + Theme.elevMedium + room)
    color: "transparent"
    WlrLayershell.namespace: "risograph-notices"
    WlrLayershell.layer: WlrLayer.Overlay

    mask: Region { item: column }

    Column {
        id: column
        x: root.room
        y: root.room
        spacing: Theme.gutter

        Repeater {
            model: ScriptModel { values: Notifs.popups }
            NoticeCard {}
        }
    }
}
