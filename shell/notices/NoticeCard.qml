import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs.services
import qs.ui

// A notification as the site's alert box: a coloured title strip with the
// halftone screen (cyan, red when critical, muted when low), the summary in
// the display face, the body, the actions as small buttons. It pops in,
// waits while the pointer is on it, and leaves on time.
Raised {
    id: root

    required property var modelData
    readonly property var n: modelData
    readonly property bool critical: n.urgency === NotificationUrgency.Critical
    readonly property bool low: n.urgency === NotificationUrgency.Low
    readonly property color strip: critical ? Theme.red : (low ? Theme.muted : Theme.cyan)
    readonly property color stripInk: critical ? Theme.redInk : (low ? Theme.fg : Theme.stampInk)
    readonly property string when: Qt.formatTime(new Date(), "HH:mm")
    readonly property string picture: {
        if (n.image) return n.image;
        const icon = n.appIcon || "";
        if (icon.startsWith("/")) return "file://" + icon;
        if (icon.startsWith("file://")) return icon;
        return icon ? Quickshell.iconPath(icon, true) : "";
    }
    readonly property var defaultAction: n.actions.find(a => a.identifier === "default") || null
    readonly property var buttons: n.actions.filter(a => a.identifier !== "default" && a.text)

    width: 380
    height: body.y + body.height + 16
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

    Timer {
        interval: Notifs.lifetime(root.n)
        running: interval > 0 && !hover.hovered
        onTriggered: root.n.expire()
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
            dot: Qt.rgba(Theme.line.r, Theme.line.g, Theme.line.b, 0.22)
            spacing: 9
            dotRadius: 1.3
        }
        Icon {
            id: glyph
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            name: root.critical ? "triangle-alert" : "bell"
            size: 15
            color: root.stripInk
        }
        Text {
            anchors.left: glyph.right
            anchors.leftMargin: 9
            anchors.right: time.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: root.n.appName || "Notice"
            elide: Text.ElideRight
            color: root.stripInk
            font.family: Theme.mono
            font.pixelSize: 12
            font.weight: Font.Bold
            font.capitalization: Font.AllUppercase
            font.letterSpacing: 12 * 0.1
        }
        Text {
            id: time
            anchors.right: close.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: root.when
            color: root.stripInk
            opacity: 0.75
            font.family: Theme.mono
            font.pixelSize: 11
            font.weight: Font.Bold
        }
        MouseArea {
            id: close
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 24
            height: 24
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.n.dismiss()
            Icon {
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
        x: 16
        y: head.y + head.height + 14
        width: parent.width - 32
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
                // Plain text: markup in a body is shown, never run.
                text: root.n.body.replace(/<[^>]*>/g, "").replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&#39;/g, "'")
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

    // A click on the message: the app's default action, or away with it.
    TapHandler {
        onTapped: {
            if (root.defaultAction) root.defaultAction.invoke();
            else root.n.dismiss();
        }
    }
}
