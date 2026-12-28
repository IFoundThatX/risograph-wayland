import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.ui

// A flag falls: a rubber stamp slams onto the middle of the screen, tilted
// like the site's CLASSIFIED stamp, over a halftone burst in the flag's
// colour, with the box and the time it took. Made for the video; gone after
// three seconds.
PanelWindow {
    id: root

    property string what: ""       // USER or ROOT
    property string took: ""       // seconds on the box, as riso hands them
    property bool shown: false

    // USER in cyan, ROOT in red, as on the bar; on paper in inks dark
    // enough to read.
    readonly property color ink: what === "ROOT" ? "#C9301C" : "#0F7F95"
    readonly property color burst: what === "ROOT" ? Theme.red : Theme.cyan

    function show(w: string, t: string): void {
        what = w;
        took = t;
        shown = true;
        slam.restart();
        hide.restart();
    }

    // A panel that opens has the screen for itself.
    Connections {
        target: Ui
        function onOwned(w, t) { root.show(w, t); }
        function onPanelChanged() { if (Ui.panel !== "") root.shown = false; }
    }

    Timer {
        id: hide
        interval: 3000
        onTriggered: root.shown = false
    }

    screen: Ui.focusedScreen
    visible: shown || stage.opacity > 0
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "risograph-owned"
    WlrLayershell.layer: WlrLayer.Overlay

    Item {
        id: stage
        anchors.centerIn: parent
        width: 760
        height: 420
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.motion ? 260 : 0 } }

        // The burst: halftone behind the stamp, past it on every side
        // however long the name on it.
        Halftone {
            anchors.centerIn: parent
            width: plate.width + 120
            height: plate.height + 140
            dot: Theme.alpha(root.burst, 0.8)
            pitch: 12
            dotRadius: 2.2
            rotation: -8
        }

        Item {
            id: stamp
            anchors.centerIn: parent
            width: plate.width
            height: plate.height
            rotation: -8
            transform: Baseline {}

            Raised {
                id: plate
                readonly property int around: 2 * (border + Theme.pad + Theme.near)
                width: words.implicitWidth + around
                height: words.implicitHeight + around
                elev: Theme.elevLarge
                border: 5
                radius: 8
                fill: Theme.paper
                edge: Theme.stampInk
                shadow: Theme.stampInk

                Column {
                    id: words
                    anchors.centerIn: parent
                    spacing: Theme.pad

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: Theme.pad
                        Icon {
                            beside: true
                            anchors.verticalCenter: parent.verticalCenter
                            name: root.what === "ROOT" ? "crown" : "flag"
                            size: 59
                            color: root.ink
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.what + " OWNED"
                            color: root.ink
                            size: 84
                            font.family: Theme.display
                            font.letterSpacing: -1
                        }
                    }
                    Meta {
                        anchors.horizontalCenter: parent.horizontalCenter
                        caps: false
                        text: Target.title.toUpperCase() + (root.took !== "" && !isNaN(root.took) ? " · IN " + Target.duration(Number(root.took)) : "")
                        color: Theme.stampInk
                        size: 20
                        font.letterSpacing: Theme.hair
                    }
                }
            }
        }

        // Slam: from big and light to its place, with the site's overshoot.
        ParallelAnimation {
            id: slam
            NumberAnimation {
                target: stamp
                property: "scale"
                from: Theme.motion ? 1.9 : 1
                to: 1
                duration: Theme.motion ? 320 : 0
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.popCurve
            }
            NumberAnimation {
                target: stamp
                property: "rotation"
                from: Theme.motion ? -14 : -8
                to: -8
                duration: Theme.motion ? 320 : 0
                easing.type: Easing.OutCubic
            }
        }
    }
}
