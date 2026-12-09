import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.ink

// The stage: where every keyboard panel is shown.
//
// An overlay surface on the output that has focus, over the windows (full-
// screen ones too) but out of the bar's reserved strip, so the bar stays
// live above it; it takes the keyboard for as long as a panel is up. Behind
// the panel: the sheet dimmed and printed over with a soft halftone, as the
// site's modals.
//
// A panel is pressed down onto the sheet (up 16px, out of a -1deg tilt, on
// the overshooting curve) with its title tag stamped a beat later; it leaves
// as the site's toasts leave. Switching panels flips the card.
PanelWindow {
    id: stage

    screen: scr
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "riso-stage"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Normal
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    visible: false

    property string current: ""
    property var scr: Wm.focusedScreen

    Connections {
        target: Riso
        function onPanelChanged() { stage.follow() }
    }

    function follow() {
        const want = Riso.panel
        if (want !== "") {
            if (!visible || leave.running) {
                leave.stop()
                scr = Wm.focusedScreen
                current = want
                visible = true
                enter.restart()
            } else if (current !== want) {
                next = want
                flip.restart()
            }
        } else if (visible && !leave.running) {
            enter.stop()
            leave.restart()
        }
    }

    property string next: ""

    function finishClose() {
        visible = false
        current = ""
        Theme.setPreview(null)
        // the panel is gone (its Loader emptied): collect what it left in
        // the JS heap now, while nothing is animating
        collect.restart()
    }

    Timer { id: collect; interval: 400; onTriggered: gc() }

    Item {
        id: root
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Riso.close()

        // ---- the backdrop ----
        Item {
            id: backdrop
            anchors.fill: parent
            opacity: 0

            Rectangle {
                anchors.fill: parent
                color: Theme.alpha(Theme.bg, 0.6)
            }
            Halftone {
                anchors.fill: parent
                role: "FG"
                strength: 0.1
                step: 9
                radius: 1.1
            }
            Grain { anchors.fill: parent }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: Riso.close()
            }
        }

        // ---- the panel ----
        Item {
            id: sheet
            width: loader.item ? loader.item.implicitWidth + 6 : 640
            height: loader.item ? loader.item.implicitHeight + 6 + 3 * 2 : 400
            x: Math.round((parent.width - width) / 2)
            y: Math.round(Math.max(36, Math.min(parent.height * 0.12, parent.height - height - 24)))
            opacity: 0

            transform: [
                Translate { id: drop; y: 16 },
                Rotation { id: tilt; origin.x: sheet.width / 2; origin.y: sheet.height / 2; angle: -1 },
                Scale { id: squash; origin.x: sheet.width / 2; origin.y: sheet.height / 2 }
            ]

            Card {
                anchors.fill: parent
                elev: 6
                rule: 3
                fill: Theme.surface

                Loader {
                    id: loader
                    anchors.fill: parent
                    source: stage.current !== ""
                        ? Qt.resolvedUrl("panels/" + stage.current.charAt(0).toUpperCase() + stage.current.substring(1) + "Panel.qml")
                        : ""
                    onLoaded: Qt.callLater(() => { if (item && item.focusField) item.focusField() })
                }
            }

            // the folder tab: the panel's name, stamped on the card's edge
            Stamp {
                id: tag
                x: 18
                y: -15
                text: loader.item ? loader.item.title : ""
                icon: loader.item ? loader.item.icon : ""
                fill: Theme.hilite
                ink: Theme.onHilite
                elev: 2
                fontSize: 11
                faceHeight: 24
                rotation: -1.4
                visible: text !== ""
            }
        }
    }

    // ---- motion ----

    ParallelAnimation {
        id: enter
        NumberAnimation { target: backdrop; property: "opacity"; to: 1; duration: Motion.base; easing.type: Easing.OutCubic }
        NumberAnimation { target: sheet; property: "opacity"; from: 0; to: 1; duration: Motion.fast }
        NumberAnimation { target: drop; property: "y"; from: 16; to: 0; duration: Motion.pop; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve }
        NumberAnimation { target: tilt; property: "angle"; from: -1; to: 0; duration: Motion.pop; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve }
        NumberAnimation { target: squash; properties: "xScale,yScale"; from: 0.97; to: 1; duration: Motion.pop; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve }
        SequentialAnimation {
            PauseAnimation { duration: Motion.enabled ? 120 : 0 }
            ScriptAction { script: tag.thunk() }
        }
    }

    ParallelAnimation {
        id: leave
        NumberAnimation { target: backdrop; property: "opacity"; to: 0; duration: Motion.base; easing.type: Easing.InQuad }
        NumberAnimation { target: sheet; property: "opacity"; to: 0; duration: Motion.enabled ? 200 : 0; easing.type: Easing.InQuad }
        NumberAnimation { target: drop; property: "y"; to: 8; duration: Motion.enabled ? 200 : 0; easing.type: Easing.InQuad }
        NumberAnimation { target: tilt; property: "angle"; to: 1; duration: Motion.enabled ? 200 : 0; easing.type: Easing.InQuad }
        onFinished: stage.finishClose()
    }

    SequentialAnimation {
        id: flip
        ParallelAnimation {
            NumberAnimation { target: sheet; property: "opacity"; to: 0; duration: Motion.quick }
            NumberAnimation { target: squash; properties: "xScale,yScale"; to: 0.96; duration: Motion.quick }
        }
        ScriptAction {
            script: {
                stage.current = stage.next
                Theme.setPreview(null)
            }
        }
        ScriptAction { script: enter.restart() }
    }
}
