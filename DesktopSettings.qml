pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var roles: []
    property var wallpapers: ({})
    property var wallpaperFits: ({})
    property var plugins: []
    property string error: ""
    property var queue: []
    property bool working: false
    readonly property bool busy: root.working || queue.length > 0
    Component.onCompleted: root.request(["wallpaper", "list"])

    function request(args) {
        root.queue = root.queue.concat([args]);
        root.next();
    }

    function next() {
        if (root.working || root.queue.length === 0)
            return;
        root.working = true;
        const args = root.queue[0];
        root.queue = root.queue.slice(1);
        worker.command = ["python3", Qt.resolvedUrl("lucidprefs/desktoptools.py").toString().replace("file://", "")].concat(args);
        worker.running = true;
    }

    Process {
        id: worker
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    root.error = result.ok ? "" : result.error;
                    if (result.roles !== undefined)
                        root.roles = result.roles;
                    if (result.rules !== undefined)
                        root.wallpapers = result.rules;
                    if (result.fits !== undefined)
                        root.wallpaperFits = result.fits;
                    if (result.plugins !== undefined)
                        root.plugins = result.plugins;
                } catch (e) {
                    root.error = String(e);
                }
            }
        }
        onExited: {
            root.working = false;
            Qt.callLater(root.next);
        }
    }
}
