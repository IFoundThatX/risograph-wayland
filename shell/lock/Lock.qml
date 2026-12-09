import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs.services

// The lock screen, through ext-session-lock: once sway confirms the lock
// (secure), it draws nothing but these sheets and no input reaches any
// window until the shell unlocks. If the shell dies meanwhile, sway keeps
// the session locked (a red screen) and the restarted shell locks again at
// once (Riso.start reads the mark Riso.lock leaves).
//
// The password goes to PAM through the system's "login" stack, as swaylock
// and the console use it, so the distribution's rules (delays, faillock,
// nologin) still apply. It is held only until PAM asks for it.
//
// IdleMonitor locks after ten minutes without input when IDLE_LOCK is on;
// an application that inhibits idle (a video, a presentation) holds it off.
Scope {
    id: root

    // shared by the sheets on every output: typing on one shows on all
    property string buffer: ""
    property string phase: "idle"       // idle | checking | prompt | denied | granted
    property string note: ""            // PAM's own words, when it has any
    property int failures: 0
    property bool answered: false
    signal denied()
    signal granted()
    signal nudged()                     // Enter with nothing typed

    onBufferChanged: if (buffer !== "" && phase === "denied") {
        phase = "idle"
        note = ""
    }

    WlSessionLock {
        id: lock
        onSecureChanged: if (secure) Riso.lockSecured()
        onLockedChanged: if (!locked && Riso.locked) {
            // sway refused the lock (another locker holds it): say so, and
            // do not pretend the session is locked
            Riso.unlocked()
            Notices.local("LOCK FAILED", "The compositor refused the lock screen.", 2, "risograph")
        }

        WlSessionLockSurface {
            id: surface
            color: Theme.bg
            LockSheet {
                anchors.fill: parent
                lock: root
            }
        }
    }

    Connections {
        target: Riso
        function onLockedChanged() {
            if (Riso.locked) {
                root.reset()
                root.failures = 0
            }
            lock.locked = Riso.locked
        }
    }
    Component.onCompleted: lock.locked = Riso.locked

    function reset() {
        buffer = ""
        phase = "idle"
        note = ""
        answered = false
    }

    // Enter on a sheet.
    function submit() {
        if (phase === "checking" || phase === "granted") return
        if (phase === "prompt") {
            // PAM asked a second question (a code, a new password): answer it
            phase = "checking"
            pam.respond(buffer)
            buffer = ""
            return
        }
        if (buffer === "") {
            nudged()
            return
        }
        phase = "checking"
        note = ""
        answered = false
        if (!pam.start()) fail("PAM could not start")
    }

    function fail(why) {
        phase = "denied"
        note = why || ""
        buffer = ""
        failures++
        denied()
    }

    PamContext {
        id: pam
        // config "login", from /etc/pam.d: Quickshell's default

        onPamMessage: {
            if (responseRequired) {
                if (!root.answered) {
                    root.answered = true
                    respond(root.buffer)
                    root.buffer = ""
                } else {
                    root.phase = "prompt"
                    root.note = message
                }
            } else if (message) {
                root.note = message
            }
        }
        onCompleted: result => {
            if (result === PamResult.Success) {
                root.phase = "granted"
                root.note = ""
                root.failures = 0
                root.granted()
                unlockSoon.restart()
            } else {
                root.fail(result === PamResult.MaxTries ? "too many tries" : "")
            }
        }
        onError: error => Qt.callLater(() => {
            if (root.phase === "checking" && !pam.active) root.fail("PAM error")
        })
    }

    // the GRANTED stamp lands before the sheet lets go
    Timer {
        id: unlockSoon
        interval: Motion.enabled ? 420 : 0
        onTriggered: {
            Riso.unlocked()
            root.reset()
        }
    }

    IdleMonitor {
        enabled: Settings.idleLock && !Riso.locked
        timeout: 600
        respectInhibitors: true
        onIsIdleChanged: if (isIdle) Riso.lock("")
    }
}
