pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// The notification server (org.freedesktop.Notifications) and what it shows.
//
//   - up to five balloons, newest nearest the bar; more wait their turn, but
//     a critical notice never waits
//   - 4s low, 6s normal, critical stays; a client's own timeout is honoured;
//     hovering a balloon stops its clock
//   - a replacement (same id) updates the balloon in place, and so does a
//     notice with the same app and stack tag (x-dunst-stack-tag): one
//     volume balloon, not ten
//   - quiet mode (DND) files normal notices straight into the history;
//     critical ones still show
//   - while the screen is locked (riso-lock pauses notices) nothing is drawn:
//     balloons would land above the lock, contents and all
//   - the last 40 notices are kept for the history panel and `restore`
Singleton {
    id: root

    property var shown: []              // Notice objects, newest first
    property var waiting: []
    property var history: []            // snapshots, newest first
    property int quiet: 0               // filed by quiet mode since history was last opened
    property bool paused: false
    readonly property int limit: 5
    readonly property int historyLimit: 40
    readonly property int count: shown.filter(n => !n.leaving).length
    readonly property int gap: 6

    property Component noticeType: Component { Notice {} }

    property NotificationServer server: NotificationServer {
        keepOnReload: false
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        actionsSupported: true
        imageSupported: true
        onNotification: n => root.arrive(n)
    }

    function start() { return server !== null }

    // ---- arriving ----

    function arrive(n) {
        n.tracked = true
        const h = n.hints || {}
        const tag = String(h["x-dunst-stack-tag"] || h["x-canonical-private-synchronous"] || "")
        if (tag) {
            const prev = shown.find(w => !w.leaving && w.tag === tag && w.app === String(n.appName || ""))
            if (prev) {
                const old = prev.notif
                adopt(prev, n)
                if (old && old !== n) old.dismiss()
                renew(prev)
                return
            }
        }
        const w = noticeType.createObject(root)
        adopt(w, n)
        route(w)
    }

    function adopt(w, n) {
        w.notif = n
        w.sync()
        w.timeout = timeoutFor(w)
        const resync = () => {
            if (w.notif !== n) return
            w.sync()
            w.timeout = timeoutFor(w)
            renew(w)
        }
        const later = () => Qt.callLater(resync)
        n.summaryChanged.connect(later)
        n.bodyChanged.connect(later)
        n.hintsChanged.connect(later)
        n.actionsChanged.connect(later)
        n.urgencyChanged.connect(later)
        n.closed.connect(reason => {
            if (w.notif !== n) return
            w.notif = null
            leave(w)
        })
    }

    // A replaced notice: its clock starts again and the balloon re-stamps.
    function renew(w) {
        w.remaining = w.timeout
        w.time = Date.now()
        w.generation++
    }

    function timeoutFor(w) {
        if (w.kind === "tty") return 9000
        if (w.urgency === 2 || w.resident) return 0
        const t = w.clientTimeout
        if (t === 0) return 0
        if (t > 0) {
            const ms = t < 100 ? t * 1000 : t          // seconds or milliseconds
            return Math.max(1500, Math.min(60000, ms))
        }
        // a notice that offers buttons stays long enough to use them
        if (w.buttons && w.buttons.length > 0) return 12000
        return w.urgency === 0 ? 4000 : 6000
    }

    function route(w) {
        if (Settings.dnd && w.urgency < 2 && w.kind === "notice") {
            file(w)
            quiet++
            const n = w.notif
            w.notif = null                  // its closed signal is ours, not the balloon's
            if (n) n.expire()
            w.destroy()
            return
        }
        if (paused || (count >= limit && w.urgency < 2)) {
            waiting = waiting.concat([w])
            return
        }
        show(w)
    }

    function show(w) {
        w.time = Date.now()
        w.remaining = w.timeout
        w.leaving = false
        shown = [w].concat(shown)
    }

    // ---- leaving ----

    function expire(w) {
        if (w.leaving) return
        if (w.notif) w.notif.expire()
        else leave(w)
    }

    function dismiss(w) {
        if (!w || w.leaving) return
        if (w.notif) w.notif.dismiss()
        else leave(w)
    }

    // Start the exit; the balloon calls reap() when it has played out.
    function leave(w) {
        if (w.leaving) return
        const queued = waiting.indexOf(w)
        if (queued >= 0) {
            waiting = waiting.filter(x => x !== w)
            file(w)
            w.destroy()
            return
        }
        w.leaving = true
        if (paused) reap(w)
    }

    function reap(w) {
        if (shown.indexOf(w) < 0) return
        shown = shown.filter(x => x !== w)
        if (!w.ephemeral) file(w)
        w.destroy()
        refill()
    }

    function refill() {
        while (!paused && waiting.length && count < limit) {
            const next = waiting[0]
            waiting = waiting.slice(1)
            show(next)
        }
    }

    function file(w) {
        if (w.kind !== "notice" || (!w.summary && !w.body)) return
        history = [w.snapshot()].concat(history).slice(0, historyLimit)
    }

    // ---- what the keys and the panels ask for ----

    function newest() { return shown.find(w => !w.leaving) || null }

    function dismissNewest() { dismiss(newest()) }

    function dismissAll() {
        for (const w of waiting.slice()) dismiss(w)
        for (const w of shown.slice()) dismiss(w)
    }

    // Run the newest notice's default action (else its first), or close it.
    function actNewest() {
        const w = newest()
        if (!w) return
        if (w.hasDefault) invoke(w, "default")
        else if (w.buttons.length) invoke(w, w.buttons[0].id)
        else dismiss(w)
    }

    function invoke(w, id) {
        const n = w.notif
        if (n) {
            for (const a of n.actions) {
                if (String(a.identifier) === id) {
                    a.invoke()
                    break
                }
            }
        }
        if (!w.resident) dismiss(w)
    }

    function restore(index) {
        const i = index === undefined ? 0 : index
        const s = history[i]
        if (!s) return
        history = history.filter((x, k) => k !== i)
        local(s.summary, s.body, s.urgency, s.app, s.image)
    }

    function forget(index) { history = history.filter((x, k) => k !== index) }
    function clearHistory() { history = [] }
    function seen() { quiet = 0 }

    // The shell's own notices: riso-ctl notice, and the shell itself.
    function local(summary, body, urgency, app, image) {
        const w = noticeType.createObject(root, {
            summary: String(summary || ""), body: String(body || ""),
            urgency: urgency === undefined ? 1 : urgency,
            app: String(app || "risograph"), image: String(image || "")
        })
        w.timeout = timeoutFor(w)
        route(w)
        return w
    }

    // The login sheet: the site's tty panel, typed out.
    function welcome(lines) {
        const w = noticeType.createObject(root, {
            kind: "tty", app: "tty1", summary: "WELCOME", lines: lines, urgency: 0
        })
        w.timeout = timeoutFor(w)
        route(w)
    }

    function setPaused(p) {
        if (paused === p) return
        paused = p
        if (!p) refill()
    }

    // ---- the clock: one timer for every balloon, only while one is timed ----

    property Timer ticker: Timer {
        interval: 250
        repeat: true
        running: !root.paused && root.shown.some(w => !w.leaving && w.timeout > 0 && !w.hovered)
        onTriggered: {
            for (const w of root.shown) {
                if (w.leaving || w.timeout <= 0 || w.hovered) continue
                w.remaining -= interval
                if (w.remaining <= 0) root.expire(w)
            }
        }
    }

    // ---- stacking: each balloon sits below the newer ones ----

    function offsetOf(w) {
        let y = 0
        for (const x of shown) {
            if (x === w) return y
            y += x.height + gap
        }
        return y
    }
}
