import QtQuick
import Quickshell.Services.Notifications

// One notice on screen. It wraps the client's notification while that is
// alive (a replacement updates it in place) and keeps its own copy of what it
// showed, so a notice can still leave the screen, and enter the history,
// after the client's object is gone. The shell's own notices have no client.
QtObject {
    id: root

    property var notif: null
    property int nid: 0
    property string app: ""
    property string summary: ""
    property string body: ""
    property int urgency: 1             // 0 low, 1 normal, 2 critical
    property var actions: []            // [{ id, text }]
    property string image: ""
    property string appIcon: ""
    property real value: -1             // the "value" hint (0..100), -1 when absent
    property string tag: ""             // x-dunst-stack-tag
    property bool resident: false
    property bool ephemeral: false      // the client asked not to be kept (transient)
    property real clientTimeout: -1     // ms asked for by the client; -1 default, 0 never

    property string kind: "notice"      // "notice", or "tty" (the welcome sheet)
    property var lines: []              // tty: [{ text, tone }]
    property double time: Date.now()
    property int timeout: 6000          // ms on screen; 0 stays until dismissed
    property real remaining: timeout
    property bool hovered: false
    property bool leaving: false
    property int generation: 0          // bumps on replacement: the balloon re-stamps
    property real height: 0             // the balloon's, for stacking

    readonly property bool hasDefault: actions.some(a => a.id === "default")
    readonly property var buttons: actions.filter(a => a.id !== "default" && a.text !== "")

    function sync() {
        const n = root.notif
        if (!n) return
        nid = n.id
        app = String(n.appName || "")
        summary = String(n.summary || "")
        body = String(n.body || "")
        urgency = n.urgency === NotificationUrgency.Critical ? 2
                : n.urgency === NotificationUrgency.Low ? 0 : 1
        const acts = []
        for (const a of n.actions) acts.push({ id: String(a.identifier), text: String(a.text) })
        actions = acts
        image = String(n.image || "")
        appIcon = String(n.appIcon || "")
        resident = !!n.resident
        ephemeral = !!n.transient
        const h = n.hints || {}
        value = typeof h.value === "number" ? Math.max(0, Math.min(100, h.value)) : -1
        tag = String(h["x-dunst-stack-tag"] || h["x-canonical-private-synchronous"] || "")
        clientTimeout = typeof n.expireTimeout === "number" ? n.expireTimeout : -1
    }

    function snapshot() {
        return { app: app, summary: summary, body: body, urgency: urgency,
                 time: time, image: image, appIcon: appIcon }
    }
}
