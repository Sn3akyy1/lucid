pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// the fonts someone put in ~/.local/share/fonts. qt reads that folder only when
// it starts, so each file is loaded here too: the picker lists it and the shell
// draws with it as soon as it is chosen, without a restart
Singleton {
    id: root

    readonly property string helper: Quickshell.shellPath("lucidprefs/fonttool.py")
    property var files: []
    // family -> the file it was loaded from, only for the ones qt could open
    property var loaded: ({
    })
    readonly property var families: {
        var out = [];
        for (var f in root.loaded)
            out.push(f);

        out.sort(byName);
        return out;
    }

    function byName(a, b) {
        var x = a.toLowerCase(), y = b.toLowerCase();
        return x < y ? -1 : (x > y ? 1 : 0);
    }

    // every family a picker may offer: what qt read at start, plus the files added since
    function all() {
        var known = Qt.fontFamilies();
        var seen = {};
        for (var i = 0; i < known.length; i++)
            seen[known[i]] = true;

        var out = known.slice();
        for (var k = 0; k < root.families.length; k++) if (!seen[root.families[k]])
            out.push(root.families[k]);

        out.sort(byName);
        return out;
    }

    function learn(path, family) {
        if (family === "" || root.loaded[family] === path)
            return;

        // a new object each time: everything reading loaded is bound to the value
        var next = {
        };
        for (var f in root.loaded)
            next[f] = root.loaded[f];

        next[family] = path;
        root.loaded = next;
    }

    function refresh() {
        list.running = false;
        list.running = true;
    }

    Component.onCompleted: root.refresh()

    Process {
        id: list

        command: ["python3", root.helper, "list"]

        stdout: StdioCollector {
            onStreamFinished: {
                var paths = [];
                try {
                    paths = JSON.parse(this.text.trim() || "{}").fonts || [];
                } catch (e) {
                    return ;
                }
                // a family whose file is gone stops being offered
                var there = {
                };
                for (var i = 0; i < paths.length; i++)
                    there[paths[i]] = true;

                var next = {
                };
                for (var f in root.loaded) if (there[root.loaded[f]])
                    next[f] = root.loaded[f];

                root.loaded = next;
                root.files = paths;
            }
        }

    }

    Instantiator {
        model: root.files

        delegate: FontLoader {
            required property string modelData

            source: "file://" + encodeURI(modelData).replace(/#/g, "%23")
            onStatusChanged: {
                if (status === FontLoader.Ready)
                    root.learn(modelData, name);
            }
        }

    }

}
