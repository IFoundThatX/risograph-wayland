pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The shell's switchboard. Every command arrives here, by one of two roads:
//
//   keys      sway `bindsym ... nop riso <command>`; Wm hears the binding on
//             sway's socket, so a key press forks nothing
//   scripts   `riso-ctl <command>`, which is `qs ipc call riso cmd "<command>"`
//
// and both speak the same words (riso-ctl --help lists them).
Singleton {
    id: root

    readonly property string version: "3.0"
    property bool started: false
    property bool quitting: false
    property bool barVisible: true
    property bool locked: false
    property double startedAt: Date.now()

    // The stage: which keyboard panel is up ("" for none), and its argument.
    property string panel: ""
    property string panelArg: ""
    readonly property var panels: [
        "launcher", "menu", "power", "clip", "selection", "theme", "wallpaper",
        "keys", "target", "toggles", "windows", "history", "capture"
    ]

    // The OSD: the volume level, or a switch stamped ON / OFF.
    signal osdShown(string kind, real value, bool muted, string label)

    readonly property var switchNames: ({
        MOTION: "MOTION", AUTOTILE: "DYNAMIC TILING", SHADOWS: "SHADOWS",
        DND: "QUIET MODE", CLIPBOARD: "CLIPBOARD HISTORY", IDLE_LOCK: "IDLE LOCK"
    })

    function start() {
        if (started) return
        started = true
        startedAt = Date.now()
        Net.start()
        Audio.start()
        Clip.start()
        Notices.start()
        Display.start()
        // a shell that died while the session was locked comes back locked
        // (the compositor kept the screen locked meanwhile)
        if (lockMark.text().trim() === "1") lock("")
        else if (Paths.env("RISO_WELCOME", "") === "1") welcomeDelay.start()
    }

    property Timer welcomeDelay: Timer { interval: 900; onTriggered: root.welcome() }

    // ---- commands ----

    function command(line) {
        const raw = String(line === undefined ? "" : line).trim()
        if (raw === "") return "error: empty command"
        // tab-separated when an argument may hold spaces (riso-ctl notice)
        const parts = raw.indexOf("\t") >= 0 ? raw.split("\t") : raw.split(/\s+/)
        const verb = parts[0].toLowerCase()
        const args = parts.slice(1)
        const rest = args.join(" ")

        switch (verb) {
        case "open": return open(args[0] || "", args.slice(1).join(" "))
        case "toggle": return toggle(args[0] || "", args.slice(1).join(" "))
        case "close": close(); return "ok"

        case "dismiss": Notices.dismissNewest(); return "ok"
        case "dismiss-all": Notices.dismissAll(); return "ok"
        case "act": Notices.actNewest(); return "ok"
        case "restore": Notices.restore(0); return "ok"
        case "clip-clear": Clip.clear(); return "ok"
        case "lock": lock(args[0] || ""); return "ok"
        case "bar": barVisible = rest === "on" ? true : rest === "off" ? false : !barVisible; return "ok"

        case "set": {
            const key = (args[0] || "").toUpperCase()
            if (!key || args.length < 2) return "error: usage: set <KEY> <value|toggle>"
            if (args[1] === "toggle" && Settings.switches.indexOf(key) >= 0) Settings.toggle(key)
            else Settings.set(key, args.slice(1).join(" "))
            return "ok"
        }
        case "reload": return reload(args[0] || "all")
        case "notice": {
            if (!args[0]) return "error: usage: notice <title> [body] [low|normal|critical]"
            Notices.local(args[0], args[1] || "", urgency(args[2]), "risograph")
            return "ok"
        }
        case "osd": {
            const v = Number(args[1])
            osd(args[0] || "volume", isNaN(v) ? 0 : v, args[2] === "muted", args.slice(3).join(" "))
            return "ok"
        }
        case "welcome": welcome(); return "ok"
        case "status": return status()
        case "quit": quit(false); return "ok"
        case "restart": quit(true); return "ok"
        case "ping": return "pong"
        }
        // a bare panel name toggles that panel: `nop riso launcher`
        if (panels.indexOf(verb) >= 0) return toggle(verb, rest)
        return "error: unknown command: " + verb
    }

    function urgency(word) {
        switch (String(word || "").toLowerCase()) {
        case "low": case "0": return 0
        case "critical": case "2": return 2
        default: return 1
        }
    }

    // ---- the stage ----

    function open(name, arg) {
        if (panels.indexOf(name) < 0) return "error: unknown panel: " + name
        if (locked) return "error: the session is locked"
        panelArg = arg || ""
        panel = name
        return "ok"
    }

    function toggle(name, arg) {
        if (panel === name && (arg || "") === panelArg) {
            close()
            return "ok"
        }
        return open(name, arg)
    }

    function close() { panel = "" }

    // ---- the OSD ----

    function osd(kind, value, muted, label) {
        if (locked) return
        osdShown(kind, value, muted, label || "")
    }

    property Connections switches: Connections {
        target: Settings
        function onSwitched(key, isOn) {
            root.osd("switch", isOn ? 1 : 0, false, root.switchNames[key] || key)
        }
    }

    // ---- session ----

    // The lock screen (lock/Lock.qml) shows while `locked`; the compositor
    // keeps the session locked until the shell says otherwise, even if the
    // shell dies meanwhile: the mark brings a restarted shell back locked.
    // `lock suspend` suspends once the compositor has confirmed the lock, so
    // the machine always wakes up locked.
    property bool suspendWhenSecure: false

    function lock(then) {
        if (then === "suspend") suspendWhenSecure = true
        if (locked) return
        locked = true
        close()
        Notices.setPaused(true)
        lockMark.setText("1\n")
    }

    function lockSecured() {
        if (!suspendWhenSecure) return
        suspendWhenSecure = false
        run(["systemctl", "suspend"])
    }

    function unlocked() {
        locked = false
        suspendWhenSecure = false
        lockMark.setText("0\n")
        Notices.setPaused(false)
    }

    property FileView lockMark: FileView {
        path: Paths.run + "/locked"
        printErrors: false
        blockLoading: true
    }

    function reload(what) {
        switch (what) {
        case "theme":
            Theme.reload()
            break
        case "settings": Settings.reload(); break
        case "target": Target.reload(); break
        case "net": Net.refresh(); break
        case "all":
            Theme.reload()
            Settings.reload()
            Target.reload()
            Net.refresh()
            break
        case "shell":
            Quickshell.reload(false)
            break
        default:
            return "error: reload what? theme, settings, target, net, shell or all"
        }
        return "ok"
    }

    // riso-session runs the shell again when it exits with the restart mark.
    function quit(again) {
        quitting = true
        close()
        if (again) {
            restartMark.setText(String(Date.now()) + "\n")
            restartMark.waitForJob()
        }
        Qt.callLater(Qt.quit)
    }

    property FileView restartMark: FileView {
        path: Paths.run + "/shell.restart"
        printErrors: false
        preload: false
    }

    // ---- helpers for the rest of the shell ----

    // Every program the shell starts goes through spawn(), detached: it
    // outlives the shell. What riso-session set for the shell alone (the
    // software renderer, the Wayland platform, ...) is put back to the session's own
    // values, which it handed over as RISO_WAS_<name>: an app or a terminal
    // opened from a panel runs as if a key had started it, and so does
    // everything run in that terminal. Started without riso-session, there is
    // nothing to put back and programs get the shell's environment as it is.
    readonly property var childEnv: {
        const env = { RISO_WELCOME: null }
        for (const v of ["QT_QUICK_BACKEND", "QT_QPA_PLATFORM", "QT_SCALE_FACTOR",
                         "QS_ICON_THEME", "QS_DISABLE_CRASH_HANDLER"]) {
            const was = Quickshell.env("RISO_WAS_" + v)
            if (was === undefined || was === null) continue
            env[v] = String(was) !== "" ? String(was) : null   // null: unset
            env["RISO_WAS_" + v] = null
        }
        return env
    }

    function spawn(argv, cwd) {
        const context = { command: argv, environment: childEnv }
        if (cwd) context.workingDirectory = cwd
        Quickshell.execDetached(context)
    }

    // Run one of our own tools.
    function tool(name, args) { spawn([Paths.tool(name)].concat(args || [])) }

    function run(argv) { spawn(argv) }

    // Run it once the stage has gone (a screenshot must not catch it; a
    // window command must reach the window that had focus before).
    property var pending: []
    function runAfter(argv, ms) { later({ argv: argv }, ms) }
    function dispatchAfter(command, ms) { later({ i3: command }, ms) }
    function later(job, ms) {
        pending = pending.concat([job])
        laterTimer.interval = ms
        laterTimer.restart()
    }
    property Timer laterTimer: Timer {
        onTriggered: {
            const jobs = root.pending
            root.pending = []
            for (const j of jobs) {
                if (j.argv) root.spawn(j.argv)
                else if (j.i3) root.i3(j.i3)
            }
        }
    }

    // A sway command, as a binding would run it: our own `nop riso` words go
    // straight to the switchboard (sway reports bindings, not commands), and
    // the config's variables ($riso, $ws1...) are spelled out first.
    function i3(line) {
        let c = String(line)
        for (const k of Object.keys(Wm.vars)) c = c.split("$" + k).join(Wm.vars[k])
        const m = /^\s*nop\s+riso\s+(.+)$/.exec(c)
        if (m) root.command(m[1])
        else Wm.dispatch(c)
    }

    function launch(role) { tool("riso-launch", [role]) }

    // Put text on the clipboard, and say so (the bar's VPN and target stamps).
    function copy(text, label) {
        if (!text) return
        Clip.copy(text)
        osd("copy", 1, false, (label ? label + "  " : "") + text)
    }

    // ---- the login sheet ----

    property FileView hostname: FileView {
        path: "/etc/hostname"
        printErrors: false
    }

    function host() {
        const h = String(hostname.text() || "").trim()
        return h || "workstation"
    }

    function welcome() {
        const net = Net.vpnIp ? "VPN  " + Net.vpnIf + "  " + Net.vpnIp
                  : Net.lanIp ? "LAN  " + Net.lanIf + "  " + Net.lanIp
                  : "offline"
        const lines = [
            { text: host() + " login: " + Paths.user, tone: "prompt" },
            { text: Qt.formatDateTime(new Date(), "ddd d MMM yyyy  hh:mm") + "  on tty1", tone: "dim" },
            { text: Theme.name.toUpperCase(), tone: "accent" },
            { text: net, tone: Net.vpnIp ? "hilite" : "plain" }
        ]
        if (Target.active)
            lines.push({ text: "TARGET  " + Target.address + (Target.name ? "  " + Target.name : ""), tone: "alert" })
        lines.push({ text: "SUPER+SPACE apps   SUPER+ALT+SPACE menu", tone: "dim" })
        lines.push({ text: "SUPER+K every key   SUPER+ESC power", tone: "dim" })
        Notices.welcome(lines)
    }

    // ---- riso-ctl status ----

    function status() {
        const n = Notices
        const up = Math.round((Date.now() - startedAt) / 1000)
        const rows = [
            ["version", version + " (Wayland: Quickshell on sway)"],
            ["uptime", Math.floor(up / 3600) + "h" + Math.floor(up % 3600 / 60) + "m" + (up % 60) + "s"],
            ["theme", Theme.theme],
            ["renderer", Paths.env("QT_QUICK_BACKEND", "") || "default"],
            ["bar", barVisible ? "on" : "off"],
            ["sway", Wm.connected ? "connected" : "waiting"],
            ["windows_drawn", Wm.views.length],
            ["focus", Wm.title ? Wm.appClass + " | " + Wm.title : "-"],
            ["panel", panel || "-"],
            ["locked", locked ? "yes" : "no"],
            ["notices_shown", n.count],
            ["notices_waiting", n.waiting.length],
            ["notices_history", n.history.length],
            ["notices_quiet", n.quiet]
        ]
        for (const k of Object.keys(Settings.defaults).sort())
            rows.push(["set." + k.toLowerCase(), Settings.value(k)])
        rows.push(["clipboard_items", Clip.items.length])
        rows.push(["volume", Audio.available ? Math.round(Audio.volume * 100) + "%" + (Audio.muted ? " muted" : "") : "-"])
        rows.push(["vpn", Net.vpnIp ? Net.vpnIf + " " + Net.vpnIp : "-"])
        rows.push(["lan", Net.lanIp ? Net.lanIf + " " + Net.lanIp : "-"])
        rows.push(["target", Target.active ? Target.address + (Target.name ? " " + Target.name : "") : "-"])
        return rows.map(r => (r[0] + "                      ").substring(0, 22) + " " + r[1]).join("\n")
    }

    property IpcHandler ipc: IpcHandler {
        target: "riso"
        function cmd(line: string): string { return root.command(line) }
    }
}
