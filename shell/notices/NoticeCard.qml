import QtQuick
import Quickshell.Services.Notifications
import qs.services
import qs.ui

// A notification as the site's alert box: a coloured title strip with the
// halftone screen (cyan, red when critical, muted when low), the summary in
// the display face, the body, the actions as small buttons. It pops in,
// waits while the pointer is on it, and leaves on time: the dashes along its
// foot are the time it has left.
Raised {
    id: root

    required property var modelData
    readonly property var n: modelData
    readonly property bool critical: n.urgency === NotificationUrgency.Critical
    readonly property bool low: n.urgency === NotificationUrgency.Low
    readonly property color strip: critical ? Theme.red : (low ? Theme.muted : Theme.cyan)
    readonly property color stripInk: critical ? Theme.redInk : (low ? Theme.fg : Theme.stampInk)
    // When it came in: a card held back by Quiet shows up later.
    readonly property string when: Qt.formatTime(Notifs.arrival(n), "HH:mm")
    readonly property string picture: n.image || Paths.iconUrl(n.appIcon || "")
    readonly property var defaultAction: n.actions.find(a => a.identifier === "default") || null
    readonly property var buttons: n.actions.filter(a => a.identifier !== "default" && a.text)

    // The panels' pad, from the inside of the border. Whole pixels tall, so
    // the cards under it keep the gutter to the pixel.
    readonly property int inset: Theme.border + Theme.pad

    height: Math.ceil(body.y + body.height + inset)
    elev: Theme.elevMedium

    // Pop in: the site's pop-in keyframes.
    opacity: 0
    transform: Translate { id: slide; y: 10 }
    Component.onCompleted: enter.start()

    ParallelAnimation {
        id: enter
        NumberAnimation { target: root; property: "opacity"; to: 1; duration: Theme.pop / 2 }
        NumberAnimation { target: slide; property: "y"; to: 0; duration: Theme.pop; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.popCurve }
        NumberAnimation { target: root; property: "rotation"; from: Theme.motion ? -1 : 0; to: 0; duration: Theme.pop; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.popCurve }
    }

    // Its time, in as many steps as there are dashes. The pointer on it, or
    // the app writing the notice anew, gives it all of it again.
    readonly property int life: Notifs.lifetime(n)
    readonly property int steps: Math.max(1, Math.floor((width - 2 * inset + 6) / 10))
    property int gone: 0
    Timer {
        interval: Math.max(1, Math.round(root.life / root.steps))
        running: root.life > 0 && !hover.hovered
        repeat: true
        onRunningChanged: root.gone = 0
        onTriggered: if (++root.gone >= root.steps) root.n.expire()
    }
    Connections {
        target: root.n
        function onSummaryChanged() { root.gone = 0; }
        function onBodyChanged() { root.gone = 0; }
    }

    HoverHandler { id: hover }

    // ── The strip ─────────────────────────────────────────────────────────
    Rectangle {
        id: head
        x: Theme.border
        y: Theme.border
        width: parent.width - 2 * Theme.border
        height: 34
        color: root.strip
        topLeftRadius: Theme.radius - Theme.border
        topRightRadius: Theme.radius - Theme.border
        clip: true

        Halftone {
            anchors.fill: parent
            dot: Theme.alpha(Theme.line, 0.22)
            spacing: 9
            dotRadius: 1.3
        }
        Icon {
            id: glyph
            x: Theme.pad
            anchors.verticalCenter: parent.verticalCenter
            name: root.critical ? "triangle-alert" : "bell"
            size: 15
            color: root.stripInk
        }
        Meta {
            anchors.left: glyph.right
            anchors.leftMargin: 9
            anchors.right: time.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: root.n.appName || "Notice"
            color: root.stripInk
            size: 12
            tracking: 0.1
        }
        Meta {
            id: time
            anchors.right: close.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: root.when
            color: root.stripInk
            opacity: 0.75
            caps: false
            size: 11
            tracking: 0
        }
        MouseArea {
            id: close
            // The X's box ends where the message does.
            anchors.right: parent.right
            anchors.rightMargin: Theme.pad - (width - cross.width) / 2
            anchors.verticalCenter: parent.verticalCenter
            width: 24
            height: 24
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.n.dismiss()
            Icon {
                id: cross
                anchors.centerIn: parent
                name: "x"
                size: 15
                color: root.stripInk
                opacity: close.containsMouse ? 1 : 0.7
            }
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: Theme.border
            color: Theme.line
        }
    }

    // ── The message ───────────────────────────────────────────────────────
    Item {
        id: body
        x: root.inset
        y: head.y + head.height + Theme.pad
        width: parent.width - 2 * root.inset
        height: Math.max(words.height, pic.visible ? pic.height : 0) + (actions.visible ? actions.height + 12 : 0)

        Raised {
            id: pic
            visible: root.picture !== "" && img.status !== Image.Error
            width: 44
            height: 44
            elev: Theme.elevSmall
            radius: Theme.radiusTile
            fill: Theme.muted
            clipFace: true
            Image {
                id: img
                anchors.fill: parent
                anchors.margins: Theme.border
                source: root.picture
                sourceSize: Qt.size(88, 88)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }

        Column {
            id: words
            x: pic.visible ? pic.width + 14 : 0
            width: parent.width - x
            spacing: 4

            Text {
                width: parent.width
                text: root.n.summary
                textFormat: Text.PlainText    // as the body: shown as sent
                color: Theme.fg
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                font.family: Theme.display
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }
            Text {
                width: parent.width
                visible: text !== ""
                // Plain text, as the server tells apps it takes: shown as
                // sent, tags and all (a payload in a body is not cut), never
                // run.
                text: root.n.body
                textFormat: Text.PlainText
                color: Theme.mutedFg
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight
                lineHeight: 1.15
                font.family: Theme.sans
                font.pixelSize: 13
            }
        }

        Flow {
            id: actions
            visible: root.buttons.length > 0
            anchors.bottom: parent.bottom
            width: parent.width
            spacing: 8
            Repeater {
                model: root.buttons
                Btn {
                    required property var modelData
                    small: true
                    text: modelData.text
                    onClicked: modelData.invoke()
                }
            }
        }
    }

    // Along the foot, in the pad under the message: the panels' dashed rule.
    // A critical notice stays until it is dismissed, and has none.
    Row {
        visible: root.life > 0 && Theme.motion
        x: root.inset
        y: root.height - Theme.border - (Theme.pad + height) / 2
        spacing: 6
        Repeater {
            model: root.steps
            Rectangle {
                required property int index
                width: 4
                height: 2
                color: index < root.steps - root.gone ? (root.low ? Theme.mutedFg : root.strip) : Theme.alpha(Theme.line, 0.35)
            }
        }
    }

    // A click on the message: the app's default action, or away with it.
    TapHandler {
        onTapped: {
            if (root.defaultAction) root.defaultAction.invoke();
            else root.n.dismiss();
        }
    }
}
