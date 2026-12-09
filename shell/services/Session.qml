pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Locked or not. The flag file outlives a crash of the shell: the shell
// that `riso session` starts next reads it and takes the lock back (sway
// hands an abandoned lock to a new client); if it cannot, swaylock does.
Singleton {
    id: root

    property bool locked: false

    function lock(): void {
        Ui.close();
        locked = true;
    }
    function unlock(): void {
        locked = false;
    }

    onLockedChanged: flag.setText(locked ? "1\n" : "0\n")

    FileView {
        id: flag
        path: Paths.runtime + "/locked"
        printErrors: false
        blockLoading: true
    }

    Component.onCompleted: {
        if (flag.text().trim() === "1") locked = true;
    }
}
