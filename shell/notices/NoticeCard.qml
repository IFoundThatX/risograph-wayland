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

    // The panels' pad, from the inside of the border; under the message, the
    // dashes in the middle of what they add. Whole pixels tall, so the cards
    // under it keep the gutter to the pixel.
    readonly property int inset: Theme.border + Theme.pad

    height: Math.ceil(body.y + body.height + (timed ? 2 * Theme.gutter + foot.height + Theme.border : inset))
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
    readonly property bool timed: life > 0 && Theme.motion
    property int gone: 0
    Timer {
        interval: Math.max(1, Math.round(root.life / foot.count))
        running: root.life > 0 && !hover.hovered
        repeat: true
        onRunningChanged: root.gone = 0
        onTriggered: if (++root.gone >= foot.count) root.n.expire()
    }
    Connections {
        target: root.n
        function onSummaryChanged() { root.gone = 0; }
        function onBodyChanged() { root.gone = 0; }
    }

    HoverHandler { id: hover }

    // ── The strip ─────────────────────────────────────────────────────────
    Head {
        id: head
        height: from.cap + 2 * Theme.apart + Theme.border
        color: root.strip
        clip: true

        Halftone {
            anchors.fill: parent
            dot: Theme.alpha(Theme.line, 0.22)
            pitch: 9
            dotRadius: 1.3
        }
        Icon {
            id: glyph
            beside: true
            x: Theme.pad
            anchors.verticalCenter: from.verticalCenter
            name: root.critical ? "triangle-alert" : "bell"
            color: root.stripInk
        }
        Meta {
            id: from
            y: Theme.apart
            anchors.left: glyph.right
            anchors.leftMargin: Theme.near
            anchors.right: time.left
            anchors.rightMargin: Theme.apart
            text: root.n.appName || "Notice"
            color: root.stripInk
        }
        Meta {
            id: time
            anchors.right: close.left
            anchors.rightMargin: Theme.near
            anchors.verticalCenter: from.verticalCenter
            text: root.when
            color: root.stripInk
            opacity: 0.75
        }
        MouseArea {
            id: close
            // The X's box ends where the message does.
            anchors.right: parent.right
            anchors.rightMargin: Theme.pad - (width - cross.width) / 2
            anchors.verticalCenter: from.verticalCenter
            width: 25
            height: 25
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.n.dismiss()
            Icon {
                id: cross
                anchors.centerIn: parent
                name: "x"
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
        readonly property bool pictured: root.picture !== "" && img.status !== Image.Error
        readonly property bool asks: root.buttons.length > 0
        readonly property real told: Math.max(words.height, pictured ? pic.height : 0)
        height: told + (asks ? Theme.gutter + actions.height : 0)

        Raised {
            id: pic
            visible: body.pictured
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
            // Beside a picture taller than they are, in the middle of it.
            x: body.pictured ? pic.width + Theme.gutter : 0
            y: Math.round((body.told - height) / 2)
            width: parent.width - x
            spacing: Theme.apart

            // Either may be all there is: an empty line would push the other
            // out of the middle.
            Label {
                width: parent.width
                visible: text.trim() !== ""
                text: root.n.summary
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                size: Theme.sizeTitle
                font.family: Theme.display
                font.weight: Font.DemiBold
            }
            Label {
                width: parent.width
                visible: text.trim() !== ""
                // Plain text, as the server tells apps it takes: shown as
                // sent, tags and all (a payload in a body is not cut), never
                // run.
                text: root.n.body
                color: Theme.mutedFg
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight
                lineHeight: 1.2
                font.weight: Font.Normal
            }
        }

        Flow {
            id: actions
            visible: body.asks
            anchors.bottom: parent.bottom
            width: parent.width
            spacing: Theme.apart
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

    // Along the foot: the panels' dashed rule. A critical notice stays until
    // it is dismissed, and has none.
    Dashes {
        id: foot
        visible: root.timed
        x: root.inset
        y: body.y + body.height + Theme.gutter
        width: body.width
        lit: count - root.gone
        ink: root.low ? Theme.mutedFg : root.strip
        spent: Theme.alpha(Theme.line, 0.35)
    }

    // A click on the message: the app's default action, or away with it.
    TapHandler {
        onTapped: {
            if (root.defaultAction) root.defaultAction.invoke();
            else root.n.dismiss();
        }
    }
}
