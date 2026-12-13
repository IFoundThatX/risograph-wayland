import QtQuick
import qs.services

// A panel's frame: the site's large panel (3px rule, 6px shadow) with the
// terminal title bar on top. Children go in the body, `pad` from the inside
// of the frame on every side; a panel sized by its content adds 2 * inset.
FocusScope {
    id: root

    property string label: ""
    property real pad: Theme.pad
    readonly property real inset: pad + Theme.borderLarge
    property alias fill: frame.fill            // the desk's case file is ink
    property alias barItems: term.trailing
    default property alias body: inner.data

    implicitWidth: 640
    implicitHeight: frame.height + Theme.elevLarge

    Raised {
        id: frame
        width: root.width
        height: term.y + term.height + inner.height + 2 * root.pad + Theme.borderLarge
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
