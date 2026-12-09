pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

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

    readonly property bool active: ip !== ""
    readonly property string title: name || ip
    readonly property string levelLabel: level.toUpperCase()
    readonly property string platformName: Theme.platformName(platform)

    // Time on the box, to the minute (the bar and the desk card), and the
    // moments the flags fell.
    readonly property real elapsed: active && started > 0 ? Math.max(0, Time.epoch - started) : 0
    readonly property string clock: duration(elapsed)
    readonly property string userTime: ownUser > 0 && started > 0 ? duration(ownUser - started) : ""
    readonly property string rootTime: ownRoot > 0 && started > 0 ? duration(ownRoot - started) : ""

    function duration(seconds: real): string {
        const m = Math.floor(Math.max(0, seconds) / 60);
        if (m < 60) return m + "m";
        return Math.floor(m / 60) + "h " + String(m % 60).padStart(2, "0") + "m";
    }
    // The same for capitals (buttons, stamps): "11 MIN" cannot be read as
    // eleven million the way "11M" can.
    function spoken(seconds: real): string {
        const m = Math.floor(Math.max(0, seconds) / 60);
        if (m < 60) return m + " min";
        return Math.floor(m / 60) + " h " + String(m % 60).padStart(2, "0") + " min";
    }

    // riso target … with the CLI's checks; errors come back to the caller.
    function run(args: var): void {
        Quickshell.execDetached([Paths.riso, "target"].concat(args));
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

    FileView {
        id: file
        path: Paths.state + "/target"
        watchChanges: true
        printErrors: false
        blockLoading: true
        onFileChanged: reload()
        onLoaded: root.parse(text())
        onLoadFailed: root.parse("")
    }

    Component.onCompleted: parse(file.text())
}
