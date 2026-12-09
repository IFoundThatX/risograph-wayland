import QtQuick
import Quickshell
import qs.services
import qs.ink

// One row of a panel list. The row itself is transparent: the selection is
// the panel's yellow plate sliding underneath, and the row only changes its
// ink to sit on it.
//
//   { title, subtitle, icon | image | thumb, badge, badgeTone, keys, swatches,
//     hint, kind: "section" }
Item {
    id: row

    required property var modelData
    required property int index
    property var owner                  // the ListPanel
    readonly property var r: modelData
    readonly property bool section: r.kind === "section"
    readonly property bool current: ListView.isCurrentItem && !section
    readonly property color ink: current ? Theme.onHilite : Theme.fg
    readonly property color dim: current ? Theme.alpha(Theme.onHilite, 0.72) : Theme.fgDim

    width: ListView.view ? ListView.view.width : 400
    height: section ? 28 : (owner ? owner.rowHeight : 44)

    // the stagger on opening: each row rises 16px into place, 28ms apart
    property real reveal: 1
    opacity: reveal
    transform: Translate { y: (1 - row.reveal) * 16 }

    Component.onCompleted: {
        if (owner && owner.fresh && index < 14 && Motion.enabled) {
            reveal = 0
            revealAnim.start()
        }
    }

    SequentialAnimation {
        id: revealAnim
        PauseAnimation { duration: 40 + row.index * Motion.stagger }
        NumberAnimation { target: row; property: "reveal"; to: 1; duration: Motion.reveal; easing.type: Easing.OutCubic }
    }

    // ---- a section header: small caps and a dotted rule ----
    Item {
        visible: row.section
        anchors.fill: parent

        Text {
            id: sectionText
            x: 14
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            text: row.r.title || ""
            color: Theme.fgDim
            font.family: Theme.mono
            font.pixelSize: 9
            font.weight: Font.Bold
            font.letterSpacing: 1.6
        }

        Halftone {
            x: sectionText.x + sectionText.width + 10
            width: parent.width - x - 14
            height: 6
            anchors.verticalCenter: sectionText.verticalCenter
            role: "FG"
            strength: 0.35
            radius: 1
            step: 6
        }
    }

    // ---- an entry ----
    Item {
        visible: !row.section
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14

        // the tile: a thumbnail, an app icon, or a lucide glyph
        Rectangle {
            id: tile
            anchors.verticalCenter: parent.verticalCenter
            // a thumbnail fills the row's height at 16:9
            width: row.r.thumb ? Math.round(height * 16 / 9) : 28
            height: row.r.thumb ? row.height - 12 : 28
            radius: 4
            color: row.current ? Theme.surface : Theme.surfaceAlt
            border.width: 2
            border.color: Theme.line
            clip: true
            rotation: row.current ? -3 : 0
            Behavior on rotation { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.popCurve } }

            Image {
                visible: !!row.r.thumb
                anchors.fill: parent
                anchors.margins: 2
                source: row.r.thumb || ""
                sourceSize.width: tile.width * 2
                sourceSize.height: tile.height * 2
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }

            Image {
                id: appIcon
                visible: !row.r.thumb && !!row.r.image && status === Image.Ready
                anchors.centerIn: parent
                width: 20
                height: 20
                source: row.r.image || ""
                sourceSize.width: 40
                sourceSize.height: 40
                asynchronous: true
            }

            Icon {
                visible: !row.r.thumb && !appIcon.visible
                anchors.centerIn: parent
                name: row.r.icon || "circle-alert"
                size: 15
                color: row.r.iconTone === "alert" ? Theme.alert : Theme.fg
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            x: tile.width + 12
            width: parent.width - x - trail.width - 10
            spacing: 1

            Text {
                width: parent.width
                text: row.r.title || ""
                color: row.ink
                font.family: row.r.mono ? Theme.mono : Theme.display
                font.pixelSize: row.r.mono ? 12 : 14
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                textFormat: Text.PlainText
                maximumLineCount: 1
            }
            Text {
                visible: text !== ""
                width: parent.width
                text: row.r.subtitle || ""
                color: row.dim
                font.family: Theme.mono
                font.pixelSize: 10
                elide: Text.ElideRight
                textFormat: Text.PlainText
                maximumLineCount: 1
            }
        }

        // the trailing column: keys, swatches, a badge, a hint
        Row {
            id: trail
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Repeater {
                model: row.r.swatches || []
                delegate: Rectangle {
                    required property var modelData
                    width: 14
                    height: 14
                    radius: 3
                    color: modelData
                    border.width: 2
                    border.color: Theme.line
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Repeater {
                model: row.r.keys || []
                delegate: Keycap {
                    required property var modelData
                    text: modelData
                    lit: row.current
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Stamp {
                id: badge
                visible: !!row.r.badge
                anchors.verticalCenter: parent.verticalCenter
                text: row.r.badge || ""
                fontSize: 9
                faceHeight: 18
                padding: 6
                elev: 2
                readonly property string tone: row.r.badgeTone || ""
                fill: tone === "alert" ? Theme.alert : tone === "accent" ? Theme.accent
                    : tone === "ok" ? Theme.green : tone === "hilite" ? Theme.hilite : Theme.surfaceAlt
                ink: tone === "alert" ? Theme.onAlert : tone === "accent" ? Theme.onAccent
                    : tone === "ok" ? Theme.ink : tone === "hilite" ? Theme.onHilite : Theme.fg

                // a badge that changes is stamped again (ON / OFF, SURE?)
                property string said: text
                onSaidChanged: if (visible) thunk()
            }

            Keycap {
                visible: row.current && !!row.r.hint
                text: row.r.hint || ""
                lit: true
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: !row.section
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        // only a pointer that moves picks a row: a list scrolling under a
        // resting pointer must not steal the keyboard's selection
        onPositionChanged: m => {
            const g = mapToItem(null, m.x, m.y)
            if (row.owner && row.owner.pointerMoved(g.x, g.y) && row.ListView.view)
                row.ListView.view.currentIndex = row.index
        }
        onClicked: m => {
            if (!row.ListView.view) return
            row.ListView.view.currentIndex = row.index
            if (m.button === Qt.MiddleButton && row.owner.removable) row.owner.removed(row.r)
            else row.owner.activateCurrent(m.button === Qt.RightButton ? Qt.ShiftModifier : m.modifiers)
        }
    }
}
