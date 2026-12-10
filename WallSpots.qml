pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Clocks drawn straight onto the wallpaper (minimal, poster) moved to where
// they read: lucidwidgets/wallpaper-spots.py finds the place, this moves the
// card there. It runs when such a clock is added, when its menu asks, and with
// "Follow the wallpaper" on, each time the wallpaper changes. A clock left on
// the automatic colour may also swap white figures for dark ones
Singleton {
    id: root

    readonly property var variants: ["minimal", "poster"]
    readonly property string lightInk: "#ffffff"
    readonly property string darkInk: "#1b1b1b"
    readonly property string script: Quickshell.shellPath("lucidwidgets/wallpaper-spots.py")
    // the video while it plays, else the picture awww holds
    readonly property string wallpaper: LiveWall.wanted ? LiveWall.video : LiveWall.picture
    // uid -> {x, y, ink} from before the last move, for "Put it back"
    property var before: ({})
    property var queue: []
    property var job: null
    readonly property string busyUid: root.job ? root.job.uid : ""
    // the wallpaper the shell started with is not a change
    property bool armed: false

    signal notice(string icon, string text, bool warn)

    function handles(typeId, variantId) {
        return typeId === "clock" && root.variants.indexOf(variantId) >= 0;
    }

    // why: "added", "asked" or "wallpaper"
    function find(uid, why) {
        if (root.queue.some((j) => {
            return j.uid === uid;
        }) || root.busyUid === uid)
            return ;

        root.queue = root.queue.concat([{
            "uid": uid,
            "why": why
        }]);
        root.next();
    }

    function canPutBack(uid) {
        return root.before[uid] !== undefined;
    }

    function putBack(uid) {
        const was = root.before[uid];
        if (!was)
            return ;

        root.forget(uid);
        Widgets.placeAt(uid, was.x, was.y, {
            "wallInk": was.ink
        });
    }

    // a card the user moved by hand has no earlier spot to go back to
    function forget(uid) {
        if (root.before[uid] === undefined)
            return ;

        const b = Object.assign({}, root.before);
        delete b[uid];
        root.before = b;
    }

    function next() {
        if (root.job !== null || root.queue.length === 0)
            return ;

        const q = root.queue.slice();
        const j = q.shift();
        root.queue = q;
        const plan = root.planFor(j);
        if (plan === null) {
            Qt.callLater(root.next);
            return ;
        }
        root.job = plan;
        finder.command = plan.command;
        finder.running = true;
        watchdog.restart();
    }

    // the card's own box, as WidgetFrame draws it
    function boxOf(e) {
        const k = Widgets.sizeScale(e.wtype, e.wvariant);
        return {
            "x": e.wx,
            "y": e.wy,
            "w": Math.round(Math.round(e.bw * k) * e.zoom),
            "h": Math.round(Math.round(e.bh * k) * e.zoom)
        };
    }

    // a set colour is kept; only the automatic one may turn dark
    function inkOf(e, opts) {
        const tone = opts.tone;
        if (e.wvariant === "minimal" || tone === undefined || tone === "" || tone === "auto")
            return {
                "free": true,
                "ink": opts.wallInk === "dark" ? root.darkInk : root.lightInk
            };

        const accents = {
            "primary": Theme.primary,
            "secondary": Theme.secondary,
            "tertiary": Theme.tertiary
        };
        return {
            "free": false,
            "ink": String(accents[tone] !== undefined ? accents[tone] : Theme.accent)
        };
    }

    function planFor(j) {
        const i = Widgets.indexOf(j.uid);
        if (i < 0 || root.wallpaper === "")
            return null;

        const e = Widgets.model.get(i);
        if (e.closing || !root.handles(e.wtype, e.wvariant))
            return null;

        const scr = Widgets.screenNamed(e.screenName);
        if (!scr)
            return null;

        const opts = JSON.parse(e.optsJson);
        const ink = root.inkOf(e, opts);
        const box = root.boxOf(e);
        const cmd = ["python3", root.script, "place", root.wallpaper, Math.round(scr.width) + "x" + Math.round(scr.height), "--size", box.w + "," + box.h, "--ink", ink.ink, "--reserve", "0," + Math.round(Widgets.spawnTop) + ",0," + Math.round(Widgets.spawnBottom), "--margin", "28", "--gap", "18"];
        for (let k = 0; k < Widgets.model.count; k++) {
            const o = Widgets.model.get(k);
            if (o.uid === e.uid || o.closing || !Widgets.isOnScreen(o, scr.name))
                continue;

            const b = root.boxOf(o);
            cmd.push("--avoid", b.x + "," + b.y + "," + b.w + "," + b.h);
        }
        // a change of wallpaper leaves the clock be when where it is still reads
        if (j.why === "wallpaper")
            cmd.push("--from", e.wx + "," + e.wy);

        return {
            "uid": j.uid,
            "why": j.why,
            "free": ink.free,
            "inkWas": opts.wallInk || "",
            "x": e.wx,
            "y": e.wy,
            "command": cmd
        };
    }

    function finish(code, out, err) {
        const j = root.job;
        root.job = null;
        watchdog.stop();
        Qt.callLater(root.next);
        if (j === null || Widgets.indexOf(j.uid) < 0)
            return ;

        if (code === 2) {
            if (j.why !== "added")
                root.notice("wallpaper", I18n.tr("No free spot for the clock on this screen"), true);

            return ;
        }
        let res = null;
        try {
            res = JSON.parse(out);
        } catch (e) {
            res = null;
        }
        if (code !== 0 || res === null) {
            console.warn("wallpaper-spots:", code, err);
            if (j.why === "asked")
                root.notice("wallpaper", I18n.tr("Couldn't read the wallpaper"), true);

            return ;
        }
        const spot = (j.free && res.alt) ? res.alt : res;
        const ink = j.free ? (spot.ink === root.darkInk ? "dark" : "") : j.inkWas;
        const same = spot.x === j.x && spot.y === j.y && ink === j.inkWas;
        if (same) {
            if (j.why === "asked")
                root.notice("wallpaper", I18n.tr("The clock is already where it reads best"), false);

            return ;
        }
        if (j.why !== "added") {
            const b = Object.assign({}, root.before);
            b[j.uid] = {
                "x": j.x,
                "y": j.y,
                "ink": j.inkWas
            };
            root.before = b;
        }
        Widgets.placeAt(j.uid, spot.x, spot.y, {
            "wallInk": ink
        });
        if (j.why === "wallpaper")
            root.notice("wallpaper", I18n.tr("Clock moved to read on this wallpaper"), false);

    }

    function followAll() {
        for (let i = 0; i < Widgets.model.count; i++) {
            const e = Widgets.model.get(i);
            if (e.closing || e.pinned || !root.handles(e.wtype, e.wvariant))
                continue;

            if (JSON.parse(e.optsJson).followWall === true)
                root.find(e.uid, "wallpaper");

        }
    }

    // set-wallpaper.sh writes the picture, then the colours a moment later; a
    // clock in a set colour is judged in the new one
    onWallpaperChanged: {
        if (root.armed && root.wallpaper !== "")
            settle.restart();

    }

    Timer {
        id: settle

        interval: 2500
        onTriggered: root.followAll()
    }

    Timer {
        interval: 5000
        running: Widgets.loaded && LiveWall.loaded
        onTriggered: root.armed = true
    }

    // python missing or the script stuck: the queue still moves on
    Timer {
        id: watchdog

        interval: 30000
        onTriggered: {
            console.warn("wallpaper-spots: no answer for", root.busyUid);
            finder.running = false;
            root.job = null;
            root.next();
        }
    }

    // the exit can land before the answer is read through, so both are waited for
    Process {
        id: finder

        property int code: -1
        property bool read: false

        function settled() {
            if (finder.code >= 0 && finder.read)
                root.finish(finder.code, answer.text, complaint.text);

        }

        onStarted: {
            finder.code = -1;
            finder.read = false;
        }
        onExited: (code) => {
            finder.code = code;
            finder.settled();
        }

        stdout: StdioCollector {
            id: answer

            onStreamFinished: {
                finder.read = true;
                finder.settled();
            }
        }

        stderr: StdioCollector {
            id: complaint
        }

    }

}
