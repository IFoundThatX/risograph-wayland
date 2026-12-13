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
    property string detail: ""     // PAM's own words about a failure
    property string heard: ""      // what PAM has said in this attempt
    property int fails: 0

    signal rejected()

    function submit(): void {
        if (checking || typed === "") return;
        message = "";
        detail = "";
        heard = "";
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
        // Besides the password prompt, a module may say why it refuses: an
        // account locked by pam_faillock, an expired password. Kept for the
        // failure, unless it names the account, in any case, which the
        // screen never shows (the video does); with the account unknown,
        // nothing is kept.
        onPamMessage: {
            const text = pam.message.trim();
            const user = (Quickshell.env("USER") || "").toLowerCase();
            if (pam.responseRequired || text === "" || user === "" || text.toLowerCase().indexOf(user) >= 0) return;
            root.heard = root.heard ? root.heard + " " + text : text;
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
            root.detail = root.heard;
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

    // Idle: lock after IDLE_MINUTES, unless a fullscreen video inhibits it
    // or the screen is being recorded (a long scan runs with no input, and
    // the take would end on the lock).
    IdleMonitor {
        enabled: Settings.idleLock && !Session.locked && !Rec.recording
        timeout: Settings.idleMinutes * 60
        respectInhibitors: true
        onIsIdleChanged: if (isIdle) Session.lock()
    }
}
