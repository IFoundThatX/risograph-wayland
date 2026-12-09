import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs.services

// The lock: ext-session-lock (sway keeps the screen locked even if the
// shell dies; `riso session` then brings swaylock to open it), PAM through
// the system's "login" service, and the idle timer when IDLE_LOCK is on.
Scope {
    id: root

    property string typed: ""      // what the focused screen's field holds
    property bool checking: false
    property string message: ""
    property int fails: 0

    signal rejected()

    function submit(): void {
        if (checking || typed === "") return;
        message = "";
        checking = true;
        if (!pam.start()) {
            checking = false;
            message = "could not start PAM";
        }
    }

    PamContext {
        id: pam
        onResponseRequiredChanged: {
            if (responseRequired) respond(root.typed);
        }
        onCompleted: result => {
            root.checking = false;
            if (result === PamResult.Success) {
                root.typed = "";
                root.message = "";
                root.fails = 0;
                Session.unlock();
                return;
            }
            root.fails++;
            root.typed = "";
            root.message = result === PamResult.MaxTries ? "too many tries" : "access denied";
            root.rejected();
        }
        onError: err => {
            root.checking = false;
            root.message = "PAM error";
            root.rejected();
        }
    }

    WlSessionLock {
        id: lock
        locked: Session.locked

        LockSurface {
            lock: root
        }
    }

    // Idle: lock after IDLE_MINUTES, unless a fullscreen video inhibits it.
    IdleMonitor {
        enabled: Settings.idleLock && !Session.locked
        timeout: Settings.idleMinutes * 60
        respectInhibitors: true
        onIsIdleChanged: if (isIdle) Session.lock()
    }
}
