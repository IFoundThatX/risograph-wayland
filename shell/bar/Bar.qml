import QtQuick
import Quickshell
import qs.services
import qs.ink

// The bar, one per output: a top layer surface reserving its 40px (the 3px
// ink rule included) from the windows.
//
//   left    the masthead (menu), the workspace tabs
//   centre  the focused window
//   right   quiet mode, the target, the network, the volume, the clock
//
// Stamps on the right come and go as their state does (a target set, a VPN
// up): the others slide aside and the newcomer is stamped down.
PanelWindow {
    id: bar

    required property var modelData
    screen: modelData

    anchors.top: true
    anchors.left: true
    anchors.right: true
    implicitHeight: 40
    color: Theme.surface
    visible: Riso.barVisible

    readonly property int rule: 3
    readonly property int content: implicitHeight - rule
    readonly property int gutter: 10

    Item {
        id: sheet
        width: parent.width
        height: bar.implicitHeight

        // the bar is pressed down onto the sheet when the shell starts
        y: 0
        NumberAnimation on y {
            id: intro
            from: -bar.implicitHeight
            to: 0
            duration: Motion.enabled ? 520 : 0
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.popCurve
        }

        Grain { anchors.fill: parent }

        Rectangle {
            y: bar.content
            width: parent.width
            height: bar.rule
            color: Theme.line
        }

        Logo {
            id: logo
            x: bar.gutter
            y: Math.round((bar.content - height) / 2)
        }

        Workspaces {
            id: spaces
            x: logo.x + logo.width + 18
            y: Math.round((bar.content - 22) / 2) - 1
        }

        Title {
            x: spaces.x + spaces.width + 12
            width: Math.max(0, right.x - x - 12)
            height: bar.content
        }

        Row {
            id: right
            x: parent.width - width - bar.gutter
            y: Math.round((bar.content - 24) / 2)
            layoutDirection: Qt.RightToLeft
            spacing: 8

            move: Transition {
                NumberAnimation { properties: "x"; duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard }
            }
            add: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "scale"; from: 1.35; to: 1; duration: Motion.pop; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve }
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.fast }
                }
            }

            // the clock: an inverted stamp; only the digits that change roll
            Stamp {
                id: clock
                rolling: true
                text: {
                    const d = clockSource.date
                    const t = Settings.clock12 ? Qt.formatDateTime(d, "h:mm AP") : Qt.formatDateTime(d, "hh:mm")
                    return Qt.formatDateTime(d, "ddd dd MMM").toUpperCase() + "  " + t
                }
                fill: Theme.fg
                ink: Theme.surface
                interactive: true
                onClicked: Riso.toggle("history", "")
            }

            Stamp {
                id: volume
                visible: Audio.available
                interactive: true
                rolling: true
                icon: Audio.icon
                text: Audio.muted ? "MUTE" : Math.round(Audio.volume * 100) + "%"
                fill: Audio.muted ? Theme.surface : Theme.surface
                ink: Audio.muted ? Theme.fgDim : Theme.fg
                onClicked: Audio.step("mute")
                onScrolled: d => Audio.step(d > 0 ? "up" : "down")
            }

            Stamp {
                id: net
                interactive: Net.vpnIp !== "" || Net.lanIp !== ""
                icon: Net.vpnIp ? "lock" : "network"
                text: Net.vpnIp ? "VPN " + Net.vpnIp : Net.lanIp ? "LAN " + Net.lanIp : "OFFLINE"
                fill: Net.vpnIp ? Theme.accent : Theme.surface
                ink: Net.vpnIp ? Theme.onAccent : Net.lanIp ? Theme.fg : Theme.fgDim
                onClicked: {
                    netSplat.burst()
                    Riso.copy(Net.vpnIp || Net.lanIp, Net.vpnIp ? "LHOST" : "LAN")
                }
                Splat { id: netSplat; x: net.width / 2; y: net.height / 2; color: Theme.hilite }

                property string up: Net.vpnIp
                onUpChanged: if (up !== "") thunk()
            }

            Stamp {
                id: target
                visible: Target.active
                interactive: true
                icon: "crosshair"
                text: Target.name ? "TGT " + Target.name.toUpperCase().substring(0, 14) + " " + Target.address
                                  : "TGT " + Target.address
                fill: Theme.alert
                ink: Theme.onAlert
                onClicked: b => {
                    if (b === Qt.RightButton) {
                        Riso.toggle("target", "")
                        return
                    }
                    targetSplat.burst()
                    Riso.copy(Target.address, "RHOST")
                }
                Splat { id: targetSplat; x: target.width / 2; y: target.height / 2; color: Theme.hilite }

                Connections {
                    target: Target
                    function onSerialChanged() { if (Target.active) target.thunk() }
                }
            }

            Stamp {
                id: quiet
                readonly property string label: Notices.paused
                    ? (Notices.waiting.length ? "HOLD " + Notices.waiting.length : "HOLD")
                    : Settings.dnd ? (Notices.quiet ? "DND " + Notices.quiet : "DND") : ""
                visible: label !== ""
                interactive: true
                flat: true
                icon: Notices.paused ? "pause" : "bell-off"
                text: label
                onClicked: b => b === Qt.RightButton ? Riso.toggle("history", "") : Settings.toggle("DND")

                property int filed: Notices.quiet
                onFiledChanged: if (filed > 0) thunk()
            }
        }
    }

    SystemClock {
        id: clockSource
        precision: SystemClock.Minutes
    }
}
