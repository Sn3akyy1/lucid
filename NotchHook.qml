pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Connection-owned bar slots. No client means no item and no layout change.
Singleton {
    id: hook

    readonly property string path: Quickshell.env("XDG_RUNTIME_DIR") ? Quickshell.env("XDG_RUNTIME_DIR") + "/lucid-notch.sock" : ""
    property var entries: []
    property var peers: []
    property int serial: 0

    function validate(args, previous) {
        if (!args || typeof args !== "object" || Array.isArray(args))
            throw new Error("args must be an object");
        const allowed = ["id", "text", "icon", "zone", "index", "before", "after", "screen", "width", "progress", "enabled"];
        for (const key of Object.keys(args)) {
            if (allowed.indexOf(key) < 0)
                throw new Error("Unknown field: " + key);
        }
        const row = Object.assign({text: "", icon: "", zone: "right", index: -1, before: "", after: "", screen: "", width: 0, progress: -1, enabled: true}, previous || {}, args);
        if (typeof row.id !== "string" || !/^[A-Za-z0-9][A-Za-z0-9_.:-]{0,63}$/.test(row.id))
            throw new Error("id must be 1-64 letters, digits, dots, colons, underscores or hyphens");
        for (const field of ["text", "icon", "before", "after", "screen"]) {
            if (typeof row[field] !== "string" || row[field].length > (field === "text" ? 256 : 128) || /[\x00-\x1f]/.test(row[field]))
                throw new Error("Invalid " + field);
        }
        if (["left", "center", "right"].indexOf(row.zone) < 0)
            throw new Error("zone must be left, center or right");
        if (row.before && row.after)
            throw new Error("Choose before or after, not both");
        if (!Number.isInteger(row.index) || row.index < -1 || row.index > 64)
            throw new Error("index must be -1 or an integer from 0 to 64");
        if (typeof row.width !== "number" || !isFinite(row.width) || (row.width !== 0 && (row.width < 24 || row.width > 600)))
            throw new Error("width must be 0 (automatic) or 24-600");
        if (typeof row.progress !== "number" || !isFinite(row.progress) || (row.progress !== -1 && (row.progress < 0 || row.progress > 1)))
            throw new Error("progress must be -1 (hidden) or 0-1");
        if (typeof row.enabled !== "boolean")
            throw new Error("enabled must be a boolean");
        return row;
    }

    function send(peer, message) {
        if (!peer || !peer.connected)
            return;
        try {
            peer.write(JSON.stringify(message) + "\n");
            peer.flush();
        } catch (e) { }
    }

    function join(peer) {
        if (peer.notchOwner)
            return;
        if (hook.peers.length >= 32) {
            peer.connected = false;
            return;
        }
        hook.serial++;
        peer.notchOwner = "p" + hook.serial;
        hook.peers = hook.peers.concat([peer]);
        hook.send(peer, {event: "ready", version: 1});
    }

    function leave(peer) {
        const owner = peer.notchOwner;
        if (!owner)
            return;
        hook.entries = hook.entries.filter(row => row.owner !== owner);
        hook.peers = hook.peers.filter(item => item !== peer);
        peer.notchOwner = "";
    }

    function run(peer, op, args) {
        const owner = peer.notchOwner;
        if (!owner)
            throw new Error("Connection is not registered");
        if (op === "ping")
            return {version: 1};
        if (op === "list")
            return hook.entries.filter(row => row.owner === owner).map(row => Object.assign({}, row));
        if (!args || typeof args !== "object" || Array.isArray(args) || typeof args.id !== "string")
            throw new Error("args.id is required");
        const index = hook.entries.findIndex(row => row.owner === owner && row.id === args.id);
        if (op === "close") {
            if (index >= 0)
                hook.entries = hook.entries.filter((row, at) => at !== index);
            return {id: args.id};
        }
        if (op !== "open" && op !== "update")
            throw new Error("Unknown operation: " + op);
        if (op === "update" && index < 0)
            throw new Error("Notch is not open on this connection");
        if (index < 0 && (hook.entries.length >= 64 || hook.entries.filter(row => row.owner === owner).length >= 8))
            throw new Error("Notch limit reached");
        const row = hook.validate(args, op === "update" ? hook.entries[index] : null);
        row.owner = owner;
        row.key = "notch:" + owner + ":" + row.id;
        const next = hook.entries.slice();
        if (index < 0)
            next.push(row);
        else
            next[index] = row;
        hook.entries = next;
        return {id: row.id, key: row.key};
    }

    function handle(peer, text) {
        let request;
        try {
            if (text.length > 8192)
                throw new Error("Message exceeds 8192 characters");
            request = JSON.parse(text);
            if (!request || typeof request !== "object" || Array.isArray(request) || typeof request.op !== "string")
                throw new Error("Expected an operation object");
            const data = hook.run(peer, request.op, request.args || {});
            hook.send(peer, {rid: request.rid === undefined ? null : request.rid, ok: true, data: data});
        } catch (e) {
            hook.send(peer, {rid: request && request.rid !== undefined ? request.rid : null, ok: false, error: String(e)});
        }
    }

    function rowsFor(screen, primary) {
        return hook.entries.filter(row => row.screen ? row.screen === screen : primary);
    }

    // Project runtime slots into a copy; applications never write bar preferences.
    function project(groups, entries) {
        const out = {left: groups.left.slice(), center: groups.center.slice(), right: groups.right.slice()};
        const after = {};
        for (const row of entries) {
            let zone = row.zone;
            let anchor = row.before || row.after;
            if (anchor) {
                const found = ["left", "center", "right"].find(side => out[side].indexOf(anchor) >= 0);
                if (found)
                    zone = found;
                else
                    anchor = "";
            }
            const list = out[zone];
            let at = row.index < 0 ? list.length : Math.min(row.index, list.length);
            if (anchor) {
                const previous = row.after ? after[anchor] : "";
                at = list.indexOf(previous || anchor) + (row.after ? 1 : 0);
                if (row.after)
                    after[anchor] = row.key;
            }
            list.splice(at, 0, row.key);
        }
        return out;
    }

    function clicked(key, button) {
        const row = hook.entries.find(item => item.key === key);
        if (!row || !row.enabled)
            return;
        const peer = hook.peers.find(item => item.notchOwner === row.owner);
        hook.send(peer, {event: "click", id: row.id, button: button});
    }

    SocketServer {
        active: hook.path !== ""
        path: hook.path
        handler: Socket {
            id: peer
            property string notchOwner: ""
            onConnectedChanged: {
                if (connected) hook.join(peer);
                else hook.leave(peer);
            }
            Component.onDestruction: hook.leave(peer)
            parser: SplitParser {
                onRead: text => hook.handle(peer, text)
            }
        }
    }

    IpcHandler {
        target: "notch"
        function endpoint(): string { return hook.path; }
        function status(): string { return JSON.stringify({version: 1, connections: hook.peers.length, notches: hook.entries.length}); }
    }
}
