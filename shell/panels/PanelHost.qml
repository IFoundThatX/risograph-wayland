import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.ui

// The one window the panels open in: over everything on the focused
// screen, with the keyboard, on a dimmed desk. Esc or a click on the desk
// closes it; the key that opened a panel closes it too.
PanelWindow {
    id: root

    readonly property bool open: Ui.panel !== "" && !Session.locked
    property string showing: ""

    onOpenChanged: if (open) showing = Ui.panel
    Connections {
        target: Ui
        function onPanelChanged() {
            if (Ui.panel !== "") root.showing = Ui.panel;
        }
    }

    screen: Ui.focusedScreen
    visible: open || scrim.opacity > 0
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "risograph-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Rectangle {
        id: scrim
        anchors.fill: parent
        color: Theme.alpha(Theme.ink, Theme.dark ? 0.55 : 0.35)
        opacity: root.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }

        MouseArea {
            anchors.fill: parent
            onClicked: Ui.close()
        }
    }

    FocusScope {
        id: scope
        anchors.fill: parent
        focus: root.open
        Keys.onEscapePressed: Ui.close()

        // In the middle of what the bar leaves, as the desk's card is. A panel
        // taller or wider than the screen is scaled down to fit rather than
        // cut.
        readonly property int topEdge: Theme.barHeight + Theme.edge
        readonly property real room: height - topEdge - Theme.edge
        readonly property real fit: stage.height > 0 && stage.width > 0
            ? Math.min(1, room / stage.height, (width - 2 * Theme.edge) / stage.width) : 1
        readonly property int restY: Math.round(Math.max(topEdge, (Theme.barHeight + height - stage.settled * fit) / 2))

        // What is placed and turned is this and not the Loader itself: that
        // takes its size anew each time it moves.
        Item {
            id: stage
            property real lift: 0
            readonly property real settled: loader.item ? loader.item.settled : 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: scope.restY + lift
            width: loader.width
            height: loader.height
            scale: scope.fit
            transformOrigin: Item.Top
            opacity: root.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            onOpacityChanged: if (opacity === 0 && !root.open) root.showing = ""

            // A click inside the panel stays in it.
            MouseArea { anchors.fill: parent }

            Loader {
                id: loader
                active: root.showing !== ""
                focus: true
                source: root.showing === "" ? "" : {
                    launcher: "Launcher.qml",
                    target: "TargetPanel.qml",
                    power: "PowerPanel.qml",
                    looks: "LooksPanel.qml",
                    keys: "KeysPanel.qml"
                }[root.showing]

                onLoaded: {
                    item.room = Qt.binding(() => scope.room);
                    item.said = Qt.binding(() => Ui.aside);
                    pop.restart();
                    item.forceActiveFocus();
                }
            }
        }

        // The site's pop-in: up from 10px below, straightening a 1° tilt.
        ParallelAnimation {
            id: pop
            NumberAnimation {
                target: stage
                property: "lift"
                from: Theme.motion ? 10 : 0
                to: 0
                duration: Theme.pop
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.popCurve
            }
            NumberAnimation {
                target: stage
                property: "rotation"
                from: Theme.motion ? -1 : 0
                to: 0
                duration: Theme.pop
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.popCurve
            }
        }
    }
}
