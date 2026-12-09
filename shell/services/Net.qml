pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The addresses the bar and the prompt show: a tunnel's (tun, tap, wg, ppp:
// the HTB/OpenVPN case) when one is up, else the LAN's.
//
// iproute2 reports address changes as they happen (ip monitor), so nothing
// polls: each change costs one `ip addr` read. The prompt finds the result in
// $XDG_RUNTIME_DIR/risograph/net, the same file the 2.0 shell kept.
Singleton {
    id: root

    property string vpnIf: ""
    property string vpnIp: ""
    property string lanIf: ""
    property string lanIp: ""
    property bool started: false

    readonly property var tunnel: /^(tun|tap|wg|ppp)/
    readonly property var virtual: /^(lo|docker|br-|veth|virbr|lxc|cni|flannel|tailscale)/

    function start() {
        if (started) return
        started = true
        refresh()
        watch()
    }

    // the monitor waits for the tool probe: it is tied to the shell's life
    function watch() {
        if (!Tools.ready || monitor.running || !Tools.has("ip")) return
        monitor.command = Tools.guard(["ip", "-o", "monitor", "address"])
        listen()
    }

    // a monitor that keeps dying is retried less and less often (5s, 10s,
    // ... up to five minutes); one that ran a while starts over at 5s
    property int failures: 0
    property double listeningSince: 0

    function listen() {
        listeningSince = Date.now()
        monitor.running = true
    }

    function retry() {
        if (Riso.quitting) return
        if (Date.now() - listeningSince > 30000) failures = 0
        revive.interval = Math.min(300000, 5000 * Math.pow(2, failures))
        failures = Math.min(failures + 1, 6)
        revive.start()
    }

    property Connections tools: Connections {
        target: Tools
        function onReadyChanged() { if (root.started) root.watch() }
    }

    function refresh() {
        if (reader.running) {
            again = true
            return
        }
        lines = []
        reader.running = true
    }

    property var lines: []
    property bool again: false

    property Process reader: Process {
        command: ["ip", "-o", "-4", "addr", "show"]
        stdout: SplitParser { onRead: line => root.lines.push(line) }
        onExited: {
            root.parse()
            if (root.again) {
                root.again = false
                root.refresh()
            }
        }
    }

    // `ip -o monitor address` prints a line for every address change.
    property Process monitor: Process {
        stdout: SplitParser { onRead: _ => settle.restart() }
        onExited: root.retry()
    }

    property Timer settle: Timer { interval: 200; onTriggered: root.refresh() }
    property Timer revive: Timer { interval: 5000; onTriggered: root.listen() }

    function parse() {
        let vi = "", vp = "", li = "", lp = ""
        for (const l of lines) {
            // 3: tun0    inet 10.10.14.2/23 scope global tun0\       valid_lft ...
            const m = /^\d+:\s+(\S+)\s+inet\s+([0-9.]+)\//.exec(l)
            if (!m) continue
            const name = m[1].replace(/@.*$/, "")
            const ip = m[2]
            if (ip.startsWith("127.")) continue
            if (tunnel.test(name)) {
                if (!vp) { vi = name; vp = ip }
            } else if (!virtual.test(name) && !lp) {
                li = name; lp = ip
            }
        }
        if (vi === vpnIf && vp === vpnIp && li === lanIf && lp === lanIp) return
        vpnIf = vi; vpnIp = vp; lanIf = li; lanIp = lp
        out.setText("RISO_VPN_IF='" + vi + "'\nRISO_VPN_IP='" + vp + "'\n"
                    + "RISO_LAN_IF='" + li + "'\nRISO_LAN_IP='" + lp + "'\n")
    }

    property FileView out: FileView {
        path: Paths.run + "/net"
        atomicWrites: true
        printErrors: false
        preload: false
    }
}
