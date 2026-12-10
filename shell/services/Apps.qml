pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The apps the launcher lists: the desktop entries Quickshell finds, less
// the ones `riso apps hidden` names (meant for another desktop, or their
// program is gone; Quickshell 0.3 reads neither key). shell.qml reads them
// at start, so the launcher opens on the whole list.
Singleton {
    id: root

    property var hidden: ({})      // desktop id -> true
    property string said: ""       // riso's last answer
    readonly property var list: DesktopEntries.applications.values
        .filter(e => !e.noDisplay && root.hidden[e.id] !== true)

    property bool again: false

    function refresh(): void {
        if (proc.running) again = true;
        else proc.running = true;
    }

    // An app installed or removed while the session runs.
    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            root.refresh();
        }
    }

    Process {
        id: proc
        command: [Paths.riso, "apps", "hidden"]
        stdout: StdioCollector {
            onStreamFinished: {
                // Most rescans change nothing here: keep the list as it is.
                if (text === root.said) return;
                root.said = text;
                const map = {};
                for (const line of text.split("\n"))
                    if (line !== "") map[line] = true;
                root.hidden = map;
            }
        }
        onExited: {
            if (!root.again) return;
            root.again = false;
            Qt.callLater(root.refresh);
        }
    }
}
