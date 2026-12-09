import QtQuick
import Quickshell
import qs.services
import qs.bar
import qs.desk
import qs.lock
import qs.notices
import qs.overlays
import qs.stage

// Risograph, as the whole desktop shell on Wayland: the desk (wallpaper and
// the windows' shadows), bar, notices, OSD, keyboard panels and the lock
// screen, in one process, on sway. Started by riso-session; see README.md.
ShellRoot {
    id: root

    // Nothing visual is built until the services exist. Qt (6.8, 6.9)
    // segfaults creating a singleton that holds Behaviors while it is in the
    // middle of building another component, which is what the first window
    // would otherwise make it do; touched from here, every one is safe.
    property bool ready: false

    Component.onCompleted: {
        const files = Quickshell.env("RISO_CHECK")
        if (files) {
            check(String(files).split(/\s+/).filter(f => f !== ""))
            return
        }
        const touched = [Paths.home, Settings.loaded, Motion.enabled, Theme.bg, Tools.ready,
                         Wm.connected, Notices.count, Display.started, Riso.version]
        Riso.start()
        ready = touched.length > 0
    }

    // RISO_CHECK="bar/Bar.qml stage/panels/MenuPanel.qml ..." (the installer):
    // compile those files, and through them the services they use, without
    // creating anything or starting a process; report, and quit. The panels
    // load by URL, so nothing else would compile them before they open.
    function check(files) {
        const bad = []
        for (const f of files) {
            const c = Qt.createComponent(Qt.resolvedUrl(f), Component.PreferSynchronous)
            if (c.status !== Component.Ready)
                bad.push(f + ": " + c.errorString().replace(/\s+/g, " ").trim())
        }
        for (const b of bad) console.warn("RISO-CHECK-ERROR " + b)
        if (bad.length === 0) console.warn("RISO-CHECK-OK " + files.length + " files")
        Qt.callLater(Qt.quit)
    }

    Variants {
        model: root.ready ? Quickshell.screens : []
        Desk {}
    }

    Variants {
        model: root.ready ? Quickshell.screens : []
        Bar {}
    }

    LazyLoader {
        active: root.ready
        Lock {}
    }

    LazyLoader {
        active: root.ready
        Balloons {}
    }

    LazyLoader {
        active: root.ready
        Osd {}
    }

    LazyLoader {
        active: root.ready
        Stage {}
    }
}
