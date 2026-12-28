import QtQuick

// What a message says, told by the kind, the label and the value riso sends:
// a sign, what changed, and how it stands now.
QtObject {
    id: root

    property string kind: ""      // volume brightness mic theme copied toggle target notice
    property string label: ""
    property string value: ""

    readonly property bool meter: kind === "volume" || kind === "brightness"
    readonly property bool muted: label === "MUTED"
    readonly property int level: Math.max(0, Math.min(100, parseInt(value) || 0))
    // "QUIET ON", "TARGET CLEARED": what changed, then how.
    readonly property int split: (kind === "toggle" || kind === "target") && value === "" ? label.lastIndexOf(" ") : -1

    readonly property string icon: {
        switch (kind) {
        case "volume": return muted ? "volume-x" : (level < 34 ? "volume" : (level < 67 ? "volume-1" : "volume-2"));
        case "brightness": return "sun-medium";
        case "mic": return value === "muted" ? "mic-off" : "mic";
        case "theme": return label === "LIGHT" ? "sun" : "moon";
        case "copied": return "clipboard-copy";
        case "target": return "crosshair";
        case "toggle": return label.endsWith("ON") ? "bell-off" : "bell";
        case "notice": return "bell";
        }
        return "info";
    }
    readonly property string title: {
        switch (kind) {
        case "theme": return "theme";
        case "copied": return "copied · " + label;
        case "mic": return "microphone";
        }
        return split > 0 ? label.slice(0, split) : label;
    }
    readonly property string big: {
        switch (kind) {
        case "volume":
        case "brightness": return level + "%";
        case "theme": return label;
        case "mic": return value === "muted" ? "MUTED" : "LIVE";
        case "copied": return value;
        }
        return split > 0 ? label.slice(split + 1) : value;
    }
}
