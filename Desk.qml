pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// The desk in the scratchpad: a board per screen that comes up with the
// scratchpad (special:special) and holds sticky notes and marker strokes.
// Everything lives in ~/.local/state/lucid/desk.json, one entry per output
// name, so each screen keeps its own board. luciddesk/DeskLayer.qml draws it
Singleton {
    id: root

    readonly property string file: Quickshell.env("HOME") + "/.local/state/lucid/desk.json"
    readonly property string scratchName: "special:special"
    // the mask has a slot per note, see DeskLayer
    readonly property int capacity: 30
    property bool loaded: false
    // output name -> {notes: [...], strokes: [...]}
    property var boards: ({})
    // output name -> the special workspace open on it, "" for none
    property var specials: ({})
    // what the last removal took, for Undo: {screen, kind, item, index}
    property var lastRemoved: null
    property int nextId: 1
    // the note just made, which takes the keys as it appears
    property string freshNote: ""

    signal docMade()

    // the marker, shared by every screen: one pen in the hand
    property string tool: "pen"
    property color penColor: "#e53935"
    property int penSize: 4
    // output name the marker is drawing on, "" while it is put down
    property string drawingOn: ""
    // 0 keeps the dim and blur Settings gives the scratchpad, 1 clears them so
    // what is underneath shows through, to trace over or mark up
    property real seeThrough: 0
    // our own close-and-reopen is under way: its two activespecial events are not news
    property bool relatching: false
    property string relatchOn: ""
    // the knob moved again while one was on its way
    property bool relatchAgain: false

    function hasWindows() {
        const ws = Hyprland.workspaces.values.find((w) => {
            return w.name === root.scratchName;
        });
        return Monitors.windowsOn(ws).length > 0;
    }

    // hyprland reads dim_special and blur.special only as a special workspace
    // opens, into the monitor's own fade (CMonitor::setSpecialWorkspaceVisualState),
    // so a changed value shows nothing until then. the knob closes and reopens the
    // scratchpad in one eval, with its values set for that instant and Settings'
    // given back straight after, so every other special workspace keeps them
    function relatch(name) {
        if (root.relatching) {
            root.relatchAgain = true;
            return ;
        }
        if (root.specials[name] !== root.scratchName || !Hyprland.focusedMonitor || Hyprland.focusedMonitor.name !== name)
            return ;

        const t = root.seeThrough;
        const dim = Math.round(Prefs.specialDim * (1 - t) * 100) / 100;
        const blur = Prefs.specialBlur && t < 0.5;
        const set = (d, b) => {
            return "hl.config({ [\"decoration.dim_special\"] = " + d + ", [\"decoration.blur.special\"] = " + (b ? "true" : "false") + " }) ";
        };
        const flip = "hl.dispatch(hl.dsp.workspace.toggle_special(\"special\")) ";
        root.relatching = true;
        root.relatchOn = name;
        relatchEnd.restart();
        Quickshell.execDetached(["hyprctl", "eval", set(dim, blur) + flip + flip + set(Prefs.specialDim, Prefs.specialBlur)]);
    }

    function relatchDone() {
        relatchEnd.stop();
        root.relatching = false;
        if (root.relatchAgain) {
            root.relatchAgain = false;
            Qt.callLater(() => {
                return root.relatch(root.relatchOn);
            });
        }
    }

    function relatchFocused() {
        backdrop.stop();
        if (Hyprland.focusedMonitor)
            root.relatch(Hyprland.focusedMonitor.name);

    }

    // live while the knob moves over an empty scratchpad; windows in it would
    // play their entrance again on every step, so with windows it waits for the release
    onSeeThroughChanged: {
        saveDelay.restart();
        backdrop.interval = root.hasWindows() ? 600 : 90;
        backdrop.restart();
    }

    readonly property var tones: ["yellow", "rose", "mint", "accent"]

    function shown(name) {
        return Prefs.deskEnabled && root.loaded && root.specials[name] === root.scratchName;
    }

    function board(name) {
        const b = root.boards[name];
        return b ? b : {
            "notes": [],
            "strokes": []
        };
    }

    // notes and open documents, one list: kind "doc" carries a path
    function notesOn(name) {
        return root.board(name).notes;
    }

    function entryOn(name, id) {
        const i = root.noteIndex(name, id);
        return i < 0 ? null : root.notesOn(name)[i];
    }

    function strokesOn(name) {
        return root.board(name).strokes;
    }

    function full(name) {
        return root.notesOn(name).length >= root.capacity;
    }

    // a fresh object each time, or the var never signals
    function put(name, b) {
        const all = Object.assign({}, root.boards);
        all[name] = b;
        root.boards = all;
        saveDelay.restart();
    }

    function withNotes(name, notes) {
        const b = root.board(name);
        root.put(name, {
            "notes": notes,
            "strokes": b.strokes
        });
    }

    function withStrokes(name, strokes) {
        const b = root.board(name);
        root.put(name, {
            "notes": b.notes,
            "strokes": strokes
        });
    }

    function newId(prefix) {
        root.nextId += 1;
        return prefix + root.nextId + "-" + Date.now().toString(36);
    }

    // a paper colour stays light in dark mode too: a sticky note is paper. three
    // are the classic pad colours, told apart at a glance on any palette; the
    // fourth is the wallpaper's own accent
    function hueOf(tone) {
        switch (tone) {
        case "rose":
            return Qt.hsla(345 / 360, 0.75, 0.6, 1);
        case "mint":
            return Qt.hsla(150 / 360, 0.32, 0.5, 1);
        case "accent":
            return Theme.cPrimary;
        }
        return Qt.hsla(48 / 360, 0.85, 0.55, 1);
    }

    function paper(tone) {
        return Theme.containerFill(root.hueOf(tone), 90, 0.35);
    }

    function ink(tone) {
        return Theme.containerFill(root.hueOf(tone), 15);
    }

    // a note with text comes ready-written; an empty one takes the keys as it appears
    function addNote(name, x, y, tone, text) {
        if (root.full(name))
            return "";

        const id = root.newId("n");
        const notes = root.notesOn(name).slice();
        notes.push({
            "id": id,
            "x": Math.round(x),
            "y": Math.round(y),
            "w": Theme.dp(220),
            "h": Theme.dp(200),
            "z": root.topZ(name) + 1,
            "tone": tone || "yellow",
            "text": text || ""
        });
        root.freshNote = text ? "" : id;
        root.withNotes(name, notes);
        return id;
    }

    readonly property string docsHome: root.xdgDocs !== "" ? root.xdgDocs : Quickshell.env("HOME") + "/Documents"
    property string xdgDocs: ""
    // where new documents go and where the drawer lists them from
    readonly property string notesDir: Prefs.deskNotesFolder !== "" ? Prefs.deskNotesFolder : root.docsHome + "/" + I18n.tr("Notes")

    function addDoc(name, path, x, y) {
        if (root.full(name))
            return "";

        for (const n of root.notesOn(name)) {
            if (n.kind === "doc" && n.path === path) {
                root.raise(name, n.id);
                return n.id;
            }
        }
        const id = root.newId("d");
        const notes = root.notesOn(name).slice();
        notes.push({
            "id": id,
            "kind": "doc",
            "path": path,
            "x": Math.round(x),
            "y": Math.round(y),
            "w": Theme.dp(560),
            "h": Theme.dp(620),
            "z": root.topZ(name) + 1
        });
        root.freshNote = id;
        root.withNotes(name, notes);
        return id;
    }

    // a fresh file named for the moment, never over one that is there
    function createDoc(name, x, y) {
        maker.pending = {
            "name": name,
            "x": x,
            "y": y
        };
        const now = new Date();
        const stamp = Qt.formatDateTime(now, "yyyy-MM-dd hh.mm");
        maker.command = ["sh", "-c", 'mkdir -p -- "$1" && f="$1/$2.md" && i=2 && while [ -e "$f" ]; do f="$1/$2 $i.md"; i=$((i+1)); done && : > "$f" && printf %s "$f"', "sh", root.notesDir, I18n.tr("Note") + " " + stamp];
        maker.running = true;
    }

    readonly property string imagesDir: Quickshell.env("HOME") + "/.local/state/lucid/desk-images"
    // the screen whose desk steps aside while a region of it is picked
    property string capturingOn: ""
    // what a tool is busy with, for the drawer to say so: "", "capture", "paste", "qr", "text"
    property string busy: ""
    property string problem: ""

    // a picture on the desk, at most a third of the screen across to begin with
    function addImage(name, path, x, y, w, h) {
        if (root.full(name))
            return "";

        const scale = Math.min(1, Theme.dp(520) / Math.max(1, w));
        const id = root.newId("i");
        const notes = root.notesOn(name).slice();
        notes.push({
            "id": id,
            "kind": "image",
            "path": path,
            "x": Math.round(x),
            "y": Math.round(y),
            "w": Math.round(w * scale),
            "h": Math.round(h * scale),
            "z": root.topZ(name) + 1
        });
        root.withNotes(name, notes);
        return id;
    }

    function addTextNote(name, text, x, y) {
        return root.addNote(name, x, y, "yellow", text);
    }

    function stamp() {
        return Qt.formatDateTime(new Date(), "yyyyMMdd-hhmmss-zzz");
    }

    // a sh script whose last line out is "<path> <w> <h>"; the picture lands at x, y
    function runForImage(kind, name, x, y, script, args) {
        if (root.busy !== "")
            return ;

        root.problem = "";
        root.busy = kind;
        imager.pending = {
            "name": name,
            "x": x,
            "y": y,
            "kind": kind
        };
        imager.command = ["sh", "-c", 'set -e; mkdir -p -- "$1"; ' + script + '; printf "%s %s\\n" "$f" "$(magick identify -format "%w %h" "$f[0]")"', "sh", root.imagesDir].concat(args || []);
        imager.running = true;
    }

    // a region of the screen, the desk out of the way while it is picked
    function capture(name, x, y) {
        root.capturingOn = name;
        root.runForImage("capture", name, x, y, 'g=$(slurp -d) || exit 3; f="$1/shot-$2.png"; grim -g "$g" "$f"', [root.stamp()]);
    }

    // whatever was copied last: a picture comes as one, text as a note
    function paste(name, x, y) {
        if (root.busy !== "")
            return ;

        root.problem = "";
        root.busy = "paste";
        paster.pending = {
            "name": name,
            "x": x,
            "y": y
        };
        paster.command = ["sh", "-c", 't=$(wl-paste --list-types 2>/dev/null) || exit 4; if printf %s "$t" | grep -q "^image/"; then mkdir -p -- "$1"; f="$1/paste-$2.png"; wl-paste --type image/png > "$f" 2>/dev/null || wl-paste --type "$(printf %s "$t" | grep "^image/" | head -n1)" | magick - "$f"; printf "image %s %s\\n" "$f" "$(magick identify -format "%w %h" "$f[0]")"; else printf "text\\n"; wl-paste --no-newline --type text 2>/dev/null | head -c 20000; fi', "sh", root.imagesDir, root.stamp()];
        paster.running = true;
    }

    function makeQr(name, text, x, y) {
        root.runForImage("qr", name, x, y, 'f="$1/qr-$2.png"; printf %s "$3" | qrencode -o "$f" -s 8 -m 2 -l M', [root.stamp(), text]);
    }

    // the words in a picture, as a note beside it and on the clipboard
    function readText(name, id) {
        const e = root.entryOn(name, id);
        if (!e || root.busy !== "")
            return ;

        root.problem = "";
        root.busy = "text";
        reader.pending = {
            "name": name,
            "x": e.x + e.w + Theme.dp(16),
            "y": e.y
        };
        reader.command = ["sh", "-c", 'tesseract "$1" - -l "$2" 2>/dev/null', "sh", e.path, Prefs.shotOcrLang || "eng"];
        reader.running = true;
    }

    function noteIndex(name, id) {
        const notes = root.notesOn(name);
        for (let i = 0; i < notes.length; i++) {
            if (notes[i].id === id)
                return i;

        }
        return -1;
    }

    function setNote(name, id, changes) {
        const i = root.noteIndex(name, id);
        if (i < 0)
            return ;

        const notes = root.notesOn(name).slice();
        const n = Object.assign({}, notes[i]);
        let dirty = false;
        for (const k in changes) {
            if (n[k] !== changes[k]) {
                n[k] = changes[k];
                dirty = true;
            }
        }
        if (!dirty)
            return ;

        notes[i] = n;
        root.withNotes(name, notes);
    }

    function topZ(name) {
        let z = 0;
        for (const n of root.notesOn(name)) z = Math.max(z, n.z || 0)
        return z;
    }

    // by z, not by moving it in the list: a moved entry would rebuild the note
    // and take the keys from it
    function raise(name, id) {
        const i = root.noteIndex(name, id);
        if (i < 0)
            return ;

        const top = root.topZ(name);
        const z = root.notesOn(name)[i].z || 0;
        if (z === top && root.notesOn(name).filter((n) => {
            return (n.z || 0) === top;
        }).length === 1)
            return ;

        root.setNote(name, id, {
            "z": top + 1
        });
    }

    function removeNote(name, id) {
        const i = root.noteIndex(name, id);
        if (i < 0)
            return ;

        const notes = root.notesOn(name).slice();
        const gone = notes.splice(i, 1)[0];
        // an empty note is not worth an Undo; a document or picture only leaves the desk, its file stays
        root.lastRemoved = !gone.kind && String(gone.text || "").trim() === "" ? null : {
            "screen": name,
            "kind": "note",
            "item": gone,
            "index": i
        };
        root.withNotes(name, notes);
    }

    // what the marker did on each screen, newest last, so its Undo walks back
    // through drawing, erasing and clearing alike
    property var inkSteps: ({})

    function pushInk(name, step) {
        const all = Object.assign({}, root.inkSteps);
        all[name] = (all[name] || []).concat([step]).slice(-100);
        root.inkSteps = all;
    }

    function canUndoInk(name) {
        return (root.inkSteps[name] || []).length > 0;
    }

    function addStroke(name, stroke) {
        const strokes = root.strokesOn(name).slice();
        strokes.push(stroke);
        root.withStrokes(name, strokes);
        root.pushInk(name, {
            "op": "add",
            "id": stroke.id
        });
    }

    function removeStroke(name, id) {
        const strokes = root.strokesOn(name).slice();
        for (let i = 0; i < strokes.length; i++) {
            if (strokes[i].id === id) {
                const gone = strokes.splice(i, 1)[0];
                root.withStrokes(name, strokes);
                root.pushInk(name, {
                    "op": "erase",
                    "item": gone,
                    "index": i
                });
                return ;
            }
        }
    }

    function clearStrokes(name) {
        const strokes = root.strokesOn(name);
        if (strokes.length === 0)
            return ;

        root.withStrokes(name, []);
        root.pushInk(name, {
            "op": "clear",
            "items": strokes
        });
        root.lastRemoved = {
            "screen": name,
            "kind": "strokes"
        };
    }

    function undoInk(name) {
        const steps = (root.inkSteps[name] || []).slice();
        const step = steps.pop();
        if (!step)
            return ;

        const all = Object.assign({}, root.inkSteps);
        all[name] = steps;
        root.inkSteps = all;
        const strokes = root.strokesOn(name).slice();
        if (step.op === "add") {
            root.withStrokes(name, strokes.filter((s) => {
                return s.id !== step.id;
            }));
        } else if (step.op === "erase") {
            strokes.splice(Math.min(step.index, strokes.length), 0, step.item);
            root.withStrokes(name, strokes);
        } else if (step.op === "clear") {
            root.withStrokes(name, step.items.concat(strokes));
        }
    }

    function undoRemove() {
        const r = root.lastRemoved;
        if (!r)
            return ;

        root.lastRemoved = null;
        if (r.kind === "note") {
            const notes = root.notesOn(r.screen).slice();
            notes.splice(Math.min(r.index, notes.length), 0, r.item);
            root.withNotes(r.screen, notes);
        } else if (r.kind === "strokes") {
            root.undoInk(r.screen);
        }
    }

    function close() {
        root.drawingOn = "";
        Hyprland.dispatch("hl.dsp.workspace.toggle_special(\"special\")");
    }

    function readSpecials() {
        const out = {};
        for (const m of Hyprland.monitors.values) {
            const s = m.lastIpcObject && m.lastIpcObject.specialWorkspace;
            out[m.name] = s && s.name ? s.name : "";
        }
        root.specials = out;
    }

    function restore(raw) {
        try {
            const data = JSON.parse(raw);
            root.boards = data && typeof data.boards === "object" && data.boards !== null ? data.boards : {};
            root.nextId = data && typeof data.nextId === "number" ? data.nextId : 1;
            root.seeThrough = data && typeof data.seeThrough === "number" ? Math.max(0, Math.min(1, data.seeThrough)) : 0;
            if (data && data.pen) {
                root.tool = data.pen.tool || "pen";
                root.penColor = data.pen.color || "#e53935";
                root.penSize = data.pen.size || 4;
            }
        } catch (e) {
            root.boards = {};
        }
        root.loaded = true;
    }

    function serialise() {
        return JSON.stringify({
            "nextId": root.nextId,
            "seeThrough": root.seeThrough,
            "pen": {
                "tool": root.tool,
                "color": String(root.penColor),
                "size": root.penSize
            },
            "boards": root.boards
        });
    }

    Component.onCompleted: {
        root.readSpecials();
        Quickshell.execDetached(["mkdir", "-p", Quickshell.env("HOME") + "/.local/state/lucid"]);
    }
    onToolChanged: saveDelay.restart()
    onPenColorChanged: saveDelay.restart()
    onPenSizeChanged: saveDelay.restart()

    // the marker is put down when its screen's board goes away
    onSpecialsChanged: {
        if (root.drawingOn !== "" && root.specials[root.drawingOn] !== root.scratchName)
            root.drawingOn = "";

    }

    Connections {
        function onRawEvent(event) {
            const n = event.name;
            if (n === "activespecial" || n === "activespecialv2") {
                const parts = String(event.data).split(",");
                const mon = parts[parts.length - 1];
                const name = n === "activespecial" ? parts[0] : parts[1];
                // the reopen is the second half of our own close-and-reopen
                if (root.relatching) {
                    if (n === "activespecialv2" && name === root.scratchName && mon === root.relatchOn)
                        root.relatchDone();

                    return ;
                }
                const was = root.specials[mon];
                const next = Object.assign({}, root.specials);
                next[mon] = name;
                root.specials = next;
                // a desk coming up with the knob turned takes its values now
                if (n === "activespecial" && name === root.scratchName && was !== name && root.seeThrough > 0 && Prefs.deskEnabled)
                    Qt.callLater(() => {
                    return root.relatch(mon);
                });

            } else if (n === "monitoraddedv2" || n === "monitorremovedv2") {
                Qt.callLater(root.readSpecials);
            }
        }

        target: Hyprland
    }

    Process {
        id: imager

        property var pending: null

        onExited: (code) => {
            if (code !== 0 && imager.pending) {
                // 3 is slurp put away with Esc: nothing to say
                if (code !== 3)
                    root.problem = imager.pending.kind === "qr" ? I18n.tr("Couldn't make the QR code: is qrencode installed?") : I18n.tr("Couldn't take the picture: are grim and slurp installed?");

                imager.pending = null;
                root.busy = "";
                root.capturingOn = "";
            }
        }

        stdout: StdioCollector {
            onStreamFinished: {
                const p = imager.pending;
                imager.pending = null;
                root.busy = "";
                root.capturingOn = "";
                const m = /^(.*) (\d+) (\d+)$/.exec(this.text.trim().split("\n").pop() || "");
                if (p && m)
                    root.addImage(p.name, m[1], p.x, p.y, Number(m[2]), Number(m[3]));

            }
        }

    }

    Process {
        id: paster

        property var pending: null

        onExited: (code) => {
            if (code !== 0 && paster.pending) {
                root.problem = I18n.tr("The clipboard is empty");
                paster.pending = null;
                root.busy = "";
            }
        }

        stdout: StdioCollector {
            onStreamFinished: {
                const p = paster.pending;
                paster.pending = null;
                root.busy = "";
                if (!p)
                    return ;

                const out = this.text;
                const nl = out.indexOf("\n");
                const head = nl < 0 ? out : out.substring(0, nl);
                if (head.indexOf("image ") === 0) {
                    const m = /^image (.*) (\d+) (\d+)$/.exec(head);
                    if (m)
                        root.addImage(p.name, m[1], p.x, p.y, Number(m[2]), Number(m[3]));

                } else {
                    const text = out.substring(nl + 1);
                    if (text.trim() === "")
                        root.problem = I18n.tr("The clipboard is empty");
                    else
                        root.addTextNote(p.name, text, p.x, p.y);
                }
            }
        }

    }

    Process {
        id: reader

        property var pending: null

        onExited: (code) => {
            if (code !== 0 && reader.pending) {
                root.problem = I18n.tr("Couldn't read the picture: is tesseract installed?");
                reader.pending = null;
                root.busy = "";
            }
        }

        stdout: StdioCollector {
            onStreamFinished: {
                const p = reader.pending;
                reader.pending = null;
                root.busy = "";
                if (!p)
                    return ;

                const text = this.text.replace(/\f/g, "").replace(/\n{3,}/g, "\n\n").trim();
                if (text === "") {
                    root.problem = I18n.tr("No text found in the picture");
                    return ;
                }
                root.addTextNote(p.name, text, p.x, p.y);
                Quickshell.execDetached(["wl-copy", "--", text]);
            }
        }

    }

    Process {
        id: maker

        property var pending: null

        stdout: StdioCollector {
            onStreamFinished: {
                const path = this.text.trim();
                const p = maker.pending;
                maker.pending = null;
                if (p && path !== "") {
                    root.addDoc(p.name, path, p.x, p.y);
                    root.docMade();
                }

            }
        }

    }

    Process {
        running: true
        command: ["xdg-user-dir", "DOCUMENTS"]

        stdout: StdioCollector {
            onStreamFinished: {
                const dir = this.text.trim();
                // xdg-user-dir answers $HOME when the folder was never set up
                if (dir !== "" && dir !== Quickshell.env("HOME"))
                    root.xdgDocs = dir;

            }
        }

    }

    Timer {
        id: backdrop

        interval: 90
        onTriggered: root.relatchFocused()
    }

    Timer {
        id: relatchEnd

        interval: 2000
        onTriggered: root.relatchDone()
    }

    Timer {
        id: saveDelay

        interval: 400
        onTriggered: {
            if (root.loaded)
                store.setText(root.serialise());

        }
    }

    FileView {
        id: store

        path: root.file
        blockLoading: true
        printErrors: false
        atomicWrites: true
        onLoaded: {
            if (!root.loaded)
                root.restore(text());

        }
        onLoadFailed: root.restore("{}")
    }

}
