pragma Singleton
import QtQuick
import Quickshell

// The site's motion, in one place. Durations drop to zero with MOTION=off
// (riso-ctl set MOTION off), which every animation in the shell reads, so
// "off" means no animation frames at all, not shorter ones.
//
// Curves are the site's CSS cubic-beziers, as Easing.BezierSpline points:
//   standard  cubic-bezier(.4,0,.2,1)     colours, plates, most transitions
//   out       ease-out                    hover lift, press sink (150ms)
//   pop       cubic-bezier(.34,1.56,.64,1) the pop-in of toasts and balloons
Singleton {
    readonly property bool enabled: Settings.motion

    readonly property int quick: enabled ? 90 : 0
    readonly property int fast: enabled ? 150 : 0
    readonly property int base: enabled ? 220 : 0
    readonly property int slow: enabled ? 420 : 0
    readonly property int pop: enabled ? 400 : 0
    readonly property int reveal: enabled ? 500 : 0
    readonly property int stagger: enabled ? 28 : 0

    readonly property var standard: [0.4, 0.0, 0.2, 1.0, 1.0, 1.0]
    readonly property var out: [0.0, 0.0, 0.58, 1.0, 1.0, 1.0]
    readonly property var popCurve: [0.34, 1.56, 0.64, 1.0, 1.0, 1.0]
}
