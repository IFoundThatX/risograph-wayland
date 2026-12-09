import QtQuick
import Quickshell
import Quickshell.I3
import qs.services
import qs.ink

// The stage: where every keyboard panel is shown.
//
// It is an ordinary i3 window (one that i3 floats, by its title), because
// only a managed window can take the keyboard on X11; it covers the screen
// below the bar, so the bar stays live above it. Behind the panel: the
// sheet dimmed and printed over with a soft halftone, as the site's modals.
//
// A panel is pressed down onto the sheet (up 16px, out of a -1deg tilt, on
// the overshooting curve) with its title tag stamped a beat later; it leaves
// as the site's toasts leave. Switching panels flips the card.
FloatingWindow {
    id: stage

    title: "riso-stage"
    color: "transparent"
    visible: false

    property string current: ""
    property var scr: null
    readonly property int barH: Riso.barVisible ? 40 : 0
    readonly property bool composited: Compositor.composited

    implicitWidth: scr ? scr.width : 1280
    implicitHeight: scr ? scr.height - barH : 720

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
                place.restart()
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

    // i3 floats the stage where it likes; put it under the bar, on the
    // screen that has focus (i3 counts in device pixels)
    Timer {
        id: place
        interval: 1
        onTriggered: {
            if (!stage.scr) return
            const r = stage.scr.devicePixelRatio || 1
            I3.dispatch('[title="^riso-stage$"] move absolute position '
                        + Math.round(stage.scr.x * r) + " px " + Math.round((stage.scr.y + stage.barH) * r) + " px")
        }
    }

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
                color: stage.composited ? Theme.alpha(Theme.bg, 0.6) : Theme.bg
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
