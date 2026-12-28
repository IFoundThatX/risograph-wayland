pragma Singleton

import QtQuick
import Quickshell
import Quickshell.I3

// Shell-wide UI state: the open panel and what is said on the screen.
Singleton {
    id: root

    // launcher, target, power, looks, keys, or "" for none
    property string panel: ""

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

    // ── Messages ──────────────────────────────────────────────────────────
    // What riso has to say, for a moment: on a card at the bottom of the
    // screen, or, while a panel is open, at the end of that one's title bar.
    // The two never cover each other: a panel that opens or closes ends the
    // message there is, and a card waits until the panel has faded. A notice
    // that comes with a panel open is told there too, for as long as it takes
    // to read one; its card comes when the panel has closed.
    readonly property Said said: Said {}
    readonly property bool saying: hush.running
    readonly property bool covered: panel !== "" || fading.running
    readonly property bool carded: saying && !covered
    readonly property Said aside: saying && panel !== "" ? said : null

    // A flag fell: a stamp of its own.
    signal owned(string what, string took)

    function say(kind: string, label: string, value: string): void {
        if (kind === "owned") {
            owned(label, value);
            return;
        }
        // The looks panel shows what it changes itself.
        if (panel === "looks" && (kind === "theme" || kind === "toggle")) return;
        Object.assign(said, { kind: kind, label: label, value: value });
        hush.restart();
    }
    onPanelChanged: {
        hush.stop();
        if (panel === "") fading.restart();
    }
    Timer {
        id: hush
        interval: root.said.kind === "notice" ? 4000 : 1600
    }
    Timer {
        id: fading
        interval: Theme.fast
    }
}
