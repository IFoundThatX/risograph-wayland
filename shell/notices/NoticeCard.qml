import QtQuick
import Quickshell
import qs.services
import qs.ink
import "markup.js" as Markup

// One notice, printed as the site's caption box: a raised card with a 6px
// strip down its left edge in the notice's ink (cyan, as the site's toast;
// red when critical; the rule's grey when low).
//
// Hover lifts it (and stops its clock); a click runs its default action, or
// closes it; right-click closes it. Critical notices come with a starburst.
Item {
    id: root

    required property var notice
    property bool hovered: mouse.containsMouse || closeMouse.containsMouse
    property double now: Date.now()
    property bool roomy: true           // there is room outside the card (composited)

    readonly property bool critical: notice.urgency === 2
    readonly property color strip: critical ? Theme.alert : notice.urgency === 0 ? Theme.line : Theme.accent
    readonly property string picture: {
        if (notice.image) return notice.image
        const icon = notice.appIcon
        if (!icon) return ""
        if (icon.startsWith("/")) return "file://" + icon
        if (icon.startsWith("file://") || icon.startsWith("image://")) return icon
        return Quickshell.iconPath(icon, true)
    }

    implicitWidth: 360
    implicitHeight: body.implicitHeight + card.rule * 2 + card.elev

    Card {
        id: card
        anchors.fill: parent
        elev: 4
        // hover physics, as the site's raised elements: the face rises half
        // its elevation off the shadow, which reads deeper
        lift: root.hovered ? -2 : 0
        strip: root.strip
        fill: Theme.surface
        Behavior on lift { NumberAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.out } }

        Item {
            id: body
            anchors.fill: parent
            implicitHeight: Math.max(column.implicitHeight, pic.visible ? pic.height : 0) + 24

            Rectangle {
                id: pic
                visible: root.picture !== "" && img.status !== Image.Error
                x: 12
                y: 12
                width: 44
                height: 44
                radius: 4
                color: Theme.surfaceAlt
                border.width: 2
                border.color: Theme.line
                clip: true

                Image {
                    id: img
                    anchors.fill: parent
                    anchors.margins: 2
                    source: root.picture
                    sourceSize.width: 88
                    sourceSize.height: 88
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                }
            }

            Column {
                id: column
                x: pic.visible ? pic.x + pic.width + 12 : 12
                y: 10
                width: parent.width - x - 12
                spacing: 4

                // the slug: who sent it, and when
                Row {
                    width: parent.width
                    spacing: 6

                    Rectangle {
                        width: appText.implicitWidth + 10
                        height: 16
                        radius: 3
                        color: root.critical ? Theme.alert : "transparent"
                        border.width: 1.5
                        border.color: root.critical ? Theme.line : Theme.fgDim
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            id: appText
                            anchors.centerIn: parent
                            text: (root.notice.app || "notice").toUpperCase().substring(0, 24)
                            color: root.critical ? Theme.onAlert : Theme.fgDim
                            font.family: Theme.mono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            font.letterSpacing: 0.8
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Markup.ago(root.notice.time, root.now)
                        color: Theme.fgDim
                        font.family: Theme.mono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        font.letterSpacing: 0.8
                    }
                }

                Text {
                    width: parent.width - 18
                    visible: text !== ""
                    text: root.notice.summary
                    color: Theme.fg
                    font.family: Theme.display
                    font.pixelSize: 15
                    font.weight: Font.Bold
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }

                Text {
                    width: parent.width
                    visible: text !== ""
                    text: Markup.clean(root.notice.body)
                    color: Theme.fgDim
                    font.family: Theme.body
                    font.pixelSize: 12
                    lineHeight: 1.15
                    wrapMode: Text.Wrap
                    maximumLineCount: 5
                    elide: Text.ElideRight
                    textFormat: Text.StyledText
                }

                // a progress value (the "value" hint): dots, as everywhere
                Meter {
                    visible: root.notice.value >= 0
                    value: root.notice.value / 100
                    count: 24
                    dot: 6
                    inkColor: root.strip
                }

                Flow {
                    visible: root.notice.buttons.length > 0
                    width: parent.width
                    spacing: 6
                    topPadding: 4

                    Repeater {
                        model: root.notice.buttons
                        delegate: Stamp {
                            required property var modelData
                            text: modelData.text.substring(0, 24)
                            interactive: true
                            fontSize: 10
                            faceHeight: 22
                            fill: Theme.surfaceAlt
                            onClicked: Notices.invoke(root.notice, modelData.id)
                        }
                    }
                }

                // the fuse: the time left, burning down a dot at a time
                Item {
                    visible: root.notice.timeout > 0
                    width: parent.width
                    height: 8
                    Fuse {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        progress: root.notice.timeout > 0 ? root.notice.remaining / root.notice.timeout : 1
                        color: root.strip
                        opacity: root.hovered ? 0.4 : 1
                    }
                }
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: root.notice.hasDefault ? Qt.PointingHandCursor : Qt.ArrowCursor
                z: -1
                onClicked: m => {
                    if (m.button === Qt.LeftButton && root.notice.hasDefault) Notices.invoke(root.notice, "default")
                    else Notices.dismiss(root.notice)
                }
            }

            // close
            Rectangle {
                x: parent.width - width - 8
                y: 8
                width: 20
                height: 20
                radius: 3
                color: closeMouse.containsMouse ? Theme.alert : "transparent"
                Behavior on color { ColorAnimation { duration: Motion.fast } }

                Icon {
                    anchors.centerIn: parent
                    name: "x"
                    size: 14
                    color: closeMouse.containsMouse ? Theme.onAlert : Theme.fgDim
                }

                MouseArea {
                    id: closeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Notices.dismiss(root.notice)
                }
            }
        }
    }

    // BAM: a critical notice arrives with a starburst on its corner
    Starburst {
        id: burst
        visible: root.critical && root.roomy
        x: -12
        y: -12
        width: 30
        height: 30
        spikes: 10
        fill: Theme.alert
        edge: Theme.line
        rule: 2

        Text {
            anchors.centerIn: parent
            text: "!"
            color: Theme.onAlert
            font.family: Theme.display
            font.pixelSize: 15
            font.weight: Font.Black
        }

        ParallelAnimation {
            running: root.critical && Motion.enabled
            NumberAnimation { target: burst; property: "scale"; from: 0; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 3 }
            NumberAnimation { target: burst; property: "rotation"; from: -40; to: -8; duration: 520; easing.type: Easing.OutCubic }
        }
    }
}
