import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.ui

// A flag falls: a rubber stamp slams onto the middle of the screen, tilted
// like the site's CLASSIFIED stamp, over a red halftone burst, with the box
// and the time it took. Made for the video; gone after three seconds.
PanelWindow {
    id: root

    property string what: ""       // USER or ROOT
    property string took: ""
    property bool shown: false

    // riso hands the time as the clock writes it ("11m", "1h 05m"); in
    // capitals "11M" could read as eleven million, so it is spelled out.
    function spoken(t: string): string {
        if (t === "0m") return "under a minute";
        return t.replace(/(\d+)h/, "$1 h").replace(/(\d+)m/, "$1 min");
    }

    function show(w: string, t: string): void {
        what = w;
        took = t;
        shown = true;
        slam.restart();
        hide.restart();
    }

    Connections {
        target: Ui
        function onOsd(k, l, v) {
            if (k === "owned") root.show(l, v);
        }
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

        // The burst: red halftone behind the stamp.
        Halftone {
            anchors.centerIn: parent
            width: 600
            height: 300
            dot: Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.8)
            spacing: 12
            dotRadius: 2.2
            rotation: -8
        }

        Item {
            id: stamp
            anchors.centerIn: parent
            width: plate.width
            height: plate.height
            rotation: -8

            Raised {
                id: plate
                width: words.implicitWidth + 64
                height: words.implicitHeight + 40
                elev: Theme.elevLarge
                border: 5
                radius: 8
                fill: Theme.paper
                edge: Theme.stampInk
                shadow: Theme.stampInk

                Column {
                    id: words
                    anchors.centerIn: parent
                    spacing: 2

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 16
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: root.what === "ROOT" ? "crown" : "flag"
                            size: 58
                            color: "#C9301C"
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.what + " OWNED"
                            color: "#C9301C"
                            font.family: Theme.display
                            font.pixelSize: 84
                            font.weight: Font.Bold
                            font.letterSpacing: -1
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: ((Target.name || Target.ip) + (root.took ? " · in " + root.spoken(root.took) : "")).toUpperCase()
                        color: Theme.stampInk
                        font.family: Theme.mono
                        font.pixelSize: 20
                        font.weight: Font.Bold
                        font.letterSpacing: 2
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
