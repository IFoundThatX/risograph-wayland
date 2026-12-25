pragma Singleton

import QtQuick
import Quickshell

// The box being worked on: ~/.local/state/risograph/target, written by
// `riso target` (the panel runs it too) and read live.
Singleton {
    id: root

    property string ip: ""
    property string name: ""
    property string platform: ""    // htb thm pg ctf
    property string level: ""       // easy medium hard insane
    property string caseDir: ""
    property real started: 0        // seconds since the epoch
    property real ownUser: 0
    property real ownRoot: 0

    // The box left last, which `riso target back` returns to: its name, or
    // its address when it had none, and its clock. After a timer reset it is
    // this same box, and only the clock tells them apart.
    property string before: ""
    property string beforeClock: ""
    readonly property string beforeText: before === "" ? ""
        : slug(before) === slug(title) ? "Back to " + beforeClock : "Back to " + before

    readonly property bool active: ip !== ""
    readonly property string title: name || ip
    // Set by address, not by a name such as box.htb: /etc/hosts needs one,
    // so `riso target hosts` refuses the rest.
    readonly property bool numeric: ip.indexOf(":") >= 0 || /^[0-9.]+$/.test(ip)
    readonly property string platformName: Theme.platformName(platform)

    // Time on the box, to the minute (the bar and the desk card), and the
    // moments the flags fell. Its minutes are its own, counted from the
    // start: the wall clock's turn up to a minute later, and the card would
    // give 2m on a box whose flag fell in 3m.
    property real now: 0
    readonly property real elapsed: active && started > 0 ? Math.max(0, now - started) : 0
    readonly property string clock: duration(elapsed)
    readonly property string userTime: ownUser > 0 && started > 0 ? duration(ownUser - started) : ""
    readonly property string rootTime: ownRoot > 0 && started > 0 ? duration(ownRoot - started) : ""

    // A name as its case folder is called, which is what riso tells boxes
    // apart by: Inkblot is inkblot.
    function slug(name: string): string {
        return name.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
    }

    function duration(seconds: real): string {
        const m = Math.floor(Math.max(0, seconds) / 60);
        if (m < 60) return m + "m";
        return Math.floor(m / 60) + "h " + String(m % 60).padStart(2, "0") + "m";
    }
    // The same for capitals (buttons, stamps): "11 MIN" cannot be read as
    // eleven million the way "11M" can, and the first minute is "under a
    // minute", never "0 min".
    function spoken(seconds: real): string {
        if (seconds < 60) return "under a minute";
        return duration(seconds).replace("h", " h").replace(/m$/, " min");
    }

    function parse(text: string): void {
        const v = {};
        for (const line of text.split("\n")) {
            const eq = line.indexOf("=");
            if (eq > 0) v[line.slice(0, eq)] = line.slice(eq + 1).trim();
        }
        ip = v.IP || "";
        name = v.NAME || "";
        platform = v.PLATFORM || "";
        level = v.LEVEL || "";
        caseDir = v.CASE || "";
        started = parseInt(v.STARTED) || 0;
        ownUser = parseInt(v.OWN_USER) || 0;
        ownRoot = parseInt(v.OWN_ROOT) || 0;
    }

    // Now, and again when the box's next minute is full (a little past it: a
    // timer may fire early). The wall clock's minute looks too, for a clock
    // that was set or a machine that slept.
    function look(): void {
        const ms = Date.now();
        now = Math.floor(ms / 1000);
        minute.interval = 60020 - Math.max(0, ms - started * 1000) % 60000;
        minute.restart();
    }
    onStartedChanged: look()

    Timer {
        id: minute
        onTriggered: if (root.started > 0) root.look()
    }
    Connections {
        target: Time
        function onNowChanged() {
            if (root.started > 0) root.look();
        }
    }

    StateFile {
        path: Paths.state + "/target"
        onRead: text => root.parse(text)
    }
    StateFile {
        path: Paths.state + "/boxes"
        onRead: text => {
            // When it was left, then what the target file had.
            const f = text.trim().split("\n").pop().split("|");
            root.beforeClock = f.length === 8 ? root.duration(f[0] - f[5]) : "";
            root.before = f.length === 8 ? f[2] || f[1] : "";
        }
    }
}
