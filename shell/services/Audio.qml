pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The default output's level, for the bar stamp and the OSD.
//
// `pactl subscribe` reports changes as they happen (on PulseAudio and on
// PipeWire's pulse layer alike), so nothing polls; a change on the sink costs
// one read. Keys change the level through riso-volume, so they work with or
// without the shell; the shell only notices and shows it.
Singleton {
    id: root

    property bool available: false
    property real volume: 0             // 1.0 = 100%
    property bool muted: false
    property bool primed: false         // the first reading shows no OSD
    property bool started: false

    readonly property string icon: muted || volume <= 0 ? "volume-x" : volume < 0.5 ? "volume-1" : "volume-2"

    function start() {
        if (started || !Tools.ready) return
        started = true
        if (!Tools.has("pactl")) return
        read.running = true
        events.command = Tools.guard(["pactl", "subscribe"])
        listen()
    }

    // With no sound server (a VM without audio), pactl exits at once: each
    // retry waits twice as long, up to five minutes, instead of forking
    // every five seconds forever. One that ran a while starts over at 5s.
    property int failures: 0
    property double listeningSince: 0

    function listen() {
        listeningSince = Date.now()
        events.running = true
    }

    function retry() {
        if (Riso.quitting) return
        if (Date.now() - listeningSince > 30000) failures = 0
        revive.interval = Math.min(300000, 5000 * Math.pow(2, failures))
        failures = Math.min(failures + 1, 6)
        revive.start()
    }

    property Connections tools: Connections {
        target: Tools
        function onReadyChanged() { if (Riso.started) root.start() }
    }

    function step(direction) { Riso.tool("riso-volume", [direction]) }

    property Process events: Process {
        stdout: SplitParser {
            onRead: line => { if (/ on (sink|server) /.test(line)) settle.restart() }
        }
        onExited: root.retry()
    }

    property Timer settle: Timer {
        interval: 60
        onTriggered: if (!root.read.running) root.read.running = true
    }
    property Timer revive: Timer { interval: 5000; onTriggered: root.listen() }

    property Process read: Process {
        command: ["sh", "-c", "pactl get-sink-volume @DEFAULT_SINK@ && pactl get-sink-mute @DEFAULT_SINK@"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = /(\d+)%/.exec(this.text)
                if (!m) return
                const v = Number(m[1]) / 100
                const mu = /Mute:\s*yes/i.test(this.text)
                const moved = v !== root.volume || mu !== root.muted
                root.volume = v
                root.muted = mu
                root.available = true
                if (root.primed && moved) Riso.osd("volume", v, mu, "")
                root.primed = true
            }
        }
    }
}
