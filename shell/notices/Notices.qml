import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.ui

// Notification cards, top right of the focused screen, newest on top, and
// under them how many more wait for room. Only those take the pointer; the
// rest of the window lets it through.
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
    // Two of the panels' columns, inside its pads.
    readonly property int cardWidth: Theme.span(2) + 2 * (Theme.border + Theme.pad)
    implicitWidth: room + cardWidth + Theme.elevMedium + room
    readonly property bool waiting: Notifs.next.length > 0
    readonly property real tall: column.implicitHeight + (waiting ? Theme.gutter + more.height : 0)
    implicitHeight: Math.max(1, room + tall + Theme.elevMedium + room)
    color: "transparent"
    WlrLayershell.namespace: "risograph-notices"
    WlrLayershell.layer: WlrLayer.Overlay

    mask: Region {
        item: column
        Region { item: root.waiting ? more : null }
    }

    // Under the bar, with the edge kept at the bottom too. Long cards on a
    // short screen would run past it: the oldest make way until they fit.
    readonly property real space: screen ? screen.height - Theme.barHeight - 2 * Theme.edge : 0

    function fit(): void {
        if (space > 0 && tall > space) Notifs.makeRoom();
    }
    onTallChanged: Qt.callLater(fit)

    Column {
        id: column
        x: root.room
        y: root.room
        spacing: Theme.gutter

        Repeater {
            model: ScriptModel { values: Notifs.popups }
            NoticeCard {
                width: root.cardWidth
            }
        }
    }

    // They come in one by one. A click closes them instead: the X under the
    // pointer.
    Btn {
        id: more
        visible: root.waiting
        anchors.right: column.right
        anchors.top: column.bottom
        anchors.topMargin: Theme.gutter
        small: true
        icon: hovered ? "x" : "bell"
        text: "+" + Notifs.next.length + " more"
        onClicked: Notifs.skip()
    }
}
