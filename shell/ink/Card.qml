import QtQuick
import qs.services

// A raised card: the site's panel. Hard shadow `elev` px down-right (2, 4 or
// 6 by elevation), a 2px rule (3px on large panels), 6px corners, paper grain,
// and optionally the caption box's 6px coloured strip down the left edge.
//
// Children go in the content area, inside the rule and right of the strip.
Item {
    id: root

    property color fill: Theme.surface
    property color edge: Theme.line
    property color shadowColor: Theme.shadow
    property color strip: "transparent"
    property int stripWidth: 6
    property int elev: 4
    property int radius: 6
    property int rule: 2
    property bool grain: true
    property real lift: 0               // the face rises off its shadow (hover: -elev/2)
    readonly property bool hasStrip: strip.a > 0
    readonly property Item body: body
    default property alias content: inner.data

    Rectangle {
        visible: root.elev > 0
        x: root.elev
        y: root.elev
        width: body.width
        height: body.height
        radius: root.radius
        color: root.shadowColor
    }

    Item {
        id: body
        // whole pixels: the face's text and rules stay crisp while it moves
        x: Math.round(root.lift)
        y: Math.round(root.lift)
        width: root.width - root.elev
        height: root.height - root.elev

        // the strip is the card's own colour along the left edge; the paper
        // covers the rest with a straight inner edge, as a border-left would
        Rectangle {
            anchors.fill: parent
            radius: root.radius
            color: root.hasStrip ? root.strip : root.fill
        }
        Rectangle {
            visible: root.hasStrip
            x: root.stripWidth
            width: parent.width - root.stripWidth
            height: parent.height
            radius: root.radius
            color: root.fill
        }
        Rectangle {
            visible: root.hasStrip
            x: root.stripWidth
            width: root.radius
            height: parent.height
            color: root.fill
        }
        // The same paper again, square, inside the rounded corners. Qt's
        // software renderer only counts square, solid shapes as opaque, and
        // never paints what lies under an opaque one: with this, whatever
        // the card covers (a dimmed, halftoned screen) is not redrawn under
        // it each time the card changes.
        Rectangle {
            visible: root.fill.a === 1
            x: root.hasStrip ? root.stripWidth : root.radius
            y: root.radius
            width: parent.width - x - root.radius
            height: parent.height - root.radius * 2
            color: root.fill
        }

        Grain {
            visible: root.grain
            anchors.fill: parent
            anchors.margins: root.rule
        }

        Item {
            id: inner
            anchors.fill: parent
            anchors.margins: root.rule
            anchors.leftMargin: root.hasStrip ? root.stripWidth : root.rule
        }

        Rectangle {
            anchors.fill: parent
            radius: root.radius
            color: "transparent"
            border.width: root.rule
            border.color: root.edge
        }
    }
}
