pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The wallpapers `riso wall` knows: yours (~/.config/risograph/wallpapers)
// and the installed ones, by name.
Singleton {
    id: root

    property var list: []          // [{ name, path }]
    property var paths: ({})       // name -> path

    // A name that is gone (a file deleted, a set an update replaced) shows
    // the theme's own wallpaper rather than a bare desk.
    readonly property string current: paths[Settings.wallpaper] || paths[Settings.defaultWallpaper] || ""
    // The name of the one shown, for the picker.
    readonly property string name: (paths[Settings.wallpaper] || !paths[Settings.defaultWallpaper])
        ? Settings.wallpaper : Settings.defaultWallpaper

    function refresh(): void {
        if (!proc.running) proc.running = true;
    }

    // A name that went missing (a theme change, a deleted file) is looked
    // up again.
    Connections {
        target: Settings
        function onWallpaperChanged() {
            if (!root.paths[Settings.wallpaper]) root.refresh();
        }
    }

    Process {
        id: proc
        command: [Paths.riso, "wall", "names"]
        stdout: StdioCollector {
            onStreamFinished: {
                const items = [], map = {};
                for (const line of text.split("\n")) {
                    const tab = line.indexOf("\t");
                    if (tab < 1) continue;
                    const item = { name: line.slice(0, tab), path: line.slice(tab + 1) };
                    items.push(item);
                    map[item.name] = item.path;
                }
                root.list = items;
                root.paths = map;
            }
        }
    }

    Component.onCompleted: refresh()
}
