import QtQuick
import Quickshell.Io

// A small file that riso writes and a service follows live: read at once
// (no frame of defaults at start), again on every change, and as empty
// when it is missing or cannot be read.
FileView {
    id: root

    signal read(string text)

    watchChanges: true
    printErrors: false
    blockLoading: true
    onFileChanged: reload()
    onLoaded: root.read(text())
    onLoadFailed: root.read("")

    Component.onCompleted: root.read(text())
}
