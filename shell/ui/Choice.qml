import QtQuick
import qs.services

// One of a set (platform, difficulty, theme): flat and framed when idle,
// raised and filled when chosen, cyan when it has the keyboard. A stamp
// the size of a small button.
Stamp {
    property bool chosen: false
    property color chosenFill: Theme.accent
    property color chosenInk: Theme.fg

    interactive: true
    activeFocusOnTab: true
    focusRing: activeFocus
    lifted: false
    elev: chosen ? Theme.elevSmall : 0
    fill: chosen ? chosenFill : (hovered ? Theme.accent : Theme.card)
    edge: focusRing ? Theme.cyan : (chosen ? Theme.line : Theme.alpha(Theme.line, 0.55))
    ink: chosen ? chosenInk : Theme.mutedFg
    iconSize: 14
    spacing: 6
    padX: 11
    implicitHeight: 32

    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()
}
