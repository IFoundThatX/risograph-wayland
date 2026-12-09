import QtQuick
import qs.services

// A stamp: the site's .stamp. 2px ink border, 3px corners, bold uppercase
// mono, and a hard zero-blur shadow `elev` px down and right.
//
// Interactive stamps follow the site's physics: hover lifts the face by half
// its shadow (so the shadow reads deeper), a press sinks it flat onto the
// paper, both on the 150ms ease-out. thunk() is a fresh impression: the stamp
// comes down hard, slightly turned, and settles.
Item {
    id: root

    property string text: ""
    property string icon: ""
    property color fill: Theme.surface
    property color ink: Theme.fg
    property color edge: Theme.line
    property color shadowColor: Theme.shadow
    property int elev: 2
    property bool interactive: false
    property bool flat: false
    property bool rolling: false
    property int fontSize: 11
    property string family: Theme.mono
    property real tracking: 0.6
    property int padding: 8
    property int faceHeight: 24
    readonly property bool hovered: mouse.containsMouse
    readonly property bool pressed: mouse.pressed
    readonly property Item face: face

    signal clicked(int button)
    signal scrolled(int delta)

    implicitWidth: content.implicitWidth + padding * 2 + (flat ? 0 : elev)
    implicitHeight: faceHeight + (flat ? 0 : elev)

    readonly property real offset: !interactive || flat ? 0
        : pressed ? elev * 0.75 : hovered ? -elev / 2 : 0

    transform: [
        Scale {
            id: thunkScale
            origin.x: root.width / 2
            origin.y: root.height / 2
        },
        Rotation {
            id: thunkTurn
            origin.x: root.width / 2
            origin.y: root.height / 2
        }
    ]

    Rectangle {
        visible: !root.flat && root.elev > 0
        x: root.elev
        y: root.elev
        width: face.width
        height: face.height
        radius: 3
        color: root.shadowColor
    }

    Rectangle {
        id: face
        x: root.offset
        y: root.offset
        width: root.width - (root.flat ? 0 : root.elev)
        height: root.height - (root.flat ? 0 : root.elev)
        radius: 3
        color: root.flat ? "transparent" : root.fill
        border.width: root.flat ? 0 : 2
        border.color: root.edge

        Behavior on x {
            NumberAnimation {
                duration: root.pressed ? Motion.quick : Motion.fast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.out
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: root.pressed ? Motion.quick : Motion.fast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.out
            }
        }

        Row {
            id: content
            anchors.centerIn: parent
            spacing: 5

            Icon {
                visible: root.icon !== ""
                name: root.icon
                color: root.ink
                size: root.fontSize + 3
                anchors.verticalCenter: parent.verticalCenter
            }

            // a rolling stamp turns only the characters that change (clock)
            Ticker {
                visible: root.rolling && root.text !== ""
                text: root.rolling ? root.text : ""
                color: root.ink
                family: root.family
                pixelSize: root.fontSize
                tracking: root.tracking
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                visible: !root.rolling && root.text !== ""
                text: root.text
                color: root.ink
                font.family: root.family
                font.pixelSize: root.fontSize
                font.weight: Font.Bold
                font.letterSpacing: root.tracking
                font.capitalization: Font.AllUppercase
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: root.interactive
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: m => root.clicked(m.button)
        onWheel: w => root.scrolled(w.angleDelta.y)
    }

    function thunk() { thunkAnim.restart() }

    ParallelAnimation {
        id: thunkAnim
        NumberAnimation {
            target: thunkScale; properties: "xScale,yScale"
            from: 1.3; to: 1; duration: Motion.pop
            easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve
        }
        NumberAnimation {
            target: thunkTurn; property: "angle"
            from: -7; to: 0; duration: Motion.pop
            easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve
        }
    }
}
