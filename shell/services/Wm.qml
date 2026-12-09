pragma Singleton
import QtQuick
import Quickshell
import Quickshell.I3
import Quickshell.Io

// i3, as the shell needs it, over i3's own IPC socket: no i3-msg forks.
//
//   bindings   Every shell key is an i3 `nop riso <command>`. i3 reports the
//              binding it ran; the shell acts on it in-process, so a key
//              press costs no process at all.
//   title      The focused window's title for the bar. Terminals rewrite
//              theirs for every command; a brief `ls` should not flash
//              across the bar, so their titles must last 700ms, while a
//              directory (~/src) or a switch to another window shows at once.
//   autotile   Dwindle tiling: each focused window is split along its longer
//              edge, so the next window halves it instead of becoming a
//              sliver. Floating, full-screen, tabbed and stacked windows are
//              left alone (a window in a tabbed or stacked container is the
//              one with a title decoration: our tiles have none).
Singleton {
    id: root

    property string title: ""
    property string appClass: ""
    property string focusKey: ""
    property string pendingTitle: ""
    property var lastSplit: ({})
    // i3 always has a workspace: an empty model means no connection (yet).
    // (I3's `connected` signal can fire before this singleton listens.)
    readonly property bool connected: I3.workspaces.values.length > 0
    onConnectedChanged: if (connected) {
        refreshFocus()
        retab()
    }

    readonly property var terminals: [
        "kitty", "foot", "footclient", "alacritty", "xterm", "urxvt", "st",
        "wezterm", "gnome-terminal", "gnome-terminal-server", "konsole",
        "xfce4-terminal", "mate-terminal", "terminator", "tilix", "qterminal",
        "x-terminal-emulator"
    ]

    readonly property var focusedMonitor: I3.focusedMonitor
    readonly property var focusedWorkspace: I3.focusedWorkspace
    readonly property var focusedScreen: screenFor(I3.focusedMonitor ? I3.focusedMonitor.name : "")

    function screenFor(name) {
        const all = Quickshell.screens
        for (let i = 0; i < all.length; i++)
            if (all[i].name === name) return all[i]
        return all.length ? all[0] : null
    }

    // Workspaces on one output, in i3's number order (named ones last).
    function workspacesOn(output) {
        const list = I3.workspaces.values.filter(w =>
            !output || !w.monitor || w.monitor.name === output)
        return list.sort((a, b) => {
            const an = a.number >= 0 ? a.number : 1e6, bn = b.number >= 0 ? b.number : 1e6
            return an - bn || a.name.localeCompare(b.name)
        })
    }

    function dispatch(command) { I3.dispatch(command) }

    Component.onCompleted: retab()

    // ---- the bar's workspace tabs ----
    // Configured workspaces (~/.config/i3/workspaces: `set $wsN N:LABEL`)
    // always have a tab; live ones beyond them get one too. The list only
    // changes when a workspace comes or goes, so tabs keep their animations
    // across focus changes.
    property var slots: []              // [{ num, label }]
    property var vars: ({ riso: Paths.bin })    // the i3 config's $variables
    property var tabNums: []
    property var byNum: ({})            // num -> I3Workspace

    function labelFor(num) {
        const s = slots.find(x => x.num === num)
        if (s && s.label) return s.label
        const w = byNum[num]
        const n = w ? String(w.name) : ""
        return n.indexOf(":") >= 0 ? n.split(":").slice(1).join(":").toUpperCase() : ""
    }

    function retab() {
        const live = {}
        for (const w of I3.workspaces.values) if (w.number >= 0) live[w.number] = w
        const nums = slots.map(s => s.num)
        for (const k of Object.keys(live)) if (nums.indexOf(Number(k)) < 0) nums.push(Number(k))
        nums.sort((a, b) => a - b)
        byNum = live
        if (nums.join(",") !== tabNums.join(",")) tabNums = nums
    }

    property Connections spaces: Connections {
        target: I3.workspaces
        function onValuesChanged() { root.retab() }
    }

    property WatchedFile slotFile: WatchedFile {
        path: Paths.env("XDG_CONFIG_HOME", Paths.home + "/.config") + "/i3/workspaces"
        onUpdated: {
            const out = []
            const v = { riso: Paths.bin }
            for (const line of text.split("\n")) {
                const s = /^\s*set\s+\$(\w+)\s+(.+?)\s*$/.exec(line)
                if (s) v[s[1]] = s[2]
                const m = /^\s*set\s+\$ws\d+\s+(\d+)(?::(.*?))?\s*$/.exec(line)
                if (m) out.push({ num: Number(m[1]), label: (m[2] || "").trim().toUpperCase() })
            }
            root.vars = v
            root.slots = out
            root.retab()
        }
    }

    function step(delta) {
        I3.dispatch(delta > 0 ? "workspace next_on_output" : "workspace prev_on_output")
    }

    property I3IpcListener listener: I3IpcListener {
        subscriptions: ["window", "workspace", "binding", "shutdown"]
        onIpcEvent: event => root.handle(event.type, event.data)
    }

    property Connections i3: Connections {
        target: I3
        // again after an i3 restart
        function onConnected() {
            root.refreshFocus()
            root.retab()
        }
    }

    function handle(type, data) {
        let d
        try { d = JSON.parse(data) } catch (e) { return }
        if (type === "binding") {
            if (d.change === "run" && d.binding && typeof d.binding.command === "string")
                binding(d.binding.command)
        } else if (type === "window") {
            windowEvent(d)
        } else if (type === "workspace") {
            workspaceEvent(d)
        }
    }

    // i3 hands over the binding's whole command line.
    function binding(command) {
        for (const part of command.split(/[;,]/)) {
            const m = /^\s*nop\s+riso\s+(.+?)\s*$/.exec(part)
            if (m) Riso.command(m[1])
        }
    }

    function classOf(c) {
        const p = c.window_properties || {}
        return String(p["class"] || p.instance || "")
    }

    function windowEvent(d) {
        const c = d.container
        if (!c) return
        const key = String(c.id)
        if (c.name === "riso-stage") return     // the shell's own panel window
        switch (d.change) {
        case "focus":
            if (Riso.panel !== "") Riso.close()  // you went elsewhere: the panel goes
            setTitle(c.name, key, classOf(c), false)
            autotile(c)
            break
        case "title":
            if (key === focusKey) setTitle(c.name, key, classOf(c), false)
            break
        case "close":
            delete lastSplit[key]
            if (key === focusKey) clearTitle()
            break
        case "floating":
        case "fullscreen_mode":
            if (key === focusKey) autotile(c)
            break
        }
    }

    function workspaceEvent(d) {
        if (d.change !== "focus" || !d.current) return
        if (Riso.panel !== "") Riso.close()
        const leaf = focusedLeaf(d.current)
        if (leaf) setTitle(leaf.name, String(leaf.id), classOf(leaf), true)
        else clearTitle()
    }

    // Follow each container's focus stack down to the window that has focus.
    function focusedLeaf(con) {
        let n = con
        for (let depth = 0; n && depth < 64; depth++) {
            if (n.window) return n
            const kids = (n.nodes || []).concat(n.floating_nodes || [])
            if (!kids.length) return null
            const want = (n.focus || [])[0]
            n = kids.find(k => k.id === want) || kids[0]
        }
        return null
    }

    function clearTitle() {
        settle.stop()
        focusKey = ""
        title = ""
        appClass = ""
    }

    function setTitle(t, key, cls, force) {
        t = String(t || "").replace(/\s*\n\s*/g, " ")
        const switched = key !== focusKey
        focusKey = key
        appClass = cls
        settle.stop()
        const s = t.trim()
        const location = s === "~" || s === "/" || ((s.startsWith("~/") || s.startsWith("/")) && s.indexOf(" ") < 0)
        const terminal = terminals.indexOf(cls.toLowerCase()) >= 0
        if (force || switched || !terminal || location) {
            title = t
        } else {
            pendingTitle = t
            settle.restart()
        }
    }

    property Timer settle: Timer {
        interval: 700
        onTriggered: root.title = root.pendingTitle
    }

    function autotile(c) {
        if (!Settings.autotile || !c || !c.window) return
        if (String(c.floating).endsWith("_on") || c.fullscreen_mode) return
        if (c.deco_rect && c.deco_rect.height > 0) return       // tabbed or stacked
        const r = c.rect || {}
        if (!r.width || !r.height) return
        const want = r.height > r.width ? "v" : "h"
        const key = String(c.id)
        if (lastSplit[key] === want) return
        lastSplit[key] = want
        I3.dispatch("[con_id=" + c.id + "] split " + want)
    }

    // The title at start (or after an i3 restart): one tree read.
    function refreshFocus() { treeReader.running = true }

    property Process treeReader: Process {
        command: ["i3-msg", "-t", "get_tree"]
        stdout: StdioCollector {
            onStreamFinished: {
                let t
                try { t = JSON.parse(this.text) } catch (e) { return }
                const stack = [t]
                while (stack.length) {
                    const n = stack.pop()
                    if (n.focused && n.window && n.name !== "riso-stage") {
                        root.setTitle(n.name, String(n.id), root.classOf(n), true)
                        return
                    }
                    for (const k of (n.nodes || []).concat(n.floating_nodes || [])) stack.push(k)
                }
            }
        }
    }

    // Windows for the switcher, newest first per workspace.
    signal windowsRead(var list)
    function readWindows() { windowReader.running = true }

    property Process windowReader: Process {
        command: ["i3-msg", "-t", "get_tree"]
        stdout: StdioCollector {
            onStreamFinished: {
                let t
                try { t = JSON.parse(this.text) } catch (e) { root.windowsRead([]); return }
                const out = []
                const walk = (n, ws) => {
                    if (n.type === "workspace") ws = n.name
                    if (n.type === "dockarea") return
                    if (n.window && ws && !ws.startsWith("__") && n.name !== "riso-stage") {
                        out.push({ id: n.id, title: n.name || "", cls: root.classOf(n),
                                   workspace: ws, focused: !!n.focused, urgent: !!n.urgent })
                    }
                    for (const k of (n.nodes || []).concat(n.floating_nodes || [])) walk(k, ws)
                }
                walk(t, "")
                root.windowsRead(out)
            }
        }
    }
}
