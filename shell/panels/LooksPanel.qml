import QtQuick
import qs.services
import qs.ui

// The look: dark or light, the wallpaper for this theme, and the details
// (title bars, window shadows, the desk's title card, motion, the
// terminal palette, Quiet). Each change runs `riso`, so the files and the
// rest of the desktop follow.
Sheet {
    id: root

    label: "looks · " + Settings.theme + " · " + Walls.name

    // The wallpapers four across, one to a column, a gutter apart both ways,
    // face to face; a theme is as wide as two.
    readonly property int columns: 4
    readonly property int tileHeight: 95
    readonly property string ownFolder: Paths.tilde(Paths.config)

    property int current: Math.max(0, Walls.list.findIndex(w => w.name === Walls.name))

    Component.onCompleted: Walls.refresh()

    Keys.onPressed: event => {
        if (event.key === Qt.Key_T) { Riso.run(["theme", "toggle"]); event.accepted = true; return; }
        const n = Walls.list.length;
        if (n === 0) return;
        let next = current;
        // Up and down only ever move a row: on the first or last row they
        // stay put, and down into a shorter last row lands on its end.
        const row = Math.floor(current / columns), rows = Math.ceil(n / columns);
        if (event.key === Qt.Key_Right || event.key === Qt.Key_L) next = (current + 1) % n;
        else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) next = (current + n - 1) % n;
        else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) next = row < rows - 1 ? Math.min(n - 1, current + columns) : current;
        else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) next = row > 0 ? current - columns : current;
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { pick(current); event.accepted = true; return; }
        else return;
        current = next;
        grid.positionViewAtIndex(next, GridView.Contain);
        event.accepted = true;
    }

    function pick(i: int): void {
        const w = Walls.list[i];
        if (w) Riso.run(["wall", w.name]);
    }

    component Labeled: Column {
        property alias label: head.text
        width: parent.width
        spacing: Theme.near
        Meta { id: head }
    }
    component Toggle: Choice {
        required property int index
        // Three to a row, from one side to the other, in whole pixels.
        width: Math.floor((Theme.span(4) - 2 * Theme.gutter + index % 3) / 3)
        chosenFill: Theme.cyan
        chosenInk: Theme.stampInk
    }

    Column {
        width: parent.width
        spacing: Theme.pad

        // ── Theme ─────────────────────────────────────────────────────────
        Labeled {
            id: themes
            label: "theme"
            Row {
                spacing: Theme.gutter
                Repeater {
                    // Each theme in its own colours, read from its file as the
                    // shell reads the live one: yours in ~/.config/risograph/themes
                    // first, then the installed one. The colours here, by the
                    // same keys, are for when neither can be read.
                    model: [
                        { name: "dark", BG: "#191714", CARD: "#24211E", LINE: "#696259", FG: "#E8E3D8", RED: "#F55E47", CODE: "#09090B" },
                        { name: "light", BG: "#F7F4ED", CARD: "#FCFBF8", LINE: "#241E19", FG: "#221C16", RED: "#D12F1A", CODE: "#09090B" }
                    ]
                    Raised {
                        id: swatch
                        required property var modelData
                        readonly property bool chosen: Settings.theme === modelData.name
                        property string userText: ""
                        property string dataText: ""
                        readonly property var pal: Theme.paletteOf(userText) || Theme.paletteOf(dataText) || modelData
                        width: Theme.span(2)
                        height: root.tileHeight
                        interactive: true
                        focusRing: chosen
                        fill: pal.BG
                        // Framed in the live theme's line: its own would vanish
                        // on the other theme's card.
                        edge: chosen ? Theme.cyan : Theme.line
                        shadow: edge
                        onClicked: Riso.run(["theme", modelData.name])

                        StateFile {
                            path: Paths.config + "/themes/" + swatch.modelData.name + ".theme"
                            onRead: text => swatch.userText = text
                        }
                        StateFile {
                            path: Paths.data + "/themes/" + swatch.modelData.name + ".theme"
                            onRead: text => swatch.dataText = text
                        }

                        // A tiny desktop: the bar with the red tile, the box in
                        // its middle, and two windows side by side.
                        Rectangle {
                            id: miniBar
                            x: Theme.border
                            y: Theme.border
                            width: parent.width - 2 * x
                            height: 18
                            color: swatch.pal.CARD
                            topLeftRadius: Theme.radius - Theme.border
                            topRightRadius: Theme.radius - Theme.border
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: swatch.pal.LINE }
                            Rectangle { x: 14; y: 4; width: 8; height: 8; radius: 2; color: swatch.pal.RED }
                            Rectangle { x: 26; y: 6; width: 28; height: 4; radius: 2; color: swatch.pal.FG }
                            Rectangle { x: (parent.width - width) / 2; y: 4; width: 48; height: 8; radius: 2; color: swatch.pal.LINE }
                            Rectangle { x: parent.width - width - 14; y: 6; width: 28; height: 4; radius: 2; color: swatch.pal.FG }
                        }
                        Row {
                            id: miniWindows
                            x: Theme.gutter
                            y: miniBar.y + miniBar.height + Theme.apart
                            spacing: Theme.near
                            Repeater {
                                model: 2
                                Rectangle {
                                    width: 80
                                    height: swatch.height - Theme.border - miniWindows.y - Theme.apart
                                    color: swatch.pal.CODE
                                    border.width: Theme.border
                                    border.color: swatch.pal.LINE
                                    Dots { x: 6; y: 6; size: 4; spacing: Theme.hair }
                                }
                            }
                        }
                        Label {
                            anchors.right: parent.right
                            anchors.rightMargin: Theme.gutter
                            y: miniWindows.y + Math.round((miniWindows.height - cap) / 2)
                            text: swatch.modelData.name
                            color: swatch.pal.FG
                            size: Theme.sizeTitle
                            font.family: Theme.display
                            font.capitalization: Font.Capitalize
                        }
                    }
                }
            }
        }

        // ── Wallpapers ────────────────────────────────────────────────────
        Column {
            width: parent.width
            // The air under the last row is in its cells.
            bottomPadding: -grid.margin

            Item {
                width: parent.width
                height: about.height
                Meta { id: about; text: "wallpaper for the " + Settings.theme + " theme" }
                // Which ones show, when there are more than fit. Else where
                // your own go: in the place left free after the last one, or
                // up here when the row is full. In capitals but for the path,
                // which would name a folder that does not exist.
                Meta {
                    readonly property int first: Math.round((grid.contentY - grid.originY) / grid.cellHeight) * root.columns
                    visible: grid.interactive || !free.visible
                    anchors.right: parent.right
                    text: grid.interactive ? (first + 1) + "-" + Math.min(grid.count, first + grid.rows * root.columns) + " OF " + grid.count
                        : "YOUR OWN: " + root.ownFolder + "/wallpapers"
                    caps: false
                }
            }

            // A cell is a tile and a gutter, the tile `margin` in from its
            // top left: room for a lifted face before it and for the shadow
            // after it, inside the clip. The grid starts `margin` early, so
            // the faces line up with the pad, a gutter apart; the same room
            // spaces the tiles from the captions above and below.
            GridView {
                id: grid
                readonly property int margin: Theme.near
                x: -margin
                width: root.columns * cellWidth
                // Four across (the arrow keys count on it) and three rows, all
                // of them whole: on a small screen they are less tall, and
                // fewer where that would leave them flat. The rest scrolls.
                readonly property int most: Math.max(1, Math.min(3, Math.ceil(count / root.columns)))
                readonly property real spare: root.room - root.frameHeight - 3 * Theme.pad
                    - themes.height - about.height - details.height - hints.height
                readonly property int rows: {
                    let r = most;
                    while (r > 1 && fit(r) < 64) r--;
                    return r;
                }
                readonly property int tall: Math.max(64, fit(rows))
                function fit(r: int): int {
                    return Math.min(root.tileHeight, Math.floor((spare + margin) / r) - Theme.gutter);
                }
                height: rows * cellHeight
                cellWidth: Theme.column + Theme.gutter
                cellHeight: tall + Theme.gutter
                snapMode: GridView.SnapToRow
                clip: true
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                model: Walls.list
                // It opens, and the list comes in again, on the one in use.
                onModelChanged: Qt.callLater(() => positionViewAtIndex(root.current, GridView.Contain))

                Raised {
                    id: free
                    readonly property int place: grid.count % root.columns
                    parent: grid.contentItem     // it scrolls with the others
                    visible: place > 0
                    x: place * grid.cellWidth + grid.margin
                    y: grid.originY + Math.floor(grid.count / root.columns) * grid.cellHeight + grid.margin
                    width: Theme.column
                    height: grid.tall
                    elev: 0
                    fill: "transparent"
                    edge: Theme.alpha(Theme.line, 0.55)

                    Column {
                        anchors.centerIn: parent
                        spacing: Theme.near
                        Icon {
                            visible: grid.tall > 80
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: "image"
                            size: 17
                            color: Theme.mutedFg
                        }
                        Meta {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "your own"
                        }
                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: Theme.tight
                            Repeater {
                                model: [root.ownFolder, "/wallpapers"]
                                Meta {
                                    required property string modelData
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: Math.min(Math.ceil(implicitWidth), Theme.column - 2 * (Theme.border + Theme.near))
                                    text: modelData
                                    caps: false
                                    elide: Text.ElideMiddle
                                    size: Theme.sizeTiny
                                }
                            }
                        }
                    }
                }

                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool chosen: modelData.name === Walls.name
                    readonly property bool selected: index === root.current
                    width: grid.cellWidth
                    height: grid.cellHeight

                    Raised {
                        id: tile
                        x: grid.margin
                        y: grid.margin
                        width: Theme.column
                        height: grid.tall
                        interactive: true
                        elev: cell.chosen ? Theme.elevMedium : Theme.elevSmall
                        focusRing: cell.chosen || cell.selected
                        edge: cell.chosen ? Theme.cyan : (cell.selected ? Theme.yellow : Theme.line)
                        shadow: cell.chosen ? Theme.cyan : Theme.line
                        fill: Theme.muted
                        clipFace: true
                        onClicked: {
                            root.current = cell.index;
                            root.pick(cell.index);
                        }

                        Image {
                            anchors.fill: parent
                            anchors.margins: Theme.border
                            source: "file://" + cell.modelData.path
                            sourceSize: Qt.size(328, 184)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        Rectangle {
                            visible: cell.chosen || tile.hovered || cell.selected
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            anchors.margins: Theme.border + Theme.tight
                            width: Math.ceil(tag.implicitWidth) + 2 * Theme.near
                            height: tag.cap + 2 * Theme.tight
                            radius: Theme.radiusSmall
                            color: Theme.ink
                            Meta {
                                id: tag
                                anchors.centerIn: parent
                                text: cell.modelData.name
                                color: Theme.paper
                                size: Theme.sizeTiny
                            }
                        }
                    }
                }
            }
        }

        // ── Details ───────────────────────────────────────────────────────
        Labeled {
            id: details
            label: "details"
            Flow {
                width: parent.width
                spacing: Theme.gutter
                Repeater {
                    model: [
                        ["TITLEBARS", "Title bars", "panel-top"],
                        ["SHADOWS", "Shadows", "layers"],
                        ["DESK_CARD", "Desk card", "flag"],
                        ["MOTION", "Motion", "sparkles"],
                        ["DND", "Quiet", "bell-off"]
                    ]
                    Toggle {
                        required property var modelData
                        text: modelData[1]
                        icon: modelData[2]
                        chosen: Settings.get(modelData[0]) === "on"
                        onClicked: Riso.run(["set", modelData[0], "toggle"])
                    }
                }
                Toggle {
                    // On: terminals follow the theme; off: they stay dark, like
                    // the site's code panels.
                    index: 5
                    text: "Terminal theme"
                    icon: "terminal"
                    chosen: Settings.termTheme === "match"
                    onClicked: Riso.run(["set", "TERM_THEME", Settings.termTheme === "match" ? "dark" : "match"])
                }
            }
        }

        Hints {
            id: hints
            width: parent.width
            model: [[["← ↑ ↓ →"], "move"], [["ENTER"], "pick"], [["T"], "dark or light"], [["ESC"], "close"]]
        }
    }
}
