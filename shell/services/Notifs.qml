pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// The notification daemon. Cards show for a while and then leave; while
// Quiet (DND) is on only critical ones show, and the rest are counted for
// the bar.
Singleton {
    id: root

    property var popups: []          // Notification objects on screen
    property int held: 0             // arrived while quiet
    readonly property int maxPopups: 4

    onHeldChanged: if (held < 0) held = 0

    Connections {
        target: Settings
        function onDndChanged() {
            if (!Settings.dnd) root.held = 0;
        }
    }

    function remove(n: var): void {
        const i = popups.indexOf(n);
        if (i < 0) return;
        const next = popups.slice();
        next.splice(i, 1);
        popups = next;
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
                root.held++;
                n.expire();
                return;
            }
            let next = root.popups.filter(p => p !== n);
            next.unshift(n);
            // Too many: the oldest one makes room.
            while (next.length > root.maxPopups) {
                const old = next.pop();
                old.expire();
            }
            root.popups = next;
        }
    }
}
