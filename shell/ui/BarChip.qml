import QtQuick
import qs.services

// A raised chip on the bar: the workspace tabs, the box, LHOST, Quiet, REC
// and the power button. One height for all of them, so neighbouring faces
// share their top and bottom edges. Children go in a centred row.
Raised {
    id: root

    property int padX: 12
    default property alias items: row.data

    elev: Theme.elevSmall
    radius: Theme.radiusTile
    interactive: true
    fill: hovered ? Theme.accent : Theme.card
    // Odd, so the face centres to the pixel in the bar above its rule; and
    // whole pixels wide, so the chips beside it stay on the pixel grid.
    implicitHeight: 31
    implicitWidth: Math.max(implicitHeight, Math.ceil(row.implicitWidth) + 2 * padX)

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
    }
}
