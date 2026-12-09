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
    margins {
        top: 14
        right: 18
    }
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    implicitWidth: 380 + Theme.elevMedium + 4
    implicitHeight: Math.max(1, column.implicitHeight + Theme.elevMedium + 14)
    color: "transparent"
    WlrLayershell.namespace: "risograph-notices"
    WlrLayershell.layer: WlrLayer.Overlay

    mask: Region { item: column }

    Column {
        id: column
        y: 4
        spacing: 14

        Repeater {
            model: ScriptModel { values: Notifs.popups }
            NoticeCard {}
        }
    }
}
