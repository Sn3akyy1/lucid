pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

Singleton {
    id: root

    // IPC close events can precede the refreshed Hyprland/Wayland models.
    property var closed: ({})

    function normalize(address) {
        const value = String(address || "").trim();
        return value === "" || value.indexOf("0x") === 0 ? value : "0x" + value;
    }

    function isClosed(address) {
        return root.closed[root.normalize(address)] === true;
    }

    function close(address) {
        const key = root.normalize(address);
        if (key === "" || root.closed[key])
            return;
        const next = Object.assign({}, root.closed);
        next[key] = true;
        root.closed = next;
    }

    function opened(address) {
        const key = root.normalize(address);
        if (!root.closed[key])
            return;
        const next = Object.assign({}, root.closed);
        delete next[key];
        root.closed = next;
    }

    function source(toplevel, enabled) {
        if (!enabled || !toplevel || root.isClosed(toplevel.address))
            return null;
        if (toplevel.lastIpcObject && toplevel.lastIpcObject.mapped === false)
            return null;
        return toplevel.wayland || null;
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "closewindow")
                root.close(event.data.split(",")[0]);
            else if (event.name === "openwindow")
                root.opened(event.data.split(",")[0]);
        }
    }
}
