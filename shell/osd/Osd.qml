import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.ui

// Short messages at the bottom of the focused screen: volume, a copied
// address, the theme. Never takes the pointer or the keyboard.
PanelWindow {
    id: root

    property bool shown: false

    function show(k: string, l: string, v: string): void {
        card.kind = k;
        card.label = l;
        card.value = v;
        shown = true;
        hide.restart();
    }

    Connections {
        target: Ui
        function onOsd(k, l, v) {
            if (k === "owned") return;
            // The looks panel shows what it changes itself, and a message
            // would cover its foot.
            if (Ui.panel === "looks" && (k === "theme" || k === "toggle")) return;
            root.show(k, l, v);
        }
    }

    Timer {
        id: hide
        interval: 1600
        onTriggered: root.shown = false
    }

    screen: Ui.focusedScreen
    visible: shown || card.opacity > 0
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
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    }
}
