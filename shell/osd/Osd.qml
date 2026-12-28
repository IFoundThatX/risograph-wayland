import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.ui

// Short messages at the bottom of the focused screen: volume, a copied
// address, the theme. Never takes the pointer or the keyboard, and is gone at
// once when a panel opens.
PanelWindow {
    id: root

    screen: Ui.focusedScreen
    visible: !Ui.covered && (Ui.saying || card.opacity > 0)
    anchors.bottom: true
    // The shadow hangs below the face, inside the window.
    margins.bottom: card.lift(screen ? screen.height : 0) - Theme.elevMedium
    exclusionMode: ExclusionMode.Ignore
    // The face padded by its shadow on both sides: the screen centres the
    // window, and so the face, not the face and its shadow.
    implicitWidth: card.width + 2 * Theme.elevMedium
    implicitHeight: card.height + Theme.elevMedium
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "risograph-osd"
    WlrLayershell.layer: WlrLayer.Overlay

    Message {
        id: card
        x: Theme.elevMedium
    }
}
