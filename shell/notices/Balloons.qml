import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// The balloons: one overlay surface down the right edge of the output you
// are on, starting under the bar (it keeps out of the bar's reserved strip),
// holding every notice on screen. A balloon is an item in it, so the stack's
// slides and the pop-ins are animated inside one surface instead of moving
// windows; the model keeps each notice's item across changes to the list,
// so a balloon is only made when its notice arrives and only goes once its
// exit has played.
//
// Only the stack takes the pointer: the input region ends below the last
// balloon, and clicks anywhere else reach the windows underneath. It never
// takes the keyboard.
PanelWindow {
    id: surface

    screen: Wm.focusedScreen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "riso-notices"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Normal
    anchors {
        top: true
        right: true
        bottom: true
    }
    implicitWidth: 360 + 16 * 2
    color: "transparent"
    visible: Notices.shown.length > 0 && !Notices.paused

    readonly property real stackBottom: {
        let b = 0
        for (const n of Notices.shown) b = Math.max(b, 10 + Notices.offsetOf(n) + n.height + 16)
        return b
    }

    Item {
        id: hit
        width: parent.width
        height: Math.min(surface.stackBottom, surface.height)
    }
    mask: Region { item: hit }

    Repeater {
        model: ScriptModel { values: Notices.shown }
        BalloonItem {}
    }
}
