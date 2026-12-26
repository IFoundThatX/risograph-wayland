import QtQuick
import qs.services

// .halftone: a grid of dots, the risograph screen. Painted once per size
// or colour change (the software renderer keeps the image).
Canvas {
    id: root

    property color dot: Theme.fg
    property real pitch: 10          // from one dot to the next
    property real dotRadius: 1.4

    renderStrategy: Canvas.Immediate
    onDotChanged: requestPaint()
    onPitchChanged: requestPaint()
    onDotRadiusChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const c = getContext("2d");
        c.reset();
        c.fillStyle = root.dot;
        const s = root.pitch, r = root.dotRadius;
        // A path for each dot: in one path, a full screen of them takes up to
        // a second, and the lock stays blank and takes no keys that long.
        for (let y = s / 2; y < height; y += s) {
            for (let x = s / 2; x < width; x += s) {
                c.beginPath();
                c.arc(x, y, r, 0, 2 * Math.PI);
                c.fill();
            }
        }
    }
}
