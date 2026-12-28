pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// The notification daemon. Cards show for a while and then leave. There is
// room for four: the older ones wait, and come in when a card leaves (a
// button under the stack counts them). While Quiet (DND) is on only critical
// ones show, and the rest are held back (the bar counts those) until it ends.
Singleton {
    id: root

    property var popups: []          // Notification objects with a card, newest first
    property var next: []            // waiting for room, in the order they come in
    property var waiting: []         // held back while quiet, newest first
    readonly property int held: waiting.length
    readonly property int maxPopups: 4
    // By id: when each one came in, which its card shows, and since when it
    // has that card (ms).
    property var arrived: ({})
    property var shown: ({})

    // The cards on the screen. A panel has it for itself: they step aside for
    // one that opens, and pop in with all their time when it has closed.
    readonly property var cards: Ui.covered ? [] : popups
    Connections {
        target: Ui
        function onCoveredChanged() {
            if (!Ui.covered) root.popups.forEach(n => root.shown[n.id] = Date.now());
        }
    }

    Connections {
        target: Settings
        function onDndChanged() {
            if (!Settings.dnd) {
                const back = root.waiting;
                root.waiting = [];
                if (back.length > 0) root.show(back);
                return;
            }
            // Those that wait for room are held back too.
            root.waiting = root.newestFirst(root.next.filter(n => !root.critical(n)).concat(root.waiting));
            root.next = root.next.filter(n => root.critical(n));
        }
    }

    function critical(n: var): bool {
        return n.urgency === NotificationUrgency.Critical;
    }
    function arrival(n: var): var {
        return arrived[n.id] || new Date();
    }
    function newestFirst(list: var): var {
        return list.slice().sort((a, b) => arrival(b) - arrival(a));
    }

    // One closed. The first that waits takes the place of a card.
    function remove(n: var): void {
        delete arrived[n.id];
        delete shown[n.id];
        if (waiting.indexOf(n) >= 0) waiting = waiting.filter(w => w !== n);
        if (next.indexOf(n) >= 0) next = next.filter(w => w !== n);
        if (popups.indexOf(n) < 0) return;
        const left = popups.filter(p => p !== n);
        if (next.length > 0 && left.length < maxPopups) {
            left.push(next[0]);
            next = next.slice(1);
        }
        place(left);
    }
    function place(cards: var): void {
        // Nobody has seen one that has its card while a panel is open.
        const now = Ui.covered ? Infinity : Date.now();
        for (const n of cards) if (!(n.id in shown)) shown[n.id] = now;
        popups = newestFirst(cards);
    }

    // How long a card stays, in ms: what the app asked for (within reason),
    // else by urgency. Critical ones stay until dismissed.
    function lifetime(n: var): int {
        if (critical(n)) return 0;
        let t = n.expireTimeout;
        // The D-Bus value is in ms; a later Quickshell may hand seconds over.
        if (t > 0 && t < 100) t *= 1000;
        if (t > 0) return Math.max(2500, Math.min(t, 30000));
        return n.urgency === NotificationUrgency.Low ? 4000 : 6500;
    }

    // The card that makes way for newer ones: the oldest that is not
    // critical, else the oldest. The newest is never it.
    function leaving(list: var): int {
        let i = list.length - 1;
        while (i > 0 && critical(list[i])) i--;
        return i > 0 ? i : list.length - 1;
    }

    // Cards on screen, in the order they came in; past maxPopups, the ones
    // that make way wait.
    function show(fresh: var): void {
        const all = newestFirst(fresh.concat(popups.filter(p => fresh.indexOf(p) < 0)));
        const out = [];
        while (all.length > maxPopups) out.push(all.splice(leaving(all), 1)[0]);
        place(all);
        wait(out);
        if (Ui.panel !== "") tell(fresh);
    }

    // Who sent it and what it says, in the title bar of the panel that is open.
    function tell(fresh: var): void {
        const line = text => text.replace(/\s+/g, " ").trim(), n = fresh[0];
        if (fresh.length > 1) Ui.say("notice", "notices", String(fresh.length));
        else Ui.say("notice", line(n.appName || "Notice").slice(0, 24), line(n.summary) || line(n.body));
    }

    // The column runs off a short screen: one card makes way (Notices asks
    // again while it still does not fit).
    function makeRoom(): void {
        if (cards.length < 2) return;
        const out = cards[leaving(cards)];
        place(popups.filter(p => p !== out));
        wait([out]);
    }

    // The critical ones come in first, then the newest. Twenty of them take
    // half a minute; past that the oldest close, and so does one that has
    // been on screen for a moment: it was seen.
    function wait(out: var): void {
        if (out.length === 0) return;
        const seen = out.filter(n => !critical(n) && Date.now() - shown[n.id] > 2400);
        const all = newestFirst(out.filter(n => seen.indexOf(n) < 0).concat(next));
        const line = all.filter(n => critical(n)).concat(all.filter(n => !critical(n)));
        next = line.slice(0, 20);
        out.forEach(n => delete shown[n.id]);
        seen.concat(line.slice(20)).forEach(n => n.expire());
    }
    function skip(): void {
        next.slice().forEach(n => n.dismiss());
    }

    NotificationServer {
        id: server
        keepOnReload: false
        actionsSupported: true
        bodyMarkupSupported: false
        bodyHyperlinksSupported: false
        imageSupported: true
        persistenceSupported: false

        onNotification: n => {
            n.tracked = true;
            n.closed.connect(() => root.remove(n));
            if (Settings.dnd && !root.critical(n)) {
                // A transient one is not to be kept: it goes unseen. Its
                // closed signal never comes then, so it is not noted.
                // In brackets: "transient" is a word Qt 6.8 still reserves.
                if (n["transient"]) {
                    n.expire();
                    return;
                }
                root.arrived[n.id] = new Date();
                root.waiting = [n].concat(root.waiting);
                return;
            }
            root.arrived[n.id] = new Date();
            root.show([n]);
        }
    }
}
