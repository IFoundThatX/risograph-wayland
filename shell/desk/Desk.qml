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

    // The card follows the screen's size: made for 1600x900, readable at
    // 720p. It stands in the middle of what the bar leaves.
    Item {
        id: stage
        x: 0
        y: root.barHeight
        width: root.width
        height: root.height - root.barHeight

        readonly property bool wanted: Settings.deskCard && root.layout.empty && !Session.locked

        CaseCard {
            id: card
            anchors.centerIn: parent
            room: stage.width - 2 * Theme.edge
            unit: Math.max(0.75, Math.min(1.4, Math.min(stage.width / 1600, stage.height / (900 - root.barHeight))))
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
                Transition {
                    from: "shown"
                    NumberAnimation { property: "opacity"; duration: Theme.fast }
                }
            ]
        }
    }
}
