import QtQuick
import qs.services

// A raised chip on the bar: the workspace tabs, the box, LHOST, Quiet, REC
// and the power button. One height for all of them, so neighbouring faces
// share their top and bottom edges. Children go in a centred row.
Raised {
    id: root

    property int padX: Theme.apart
    // From one side of the frame to the other, round its contents.
    readonly property int around: 2 * (Theme.border + padX)
    default property alias items: row.data

    elev: Theme.elevSmall
    radius: Theme.radiusTile
    interactive: true
    fill: hovered ? Theme.accent : Theme.card
    implicitHeight: Theme.controlSmall
    // Whole pixels wide, so the chips beside it stay on the pixel grid.
    implicitWidth: Math.max(implicitHeight, Math.ceil(row.implicitWidth) + around)

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Theme.near
    }
}
