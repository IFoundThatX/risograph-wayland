import QtQuick
import qs.services

// What the keys do in a panel, along its foot: the first at its left line,
// the last at its right one, and the same air between them. The model is a
// list of [keys, what they do, whether they do it now]; without the last,
// they always do.
Item {
    id: root

    property alias model: hints.model
    // Where each starts, on whole pixels.
    readonly property var places: {
        const widths = [];
        for (let i = 0; i < hints.count; i++) {
            const hint = hints.itemAt(i);
            widths.push(hint ? hint.implicitWidth : 0);
        }
        const air = (width - widths.reduce((sum, w) => sum + w, 0)) / Math.max(1, widths.length - 1);
        let x = 0;
        return widths.map(w => {
            const at = Math.round(x);
            x += w + air;
            return at;
        });
    }

    implicitHeight: childrenRect.height

    Repeater {
        id: hints
        Kbd {
            required property var modelData
            required property int index
            x: root.places[index] || 0
            keys: modelData[0]
            caption: modelData[1]
            quiet: modelData[2] === false
        }
    }
}
