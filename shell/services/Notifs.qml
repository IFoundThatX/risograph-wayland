pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// The notification daemon. Cards show for a while and then leave; while
// Quiet (DND) is on only critical ones show, and the rest are held back
// (the bar counts them) until Quiet ends: then the newest come in as cards
// and the older ones close.
Singleton {
    id: root

    property var popups: []          // Notification objects on screen, newest first
    property var waiting: []         // held back while quiet, newest first
    readonly property int held: waiting.length
    readonly property int maxPopups: 4
    // When each one came in, by id: a held card shows its own time.
    property var arrived: ({})

    Connections {
        target: Settings
        function onDndChanged() {
            if (!Settings.dnd) root.release();
        }
    }

    function remove(n: var): void {
        delete arrived[n.id];
        if (waiting.indexOf(n) >= 0) waiting = waiting.filter(w => w !== n);
        const i = popups.indexOf(n);
        if (i < 0) return;
        const next = popups.slice();
        next.splice(i, 1);
        popups = next;
    }

    function arrival(n: var): var {
        return arrived[n.id] || new Date();
    }

    // How long a card stays, in ms: what the app asked for (within reason),
    // else by urgency. Critical ones stay until dismissed.
    function lifetime(n: var): int {
        if (n.urgency === NotificationUrgency.Critical) return 0;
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
        while (i > 0 && list[i].urgency === NotificationUrgency.Critical) i--;
        return i > 0 ? i : list.length - 1;
    }

    // Cards on screen, in the order they came in; past maxPopups, the ones
    // that make way close.
    function show(fresh: var): void {
        const next = fresh.concat(popups.filter(p => fresh.indexOf(p) < 0));
        next.sort((a, b) => arrival(b) - arrival(a));
        const gone = [];
        while (next.length > maxPopups) gone.push(next.splice(leaving(next), 1)[0]);
        popups = next;
        gone.forEach(n => n.expire());
    }

    // The column runs off a short screen: one card makes way (Notices asks
    // again while it still does not fit).
    function makeRoom(): void {
        if (popups.length > 1) popups[leaving(popups)].expire();
    }

    // Quiet is over: what it held comes in, as many as there are cards.
    function release(): void {
        const back = waiting;
        waiting = [];
        back.slice(maxPopups).forEach(n => n.expire());
        if (back.length > 0) show(back.slice(0, maxPopups));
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
            if (Settings.dnd && n.urgency !== NotificationUrgency.Critical) {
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
