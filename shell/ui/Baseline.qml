import QtQuick
import Quickshell

// For the `transform` of what is tilted: it keeps the letters on it in line.
// Qt's software painter sets each letter of a turned text on a whole pixel,
// and the line climbs in steps. Under a perspective it draws the letters as
// outlines instead, each where it belongs. This one is too slight to see:
// a twentieth of a pixel across the desk's card.
Matrix4x4 {
    property bool on: true
    readonly property bool painted: Quickshell.env("QT_QUICK_BACKEND") === "software"

    matrix: Qt.matrix4x4(1, 0, 0, 0,  0, 1, 0, 0,  0, 0, 1, 0,  on && painted ? 1e-7 : 0, 0, 0, 1)
}
