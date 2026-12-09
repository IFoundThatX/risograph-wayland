pragma Singleton

import QtQuick
import Quickshell
import Quickshell.I3

// Shell-wide UI state: the open panel and the on-screen messages.
Singleton {
    id: root

    // launcher, target, power, looks, keys, or "" for none
    property string panel: ""
    // Text handed to the launcher when it opens (`riso` actions, `>` runs).
    property string launcherSeed: ""

    readonly property var panels: ["launcher", "target", "power", "looks", "keys"]

    // The screen with sway's focus: panels, cards and messages go there.
    readonly property var focusedScreen: {
        const name = I3.focusedMonitor ? I3.focusedMonitor.name : "";
        const list = Quickshell.screens;
        for (let i = 0; i < list.length; i++)
            if (list[i].name === name) return list[i];
        return list.length > 0 ? list[0] : null;
    }

    function toggle(name: string): void {
        if (panels.indexOf(name) < 0) return;
        panel = panel === name ? "" : name;
    }
    function open(name: string): void {
        if (panels.indexOf(name) >= 0) panel = name;
    }
    function close(): void {
        panel = "";
    }

    // kind: volume brightness mic theme copied toggle target owned
    signal osd(string kind, string label, string value)
}
