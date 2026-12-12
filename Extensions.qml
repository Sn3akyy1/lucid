pragma Singleton
import QtQuick
import QtQml.Models
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property var enabled: DesktopSettings.plugins.filter(p => p.enabled && !p.error)
    readonly property var commands: root.enabled.reduce((all, p) => all.concat(p.commands || []), [])

    function run(id) {
        const command = root.commands.find(c => c.id === id);
        if (command)
            Quickshell.execDetached(command.argv);
    }

    Component.onCompleted: {
        DesktopSettings.request(["plugins", "list"]);
        DesktopSettings.request(["wallpaper", "list"]);
    }

    Instantiator {
        model: root.enabled.filter(p => p.entry)
        delegate: Loader {
            required property var modelData
            source: modelData.entry
            onStatusChanged: {
                if (status === Loader.Error)
                    console.warn("Lucid plugin failed to load:", modelData.id);
            }
        }
    }

    IpcHandler {
        target: "plugins"
        function reload(): void {
            DesktopSettings.request(["plugins", "list"]);
        }
        function list(): string {
            return JSON.stringify(DesktopSettings.plugins);
        }
    }
}
