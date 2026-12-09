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
// The dimmed sheet is laid down whole, in the panel's first frame, and
// lifted whole when it has gone: it covers the screen, and every frame of a
// fade would make sway composite (and a VM's display ship) the whole screen
// again. All the motion is in the panel itself, a small part of it. The panel
// drops onto the sheet (down 16px, on the overshooting curve) held above the
// paper, and lands: its face comes down onto its own hard shadow, pressing
// into it for a moment. Its title tag is stamped a beat later; it leaves
// lifting off as it fades. Only translation and opacity move: text keeps its
// cached glyphs, where a turned or scaled panel would have every letter
// rasterised again in each frame. Switching panels drops the card and deals
// the next one.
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
        // Laid down and lifted whole, never faded (see the top). The dim is
        // the theme's final paper colour, not the one easing during a theme
        // switch: a fading colour would repaint the whole screen each frame.
        Item {
            id: backdrop
            anchors.fill: parent

            Rectangle {
                anchors.fill: parent
                color: Theme.alpha(Theme.target("BG"), 0.6)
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

            // whole pixels only: text and rules stay crisp as it moves
            property real dropY: 16
            transform: Translate { y: Math.round(sheet.dropY) }

            Card {
                id: card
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
            // (it rides on the face as the face lands)
            Stamp {
                id: tag
                x: 18 + Math.round(card.lift)
                y: -15 + Math.round(card.lift)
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

    // in: dropped onto the sheet, held above the paper (the face 5px off its
    // shadow), then landed: the face presses past its shadow's edge and
    // settles, on the overshooting curve
    ParallelAnimation {
        id: enter
        NumberAnimation { target: sheet; property: "opacity"; from: 0; to: 1; duration: Motion.fast }
        NumberAnimation { target: sheet; property: "dropY"; from: 16; to: 0; duration: Motion.pop; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve }
        NumberAnimation { target: card; property: "lift"; from: -5; to: 0; duration: Motion.pop; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve }
        SequentialAnimation {
            PauseAnimation { duration: Motion.enabled ? 120 : 0 }
            ScriptAction { script: tag.thunk() }
        }
    }

    // out: lifted off the paper as it fades; the sheet goes with it
    ParallelAnimation {
        id: leave
        NumberAnimation { target: sheet; property: "opacity"; to: 0; duration: Motion.enabled ? 140 : 0; easing.type: Easing.InQuad }
        NumberAnimation { target: sheet; property: "dropY"; to: 8; duration: Motion.enabled ? 140 : 0; easing.type: Easing.InQuad }
        NumberAnimation { target: card; property: "lift"; to: -3; duration: Motion.enabled ? 140 : 0; easing.type: Easing.OutQuad }
        onFinished: stage.finishClose()
    }

    // another panel: this one drops away, the next is dealt in
    SequentialAnimation {
        id: flip
        ParallelAnimation {
            NumberAnimation { target: sheet; property: "opacity"; to: 0; duration: Motion.quick }
            NumberAnimation { target: sheet; property: "dropY"; to: 6; duration: Motion.quick; easing.type: Easing.InQuad }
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
