import QtQuick
import Quickshell.I3
import qs.services
import qs.ink

// The workspace tabs, as the site's section tags: "01 TERM".
//
// The focused tab wears the yellow plate, printed out of register: when focus
// moves, the yellow springs to the new tab and the cyan under-plate follows a
// beat behind, so for a moment the two inks part and then settle. An urgent
// tab turns red and shakes now and then until you look at it. Idle tabs are
// flat; hover tints them, as the site's navigation does.
Item {
    id: root

    property Item focusedTab: null

    implicitWidth: row.implicitWidth + 3
    implicitHeight: 24

    Plate {
        anchors.fill: parent
        tx: root.focusedTab ? root.focusedTab.x : 0
        ty: 0
        tw: root.focusedTab ? root.focusedTab.width : 0
        th: 22
        fill: Theme.hilite
        ghost: Theme.accent
        edge: Theme.line
        register: 2
    }

    Row {
        id: row
        spacing: 4

        Repeater {
            model: Wm.tabNums

            delegate: Item {
                id: tab

                required property int modelData
                readonly property int num: modelData
                readonly property var ws: Wm.byNum[num] || null
                readonly property bool live: ws !== null
                readonly property bool focused: live && ws.focused
                readonly property bool urgent: live && ws.urgent && !focused
                readonly property bool shownElsewhere: live && ws.active && !focused
                readonly property string label: {
                    const l = Wm.labelFor(num)
                    return (num < 10 ? "0" + num : String(num)) + (l ? " " + l : "")
                }
                readonly property bool hovered: mouse.containsMouse

                width: text.implicitWidth + 20
                height: 22

                onFocusedChanged: if (focused) root.focusedTab = tab
                Component.onCompleted: if (focused) root.focusedTab = tab
                Component.onDestruction: if (root.focusedTab === tab) root.focusedTab = null

                // urgent: a red stamp with its plate shadow, and a shake
                Rectangle {
                    visible: tab.urgent
                    x: 2; y: 2
                    width: parent.width; height: parent.height
                    radius: 3
                    color: Theme.shadow
                }
                Rectangle {
                    id: fill
                    anchors.fill: parent
                    radius: 3
                    color: tab.urgent ? Theme.alert
                         : tab.focused ? "transparent"
                         : tab.hovered ? Theme.surfaceAlt : "transparent"
                    border.width: tab.urgent || tab.shownElsewhere ? 2 : 0
                    border.color: Theme.line
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                }

                Text {
                    id: text
                    anchors.centerIn: parent
                    text: tab.label
                    color: tab.urgent ? Theme.onAlert
                         : tab.focused ? Theme.onHilite
                         : tab.live ? Theme.fg : Theme.fgDim
                    font.family: Theme.mono
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    font.letterSpacing: 0.6
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                }

                transform: Rotation {
                    id: shake
                    origin.x: tab.width / 2
                    origin.y: tab.height / 2
                }

                SequentialAnimation {
                    id: shakeAnim
                    loops: 2
                    NumberAnimation { target: shake; property: "angle"; to: -4; duration: 60 }
                    NumberAnimation { target: shake; property: "angle"; to: 4; duration: 120 }
                    NumberAnimation { target: shake; property: "angle"; to: 0; duration: 60 }
                }

                Timer {
                    interval: 4000
                    repeat: true
                    triggeredOnStart: true
                    running: tab.urgent && Motion.enabled
                    onTriggered: shakeAnim.restart()
                    onRunningChanged: if (!running) shake.angle = 0
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: I3.dispatch("workspace number " + tab.num)
                    onWheel: w => Wm.step(w.angleDelta.y < 0 ? 1 : -1)
                }
            }
        }
    }
}
