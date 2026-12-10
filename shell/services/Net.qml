pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// LHOST: the address a reverse shell calls back to. The VPN interface
// (tun, wg, tap, ppp) when one is up, else the one with the default route.
// `ip monitor` says when anything changes: no polling. The result also goes
// to $XDG_RUNTIME_DIR/risograph/lhost for the prompt, which exports LHOST.
Singleton {
    id: root

    property string lhost: ""
    property string iface: ""
    property bool vpn: false
    property var addresses: []      // [{ iface, ip }]

    readonly property bool online: lhost !== ""

    function parse(text: string): void {
        const parts = text.split("@@");
        const addrs = [];
        for (const line of (parts[0] || "").split("\n")) {
            // 3: tun0    inet 10.10.14.7/23 scope global tun0 ...
            const m = line.match(/^\d+:\s+(\S+)\s+inet\s+([0-9.]+)\//);
            if (m && m[1] !== "lo") addrs.push({ iface: m[1].replace(/@.*$/, ""), ip: m[2] });
        }
        const route = (parts[1] || "").match(/\bdev\s+(\S+)/);
        const vpnAddr = addrs.find(a => /^(tun|wg|tap|ppp)/.test(a.iface));
        const pick = vpnAddr || addrs.find(a => route && a.iface === route[1]) || null;

        addresses = addrs;
        vpn = !!vpnAddr;
        iface = pick ? pick.iface : "";
        const next = pick ? pick.ip : "";
        if (next !== lhost || !written) {
            lhost = next;
            store.setText(next ? "LHOST=" + next + "\nIFACE=" + iface + "\n" : "");
            written = true;
        }
    }
    property bool written: false

    function refresh(): void {
        if (probe.running) pending = true;
        else probe.running = true;
    }
    property bool pending: false

    Process {
        id: probe
        command: ["sh", "-c", "ip -o -4 addr show; echo @@; ip -4 route show default"]
        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
        onExited: if (root.pending) { root.pending = false; running = true; }
    }

    // Addresses come and go in bursts (a VPN brings up an interface, then a
    // route, then an address): one look after the burst settles.
    Timer {
        id: settle
        interval: 400
        onTriggered: root.refresh()
    }

    // ip monitor never exits by itself, and a shell that dies (sway ending
    // the session takes it down at once) leaves its children behind: setpriv
    // (util-linux) has it end with the shell.
    Process {
        id: monitor
        command: ["sh", "-c", "command -v setpriv >/dev/null && exec setpriv --pdeathsig TERM -- ip monitor address route; exec ip monitor address route"]
        running: false
        stdout: SplitParser {
            onRead: settle.restart()
        }
        onExited: retry.start()
    }
    Timer {
        id: retry
        interval: 10000
        onTriggered: monitor.running = true
    }

    FileView {
        id: store
        path: Paths.runtime + "/lhost"
        printErrors: false
        preload: false
    }

    Process {
        id: prepare
        command: ["mkdir", "-p", Paths.runtime]
        onExited: {
            root.refresh();
            monitor.running = true;
        }
    }

    Component.onCompleted: prepare.running = true
}
