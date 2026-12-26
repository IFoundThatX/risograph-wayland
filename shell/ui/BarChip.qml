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
    // The air the font keeps before the first thing in it and after the last:
    // the contents are centred by what is drawn of them.
    property real before: 0
    property real behind: 0

    elev: Theme.elevSmall
    radius: Theme.radiusTile
    interactive: true
    fill: hovered ? Theme.accent : Theme.card
    implicitHeight: Theme.controlSmall
    // Whole pixels wide, so the chips beside it stay on the pixel grid.
    implicitWidth: Math.max(implicitHeight, Math.ceil(row.implicitWidth) + around)

    Row {
        id: row
        x: Math.round((parent.width - width - root.before + root.behind) / 2)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.near
    }
}
