import QtQuick
import qs.services

// A panel's frame: the site's large panel (3px rule, 6px shadow) with the
// terminal title bar on top. Children go in the body, `pad` from the inside
// of the frame on every side. The panels are four columns wide.
FocusScope {
    id: root

    property string label: ""
    property real pad: Theme.pad
    readonly property real inset: pad + Theme.borderLarge
    property alias fill: frame.fill            // the desk's case file is ink
    property alias barItems: term.trailing
    property alias barSize: term.size
    property alias said: term.said
    default property alias body: inner.data

    // The height it is placed by, its face's: what comes and goes in a panel
    // (an error, a shorter list) does not move it.
    property real settled: frame.height
    // The height there is for it on the screen, and what of it the frame
    // takes: the title bar, the pads and the shadow.
    property real room: Infinity
    readonly property real frameHeight: term.y + term.height + 2 * pad + Theme.borderLarge + Theme.elevLarge

    implicitWidth: Theme.span(4) + 2 * inset
    implicitHeight: frame.height + Theme.elevLarge

    Raised {
        id: frame
        width: root.width
        height: root.frameHeight - Theme.elevLarge + inner.height
        elev: Theme.elevLarge
        border: Theme.borderLarge

        TermBar {
            id: term
            inset: Theme.borderLarge
            label: root.label
        }

        Item {
            id: inner
            x: root.inset
            y: term.y + term.height + root.pad
            width: frame.width - 2 * root.inset
            height: childrenRect.height
        }
    }
}
