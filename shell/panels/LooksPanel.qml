import QtQuick
import qs.services
import qs.ui

// The look: dark or light, the wallpaper for this theme, and the details
// (title bars, window shadows, the desk's title card, motion, the
// terminal palette, Quiet). Each change runs `riso`, so the files and the
// rest of the desktop follow.
Sheet {
    id: root

    label: "looks · " + Settings.theme + " · " + Settings.wallpaper
    width: 4 * 168 + 3 * 14 + 2 * inset

    property int current: Math.max(0, Walls.list.findIndex(w => w.name === Settings.wallpaper))

    Component.onCompleted: Walls.refresh()

    Keys.onPressed: event => {
        const n = Walls.list.length;
        if (n === 0) return;
        let next = current;
        if (event.key === Qt.Key_Right || event.key === Qt.Key_L) next = (current + 1) % n;
        else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) next = (current + n - 1) % n;
        else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) next = Math.min(n - 1, current + 4);
        else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) next = Math.max(0, current - 4);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { pick(current); event.accepted = true; return; }
        else if (event.key === Qt.Key_T) { Riso.run(["theme", "toggle"]); event.accepted = true; return; }
        else return;
        current = next;
        grid.positionViewAtIndex(next, GridView.Contain);
        event.accepted = true;
    }

    function pick(i: int): void {
        const w = Walls.list[i];
        if (w) Riso.run(["wall", w.name]);
    }

    Column {
        width: parent.width
        spacing: 18

        // ── Theme ─────────────────────────────────────────────────────────
        Row {
            spacing: 14
            Repeater {
                model: [["dark", "#191714", "#24211E", "#696259", "#E8E3D8"], ["light", "#F7F4ED", "#FCFBF8", "#241E19", "#221C16"]]
                Raised {
                    id: swatch
                    required property var modelData
                    readonly property bool chosen: Settings.theme === modelData[0]
                    width: 168
                    height: 92
                    interactive: true
                    focusRing: chosen
                    fill: modelData[1]
                    edge: chosen ? Theme.cyan : modelData[3]
                    shadow: chosen ? Theme.cyan : modelData[3]
                    onClicked: Riso.run(["theme", modelData[0]])

                    // A tiny desktop: the bar, the red tile, a window.
                    Rectangle {
                        x: 2; y: 2
                        width: parent.width - 4
                        height: 18
                        color: swatch.modelData[2]
                        topLeftRadius: Theme.radius - 2
                        topRightRadius: Theme.radius - 2
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: swatch.modelData[3] }
                        Rectangle { x: 7; y: 4; width: 9; height: 9; radius: 2; color: "#F55E47"; rotation: -3 }
                        Rectangle { x: 21; y: 6; width: 34; height: 5; radius: 2; color: swatch.modelData[4] }
                    }
                    Rectangle {
                        x: 18; y: 33
                        width: 72; height: 40
                        color: "#09090B"
                        border.width: 2
                        border.color: swatch.modelData[3]
                        Rectangle { x: 5; y: 5; width: 4; height: 4; radius: 2; color: "#F55E47" }
                        Rectangle { x: 11; y: 5; width: 4; height: 4; radius: 2; color: "#F3C63F" }
                        Rectangle { x: 17; y: 5; width: 4; height: 4; radius: 2; color: "#39BCD0" }
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 10
                        text: swatch.modelData[0]
                        color: swatch.modelData[4]
                        font.family: Theme.display
                        font.pixelSize: 17
                        font.weight: Font.Bold
                        font.capitalization: Font.Capitalize
                    }
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                leftPadding: 8
                spacing: 8
                Meta { text: "theme" }
                Row {
                    spacing: 6
                    Kbd { text: "T"; size: 10 }
                    Meta { anchors.verticalCenter: parent.verticalCenter; text: "toggles"; size: 10 }
                }
                Row {
                    spacing: 6
                    Kbd { text: "SUPER SHIFT T"; size: 10 }
                    Meta { anchors.verticalCenter: parent.verticalCenter; text: "anywhere"; size: 10 }
                }
            }
        }

        // ── Wallpapers ────────────────────────────────────────────────────
        Column {
            width: parent.width
            spacing: 9
            Meta { text: "wallpaper for the " + Settings.theme + " theme" }

            GridView {
                id: grid
                width: parent.width + 8
                // Four across (the arrow keys count on it), three rows shown;
                // more of your own scroll.
                height: Math.min(3, Math.ceil(count / 4)) * cellHeight
                cellWidth: Math.floor(width / 4)
                cellHeight: 112
                clip: true
                interactive: count > 12
                boundsBehavior: Flickable.StopAtBounds
                model: Walls.list

                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool chosen: modelData.name === Settings.wallpaper
                    readonly property bool selected: index === root.current
                    width: grid.cellWidth
                    height: grid.cellHeight

                    Raised {
                        x: 2
                        y: 4
                        width: 168
                        height: 95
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
                            visible: cell.chosen || parent.hovered || cell.selected
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            anchors.margins: 6
                            width: tag.implicitWidth + 12
                            height: 20
                            radius: Theme.radiusSmall
                            color: Theme.ink
                            Text {
                                id: tag
                                anchors.centerIn: parent
                                text: cell.modelData.name
                                color: Theme.paper
                                font.family: Theme.mono
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                font.capitalization: Font.AllUppercase
                            }
                        }
                    }
                }
            }
            Meta {
                text: "your own: ~/.config/risograph/wallpapers  ·  arrows and enter pick"
                size: 10
            }
        }

        // ── Details ───────────────────────────────────────────────────────
        Flow {
            width: parent.width
            spacing: 8
            Repeater {
                model: [
                    ["TITLEBARS", "Title bars", "panel-top"],
                    ["SHADOWS", "Shadows", "layers"],
                    ["DESK_CARD", "Desk card", "flag"],
                    ["MOTION", "Motion", "sparkles"],
                    ["DND", "Quiet", "bell-off"]
                ]
                Choice {
                    required property var modelData
                    text: modelData[1]
                    icon: modelData[2]
                    chosen: Settings.get(modelData[0]) === "on"
                    chosenFill: Theme.cyan
                    chosenInk: Theme.stampInk
                    onClicked: Riso.run(["set", modelData[0], "toggle"])
                }
            }
            Choice {
                // Short enough for the six to share one row.
                text: "Terminal: " + (Settings.termTheme === "match" ? "themed" : "dark")
                icon: "terminal"
                chosen: Settings.termTheme === "match"
                chosenFill: Theme.cyan
                chosenInk: Theme.stampInk
                onClicked: Riso.run(["set", "TERM_THEME", Settings.termTheme === "match" ? "dark" : "match"])
            }
        }
    }
}
