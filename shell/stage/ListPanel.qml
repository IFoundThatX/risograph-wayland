import QtQuick
import Quickshell
import qs.services
import qs.ink
import "fuzzy.js" as Fuzzy

// The body of most panels: a prompt, a list, and the keys along the bottom.
//
// Type to filter (fuzzy); arrows, Tab or Ctrl+J/K move; Enter runs the row
// (Shift+Enter its alternative); Delete forgets it where that makes sense;
// Escape clears the query, then closes. The selection is a yellow plate
// printed slightly out of register with a cyan one: it springs between rows
// and the second ink catches up a beat later.
Item {
    id: panel

    property string title: ""
    property string icon: "search"
    property int panelWidth: 640
    property string placeholder: "type to filter"
    property var items: []
    property bool filterable: true
    property var searchKeys: function (r) { return [r.title || "", r.subtitle || "", r.terms || ""] }
    property string emptyText: "DEAD END"
    property string emptyHint: ""
    property var hints: [["↑↓", "PICK"], ["⏎", "OPEN"], ["ESC", "CLOSE"]]
    property int rowHeight: 44
    property int maxRows: 9
    property bool removable: false
    property bool fresh: true
    property string counter: ""          // overrides "n / total"
    property alias query: field.text

    signal activated(var row, int modifiers)
    signal removed(var row)
    signal cleared()
    signal selected(var row)

    readonly property var rows: !filterable || query === "" ? items
        : Fuzzy.rank(items.filter(r => r.kind !== "section"), query, searchKeys)

    // What the list shows: the rows, each with a key of its own. The model
    // compares them by it, so a row whose badge flips (ON / OFF, SURE?) is
    // updated in place and re-stamped, a row that goes leaves the others where
    // they are, and the list neither scrolls back to the top nor rebuilds
    // every row: it only touches the rows that changed.
    readonly property var keyedRows: {
        const seen = {}
        return rows.map(r => {
            const id = identity(r)
            seen[id] = (seen[id] || 0) + 1
            return Object.assign({ _k: id + "#" + seen[id] }, r)
        })
    }
    readonly property var current: list.currentIndex >= 0 && list.currentIndex < rows.length
        ? rows[list.currentIndex] : null
    readonly property int listHeight: {
        let h = 0, n = 0
        for (const r of rows) {
            if (n >= maxRows) break
            h += r.kind === "section" ? 28 : rowHeight
            if (r.kind !== "section") n++
        }
        return Math.max(h, rowHeight * 2)
    }

    implicitWidth: panelWidth
    implicitHeight: head.height + listBox.height + foot.height + 12

    function focusField() { field.forceActiveFocus() }

    // Only a pointer that really moves picks a row. A window mapped under a
    // resting pointer, or a list scrolling beneath it, reports "movement"
    // at the same spot; the first report only marks where the pointer is.
    property point pointer: Qt.point(-1, -1)
    function pointerMoved(x, y) {
        const first = pointer.x < 0
        const moved = Math.abs(x - pointer.x) > 1 || Math.abs(y - pointer.y) > 1
        pointer = Qt.point(x, y)
        return !first && moved
    }

    function selectable(i) { return i >= 0 && i < rows.length && rows[i].kind !== "section" && !rows[i].disabled }

    function selectFirst() {
        for (let i = 0; i < rows.length; i++) if (selectable(i)) { list.currentIndex = i; return }
        list.currentIndex = -1
    }

    function move(delta) {
        if (!rows.length) return
        let i = list.currentIndex
        const step = delta > 0 ? 1 : -1
        let left = Math.abs(delta)
        let j = i
        while (left > 0) {
            let k = j + step
            while (k >= 0 && k < rows.length && !selectable(k)) k += step
            if (k < 0 || k >= rows.length) break
            j = k
            left--
        }
        if (j === i && Math.abs(delta) === 1) {
            // wrap around at the ends, as a menu does
            j = step > 0 ? 0 : rows.length - 1
            while (j >= 0 && j < rows.length && !selectable(j)) j += step
            if (j < 0 || j >= rows.length) return
        }
        list.currentIndex = j
    }

    function activateCurrent(modifiers) {
        if (current && current.kind !== "section" && !current.disabled) {
            stampPress.restart()
            panel.activated(current, modifiers || 0)
        }
    }

    // Rows are rebuilt when something on them changes (a switch flips, a
    // power action arms): the selection stays on the same entry, so a second
    // Enter confirms what the first one armed. A new query starts over from
    // the best match.
    function identity(r) {
        if (!r) return ""
        const k = r.key !== undefined ? r.key : r.id !== undefined ? r.id : r.name
        return k !== undefined ? "k:" + k : "t:" + (r.title || "")
    }
    property string kept: ""            // the entry the selection is on
    property string keptFor: ""         // the query it was chosen under
    property bool pending: false        // rows changed, selection not settled

    function reselect() {
        pending = false
        let at = -1
        if (kept !== "" && query === keptFor)
            for (let i = 0; i < rows.length && at < 0; i++)
                if (selectable(i) && identity(rows[i]) === kept) at = i
        if (at >= 0) list.currentIndex = at
        else selectFirst()
        keptFor = query
        if (current) {
            kept = identity(current)
            selected(current)
        }
    }

    onRowsChanged: {
        pending = true
        Qt.callLater(reselect)
    }
    // While rows are being replaced, the index briefly points at whatever
    // row took the old place: that is not a choice, so it is not reported.
    onCurrentChanged: {
        if (!current || pending) return
        kept = identity(current)
        keptFor = query
        selected(current)
    }

    Component.onCompleted: {
        Qt.callLater(focusField)
        freshTimer.start()
    }

    Timer { id: freshTimer; interval: 600; onTriggered: panel.fresh = false }

    // ---- the prompt ----
    Item {
        id: head
        width: parent.width
        height: 56

        Rectangle {
            id: glyph
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            width: 30
            height: 30
            radius: 4
            color: Theme.hilite
            border.width: 2
            border.color: Theme.line
            rotation: -3

            Icon {
                anchors.centerIn: parent
                name: panel.icon
                size: 16
                color: Theme.onHilite
            }

            // a key press nudges the glyph, as a stamp being re-inked
            SequentialAnimation {
                id: nudge
                NumberAnimation { target: glyph; property: "rotation"; to: 4; duration: 70; easing.type: Easing.OutQuad }
                NumberAnimation { target: glyph; property: "rotation"; to: -3; duration: Motion.base; easing.type: Easing.OutBack; easing.overshoot: 3 }
            }
        }

        TextInput {
            id: field
            x: glyph.x + glyph.width + 14
            width: parent.width - x - count.width - 28
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.fg
            selectionColor: Theme.hilite
            selectedTextColor: Theme.onHilite
            font.family: Theme.display
            font.pixelSize: 18
            font.weight: Font.Medium
            clip: true
            focus: true
            selectByMouse: true

            onTextChanged: if (Motion.enabled) nudge.restart()

            cursorDelegate: Rectangle {
                width: 9
                color: Theme.accent
                visible: field.cursorVisible
            }

            Text {
                x: 14                   // clear of the block cursor
                anchors.verticalCenter: parent.verticalCenter
                visible: field.text === ""
                text: panel.placeholder
                color: Theme.fgDim
                font: field.font
            }

            Keys.onPressed: e => {
                const ctrl = (e.modifiers & Qt.ControlModifier) !== 0
                const shift = (e.modifiers & Qt.ShiftModifier) !== 0
                switch (e.key) {
                case Qt.Key_Down: panel.move(1); break
                case Qt.Key_Up: panel.move(-1); break
                case Qt.Key_Tab: panel.move(1); break
                case Qt.Key_Backtab: panel.move(-1); break
                case Qt.Key_PageDown: panel.move(panel.maxRows - 1); break
                case Qt.Key_PageUp: panel.move(-(panel.maxRows - 1)); break
                case Qt.Key_Return:
                case Qt.Key_Enter: panel.activateCurrent(e.modifiers); break
                case Qt.Key_Escape:
                    if (field.text !== "") field.text = ""
                    else Riso.close()
                    break
                case Qt.Key_Delete:
                    if (!panel.removable || (field.text !== "" && !shift && !ctrl)) return
                    if (ctrl) panel.cleared()
                    else if (panel.current) panel.removed(panel.current)
                    break
                case Qt.Key_J:
                case Qt.Key_N:
                    if (!ctrl) return
                    panel.move(1)
                    break
                case Qt.Key_K:
                case Qt.Key_P:
                    if (!ctrl) return
                    panel.move(-1)
                    break
                default:
                    return
                }
                e.accepted = true
            }
        }

        Text {
            id: count
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            text: panel.counter !== "" ? panel.counter
                : panel.rows.filter(r => r.kind !== "section").length + " / " + panel.items.filter(r => r.kind !== "section").length
            color: Theme.fgDim
            font.family: Theme.mono
            font.pixelSize: 10
            font.weight: Font.Bold
            font.letterSpacing: 0.8
        }

        // the rule under the prompt: ink, then a halftone fade
        Rectangle {
            anchors.bottom: parent.bottom
            x: 0
            width: parent.width
            height: 2
            color: Theme.line
        }
    }

    // ---- the list ----
    Item {
        id: listBox
        y: head.height + 6
        width: parent.width
        height: panel.listHeight
        Behavior on height { NumberAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard } }
        clip: true

        ListView {
            id: list
            anchors.fill: parent
            model: ScriptModel {
                values: panel.keyedRows
                objectProp: "_k"
            }
            boundsBehavior: Flickable.StopAtBounds
            keyNavigationEnabled: false
            currentIndex: -1
            highlight: Item {}
            highlightFollowsCurrentItem: true
            highlightMoveDuration: Motion.base
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: panel.rowHeight
            preferredHighlightEnd: height - panel.rowHeight
            reuseItems: false

            delegate: PanelRow { owner: panel }

            Plate {
                id: plate
                parent: list.contentItem
                z: -1
                tx: 6
                ty: list.currentItem ? list.currentItem.y + 3 : 0
                tw: list.currentItem && panel.current ? list.width - 14 : 0
                th: panel.rowHeight - 6
                register: 3
                // it inks in with the row it marks as the rows arrive
                opacity: list.currentItem && list.currentItem.reveal !== undefined ? list.currentItem.reveal : 1

                // the plate is pressed into the paper when a row runs
                transform: Scale {
                    id: press
                    origin.x: plate.tx + plate.tw / 2
                    origin.y: plate.ty + plate.th / 2
                }
            }
        }

        // nothing to show: the site's dead-end stamp
        Item {
            visible: panel.rows.length === 0
            anchors.fill: parent

            Stamp {
                id: dead
                anchors.centerIn: parent
                anchors.verticalCenterOffset: panel.emptyHint ? -8 : 0
                text: panel.emptyText
                icon: "ghost"
                fill: Theme.surface
                ink: Theme.fgDim
                elev: 2
                rotation: -1.4
                fontSize: 12
                faceHeight: 28
                padding: 12
            }
            Text {
                visible: panel.emptyHint !== ""
                anchors.top: dead.bottom
                anchors.topMargin: 8
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, parent.width - 40)
                text: panel.emptyHint
                color: Theme.fgDim
                font.family: Theme.mono
                font.pixelSize: 10
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
            }

            onVisibleChanged: if (visible && Motion.enabled) dead.thunk()
        }
    }

    SequentialAnimation {
        id: stampPress
        NumberAnimation { target: press; properties: "xScale,yScale"; to: 0.97; duration: 60 }
        NumberAnimation { target: press; properties: "xScale,yScale"; to: 1; duration: Motion.base; easing.type: Easing.OutBack; easing.overshoot: 2 }
    }

    // ---- the keys ----
    Item {
        id: foot
        y: listBox.y + listBox.height + 6
        width: parent.width
        height: 38

        Halftone {
            anchors.fill: parent
            anchors.topMargin: 2
            role: "FG"
            strength: 0.12
            step: 9
            radius: 1
        }

        Rectangle {
            width: parent.width
            height: 2
            color: Theme.line
        }

        Row {
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 1
            spacing: 14

            Repeater {
                model: panel.hints
                delegate: Row {
                    required property var modelData
                    spacing: 6
                    Keycap { text: modelData[0]; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData[1]
                        color: Theme.fgDim
                        font.family: Theme.mono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        font.letterSpacing: 1
                    }
                }
            }
        }
    }
}
