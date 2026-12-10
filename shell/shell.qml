//@ pragma ShellId risograph

// Risograph: the shell. Per screen, the desk (wallpaper, window shadows,
// title card) and the bar; once, the notifications, the messages, the
// panels and the lock. `riso` talks to it over IPC (target "riso"); sway
// key bindings reach it as `nop riso …` without starting a process.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.bar
import qs.desk
import qs.notices
import qs.osd
import qs.panels
import qs.lock

ShellRoot {
    Variants {
        model: Quickshell.screens
        delegate: Component {
            Scope {
                id: screen
                required property var modelData
                Desk {
                    modelData: screen.modelData
                }
                Bar {
                    modelData: screen.modelData
                }
            }
        }
    }

    Notices {}
    Osd {}
    Owned {}
    PanelHost {}
    Lock {}

    // The launcher's apps, read now rather than when it first opens.
    Component.onCompleted: Apps.refresh()

    // bindsym … nop riso <panel>
    Connections {
        target: Sway
        function onCommand(args) {
            Ui.toggle(args[0]);
        }
    }

    // riso … → qs ipc call riso <function> <args>
    IpcHandler {
        target: "riso"

        function ping(): string {
            return "pong";
        }
        function open(panel: string): void {
            Ui.toggle(panel);
        }
        function launch(text: string): void {
            Ui.launcherSeed = text;
            Ui.open("launcher");
        }
        function close(): void {
            Ui.close();
        }
        function lock(): void {
            Session.lock();
        }
        function osd(kind: string, label: string, value: string): void {
            Ui.osd(kind, label, value);
        }
    }
}
