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

        // Under the bar, a seventh of the way down when there is room; a panel
        // taller or wider than the screen (the key sheet at 720p) is scaled
        // down to fit rather than cut.
        readonly property int topEdge: Theme.barHeight + Theme.edge
        readonly property real fit: loader.height > 0 && loader.width > 0
            ? Math.min(1, (height - topEdge - Theme.edge) / loader.height, (width - 2 * Theme.edge) / loader.width) : 1
        readonly property int restY: Math.round(Math.max(topEdge,
            Math.min(height * 0.14, height - Theme.edge - loader.height * fit)))

        Loader {
            id: loader
            property real lift: 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: scope.restY + lift
            scale: scope.fit
            transformOrigin: Item.Top
            active: root.showing !== ""
            focus: true
            source: root.showing === "" ? "" : {
                launcher: "Launcher.qml",
                target: "TargetPanel.qml",
                power: "PowerPanel.qml",
                looks: "LooksPanel.qml",
                keys: "KeysPanel.qml"
            }[root.showing]

            opacity: root.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }

            // A click inside the panel stays in it.
            MouseArea {
                z: -1
                anchors.fill: parent
            }

            onLoaded: {
                pop.restart();
                item.forceActiveFocus();
            }
            onOpacityChanged: if (opacity === 0 && !root.open) root.showing = ""
        }

        // The site's pop-in: up from 10px below, straightening a 1° tilt.
        ParallelAnimation {
            id: pop
            NumberAnimation {
                target: loader
                property: "lift"
                from: Theme.motion ? 10 : 0
                to: 0
                duration: Theme.pop
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.popCurve
            }
            NumberAnimation {
                target: loader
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
