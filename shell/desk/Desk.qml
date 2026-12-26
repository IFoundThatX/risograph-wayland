import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// The desk under the windows: the wallpaper, the hard shadows of the
// windows on it, and the title card when the workspace is empty.
PanelWindow {
    id: root

    required property var modelData

    // None for a moment when the screen is unplugged.
    readonly property var layout: Sway.layoutOf(modelData ? modelData.name : "")
    readonly property int barHeight: Theme.barHeight

    screen: modelData
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.bg
    WlrLayershell.namespace: "risograph-desk"
    WlrLayershell.layer: WlrLayer.Background

    Wallpaper {
        anchors.fill: parent
        source: Walls.current
    }

    Shadows {
        anchors.fill: parent
        layout: root.layout
    }

    // The card stands in the middle of what the bar leaves, and is set in a
    // size that follows it.
    Item {
        id: stage
        x: 0
        y: root.barHeight
        width: root.width
        height: root.height - root.barHeight

        // Not behind a panel, where only pieces of it would show around it.
        readonly property bool covered: Ui.panel !== "" && Ui.focusedScreen === root.screen
        readonly property bool wanted: Settings.deskCard && root.layout.empty && !Session.locked && !covered

        CaseCard {
            id: card
            anchors.centerIn: parent
            place: Qt.size(stage.width, stage.height)
            visible: opacity > 0
            opacity: 0

            states: State {
                name: "shown"
                when: stage.wanted
                PropertyChanges { target: card; opacity: 1; anchors.verticalCenterOffset: 0; rotation: 0 }
            }
            anchors.verticalCenterOffset: 10
            rotation: -1

            transitions: [
                Transition {
                    to: "shown"
                    ParallelAnimation {
                        NumberAnimation { property: "opacity"; duration: Theme.pop / 2 }
                        NumberAnimation {
                            properties: "anchors.verticalCenterOffset,rotation"
                            duration: Theme.pop
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.popCurve
                        }
                    }
                },
                // It fades where it stands, and is moved back unseen.
                Transition {
                    from: "shown"
                    SequentialAnimation {
                        NumberAnimation { property: "opacity"; duration: Theme.fast }
                        PropertyAction { properties: "anchors.verticalCenterOffset,rotation" }
                    }
                }
            ]
        }
    }
}
