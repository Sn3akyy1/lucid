import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
pragma Singleton

// the displays page and what it reaches: per-output rules in lucid-monitors.lua
// for modules/monitors.lua, and which output the shell sits on
Singleton {
    id: root

    // hyprland's windows, without the ghosts quickshell keeps. a window list asked
    // for just before a window closes can be answered after the close: quickshell
    // then makes the closed window again and, as a re-read never drops one, holds it
    // until a restart (seen 2026-12-01: Settings closed on a workspace kept it "in
    // use"). a real window has its wayland handle; an x11 one may not, and says so
    readonly property var windows: Hyprland.toplevels.values.filter((t) => {
        return root.isWindow(t);
    })

    function isWindow(t) {
        return !!t && (t.wayland !== null || (!!t.lastIpcObject && t.lastIpcObject.xwayland === true));
    }

    // the real windows on a workspace
    function windowsOn(ws) {
        return ws && ws.toplevels ? ws.toplevels.values.filter((t) => {
            return root.isWindow(t);
        }) : [];
    }

    readonly property string dataPath: Quickshell.env("HOME") + "/.config/hypr/lucid-monitors.lua"
    readonly property string modulePath: Quickshell.env("HOME") + "/.config/hypr/modules/monitors.lua"

    // ---- live outputs -----------------------------------------------------
    property bool probed: false
    property var outputs: []

    // a description outlives the port it was plugged into, so it is the key
    function keyFor(name, description) {
        const d = String(description || "").trim();
        return d !== "" ? "desc:" + d : String(name);
    }

    function parseMode(s) {
        const m = String(s).match(/^(\d+)x(\d+)@([\d.]+)Hz$/);
        if (!m)
            return null;

        return {
            "w": parseInt(m[1], 10),
            "h": parseInt(m[2], 10),
            "hz": parseFloat(m[3]),
            "res": m[1] + "x" + m[2],
            "key": m[1] + "x" + m[2] + "@" + m[3]
        };
    }

    function output(key) {
        return root.outputs.find((o) => {
            return o.key === key;
        }) || null;
    }

    readonly property var keys: root.outputs.map((o) => {
        return o.key;
    })
    readonly property int liveCount: root.outputs.length
    // an output the page may not switch off, because it is the last one left
    readonly property int onCount: root.outputs.filter((o) => {
        return root.isOn(o.key);
    }).length

    function probe() {
        probeProc.running = false;
        probeProc.running = true;
    }

    Process {
        id: probeProc

        running: true
        command: ["hyprctl", "monitors", "all", "-j"]

        stdout: StdioCollector {
            onStreamFinished: {
                let list = [];
                try {
                    for (const m of JSON.parse(this.text)) {
                        const modes = [];
                        for (const s of m.availableModes || []) {
                            const p = root.parseMode(s);
                            if (p && !modes.some((x) => {
                                return x.key === p.key;
                            }))
                                modes.push(p);

                        }
                        modes.sort((a, b) => {
                            return b.w * b.h - a.w * a.h || b.hz - a.hz;
                        });
                        list.push({
                            "name": String(m.name || ""),
                            "description": String(m.description || ""),
                            "key": root.keyFor(m.name, m.description),
                            "make": String(m.make || ""),
                            "model": String(m.model || ""),
                            "width": m.width || 0,
                            "height": m.height || 0,
                            "refresh": m.refreshRate || 0,
                            "x": m.x || 0,
                            "y": m.y || 0,
                            "scale": m.scale || 1,
                            "transform": m.transform || 0,
                            "vrr": m.vrr === true,
                            "disabled": m.disabled === true,
                            "focused": m.focused === true,
                            "mirrorOf": m.mirrorOf === "none" ? "" : String(m.mirrorOf || ""),
                            "physicalWidth": m.physicalWidth || 0,
                            "physicalHeight": m.physicalHeight || 0,
                            "modes": modes
                        });
                    }
                } catch (e) {
                    list = [];
                }
                list.sort((a, b) => {
                    return a.name < b.name ? -1 : 1;
                });
                root.outputs = list;
                root.probed = true;
            }
        }

    }

    // hyprland reports the new layout a beat after the event, so this settles
    Timer {
        id: probeDebounce

        interval: 350
        repeat: false
        onTriggered: root.probe()
    }

    Connections {
        function onRawEvent(event) {
            if (event.name === "monitoradded" || event.name === "monitoraddedv2" || event.name === "monitorremoved" || event.name === "monitorremovedv2" || event.name === "configreloaded")
                probeDebounce.restart();

            if (event.name === "configreloaded" && root.gatherPending) {
                root.gatherPending = false;
                Quickshell.execDetached(["hyprctl", "eval", "if LucidMonitors and LucidMonitors.gather then LucidMonitors.gather() end"]);
            }

        }

        target: Hyprland
    }

    // ---- what the page has set --------------------------------------------
    readonly property var setups: {
        let out = {};
        try {
            const parsed = JSON.parse(Prefs.monitorSetups || "{}");
            if (parsed && typeof parsed === "object")
                out = parsed;

        } catch (e) {
            out = {};
        }
        return out;
    }

    function setupOf(key) {
        return root.setups[key] || {};
    }

    function isTouched(key) {
        return Object.keys(root.setupOf(key)).length > 0;
    }

    // one write, through the alias, with only the fields that were set.
    // numbers are forced, because a QML signal typed string hands back "0"
    function write(key, patch) {
        const next = {};
        for (const k in root.setups) next[k] = root.setups[k];
        const cur = {};
        for (const k in root.setupOf(key)) cur[k] = root.setupOf(key)[k];
        for (const f in patch) {
            if (patch[f] === undefined || patch[f] === null)
                delete cur[f];
            else
                cur[f] = patch[f];
        }
        if (Object.keys(cur).length === 0)
            delete next[key];
        else
            next[key] = cur;

        Prefs.set("monitorSetups", JSON.stringify(next));
    }

    function clear(key) {
        const next = {};
        for (const k in root.setups) {
            if (k !== key)
                next[k] = root.setups[k];

        }
        Prefs.set("monitorSetups", JSON.stringify(next));
    }

    // ---- trying a change out ----------------------------------------------
    // a mode, scale, rotation or mirror can leave a display black or unreadable,
    // so those go in on trial: unless kept, they go back by themselves. only the
    // fields the trial touched go back, so a drag made meanwhile stays
    readonly property int trialSeconds: 15
    // { key: { field: what it was, undefined for unset } }, null with no trial
    property var trialUndo: null
    property int trialLeft: 0
    readonly property bool onTrial: root.trialUndo !== null

    function tryOut(key, patch) {
        const undo = {};
        for (const k in (root.trialUndo || {})) {
            undo[k] = {};
            for (const f in root.trialUndo[k]) undo[k][f] = root.trialUndo[k][f];
        }
        if (!undo[key])
            undo[key] = {};

        const was = root.setupOf(key);
        for (const f in patch) {
            if (!(f in undo[key]))
                undo[key][f] = was[f];

        }
        root.write(key, patch);
        // picking the old values again is nothing to confirm
        const back = Object.keys(undo).every((k) => {
            const now = root.setupOf(k);
            return Object.keys(undo[k]).every((f) => {
                return now[f] === undo[k][f];
            });
        });
        if (back) {
            root.keepTrial();
            return ;
        }
        root.trialUndo = undo;
        root.trialLeft = root.trialSeconds;
        trialTick.restart();
    }

    function keepTrial() {
        trialTick.stop();
        root.trialUndo = null;
    }

    function revertTrial() {
        const undo = root.trialUndo;
        root.keepTrial();
        if (!undo)
            return ;

        for (const k in undo) {
            const patch = {};
            for (const f in undo[k]) patch[f] = undo[k][f] === undefined ? null : undo[k][f];
            root.write(k, patch);
        }
    }

    Timer {
        id: trialTick

        interval: 1000
        repeat: true
        onTriggered: {
            root.trialLeft -= 1;
            if (root.trialLeft <= 0)
                root.revertTrial();

        }
    }

    // ---- each setting, override first and what hyprland picked behind it ---
    function modeOf(key) {
        return root.setupOf(key).mode || "";
    }

    // the resolution and rate on screen right now, whoever chose them
    function liveModeKey(key) {
        const o = root.output(key);
        if (!o)
            return "";

        return o.width + "x" + o.height + "@" + o.refresh.toFixed(2);
    }

    function modeLabel(m) {
        return m.w + " × " + m.h + " at " + Math.round(m.hz) + " Hz";
    }

    function resLabel(res) {
        return String(res).replace("x", " × ");
    }

    function resolutionsOf(key) {
        const o = root.output(key);
        if (!o)
            return [];

        const out = [];
        for (const m of o.modes) {
            if (out.indexOf(m.res) === -1)
                out.push(m.res);

        }
        return out;
    }

    function ratesOf(key, res) {
        const o = root.output(key);
        if (!o)
            return [];

        return o.modes.filter((m) => {
            return m.res === res;
        }).map((m) => {
            return m.hz;
        });
    }

    // what the resolution and rate pickers should show as chosen
    function currentRes(key) {
        const mode = root.modeOf(key);
        if (mode !== "") {
            const p = root.parseMode(mode + "Hz");
            if (p)
                return p.res;

        }
        const o = root.output(key);
        if (!o)
            return "";

        // a rotated output reports its transformed size, which is no mode
        const all = root.resolutionsOf(key);
        const live = o.width + "x" + o.height;
        if (all.indexOf(live) !== -1 || all.length === 0)
            return live;

        const swapped = o.height + "x" + o.width;
        return all.indexOf(swapped) !== -1 ? swapped : all[0];
    }

    function currentRate(key) {
        const mode = root.modeOf(key);
        if (mode !== "") {
            const p = root.parseMode(mode + "Hz");
            if (p)
                return p.hz;

        }
        const o = root.output(key);
        return o ? o.refresh : 0;
    }

    // the closest rate this resolution actually offers, so switching resolution
    // cannot ask for a rate the panel does not have
    function nearestRate(key, res, want) {
        const rates = root.ratesOf(key, res);
        if (rates.length === 0)
            return 0;

        let best = rates[0];
        for (const r of rates) {
            if (Math.abs(r - want) < Math.abs(best - want))
                best = r;

        }
        return best;
    }

    // 60.049 on screen is mode 60.05, so the chip matches the nearest one
    function selectedRate(key) {
        return root.nearestRate(key, root.currentRes(key), root.currentRate(key));
    }

    function rateLabel(hz) {
        const r = Math.round(hz * 100) / 100;
        return (r % 1 === 0 ? String(r) : String(r).replace(/0+$/, "").replace(/\.$/, "")) + " Hz";
    }

    readonly property var scaleOptions: [1, 1.25, 1.5, 1.75, 2, 2.5, 3]

    // scaling a 1080p panel past 200% leaves less room than any window wants,
    // so the page only offers what this panel can actually carry, each as the
    // scale it really runs at here. whatever is set now stays on the list
    function scalesFor(key) {
        const res = root.currentRes(key);
        const p = root.parseMode(res + "@60Hz");
        const cur = root.scaleOf(key);
        const out = [];
        for (const v of root.scaleOptions) {
            const s = root.fitScale(res, v);
            if ((!p || p.w / s >= 960) && out.indexOf(s) === -1)
                out.push(s);

        }
        if (out.indexOf(cur) === -1)
            out.push(cur);

        return out.sort((a, b) => {
            return a - b;
        });
    }

    // the desk space an output gives at a scale, which is what you pick it for
    function logicalSize(key, scale) {
        const res = root.currentRes(key);
        const p = root.parseMode(res + "@60Hz");
        if (!p || scale <= 0)
            return "";

        let w = p.w;
        let h = p.h;
        if (root.isRotated(key)) {
            const t = w;
            w = h;
            h = t;
        }
        return Math.round(w / scale) + " × " + Math.round(h / scale);
    }

    // the physical panel, because a scale only means something against it
    function diagonalInches(key) {
        const o = root.output(key);
        if (!o || o.physicalWidth <= 0 || o.physicalHeight <= 0)
            return 0;

        return Math.sqrt(o.physicalWidth * o.physicalWidth + o.physicalHeight * o.physicalHeight) / 25.4;
    }

    function setResolution(key, res) {
        const hz = root.nearestRate(key, res, root.currentRate(key));
        if (hz <= 0)
            return ;

        root.tryOut(key, {
            "mode": res + "@" + hz.toFixed(2)
        });
    }

    function setRate(key, hz) {
        root.tryOut(key, {
            "mode": root.currentRes(key) + "@" + Number(hz).toFixed(2)
        });
    }

    // the scale as set, before hyprland has had its say
    function wantedScale(key) {
        const s = root.setupOf(key).scale;
        if (s !== undefined)
            return Number(s);

        const o = root.output(key);
        return o ? o.scale : 1;
    }

    // the scale the display actually runs at
    function scaleOf(key) {
        return root.fitScale(root.currentRes(key), root.wantedScale(key));
    }

    function setScale(key, v) {
        root.tryOut(key, {
            "scale": Math.round(v * 100) / 100
        });
    }

    // hyprland only runs a scale that cuts the mode into whole logical pixels.
    // any other it swaps for the nearest that does, in 1/120 steps, upward
    // first (CMonitor::applyMonitorRule), with a red notice. so 125% on a
    // 1366x768 mode runs at 100%: the page shows and writes that one instead
    function fitScale(res, v) {
        const p = root.parseMode(res + "@60Hz");
        const want = Number(v);
        if (!p || !(want > 0))
            return want;

        const whole = (s) => {
            const w = p.w / s;
            const h = p.h / s;
            return w === Math.round(w) && h === Math.round(h);
        };
        // hyprland holds it as a float
        if (whole(Math.fround(want)))
            return want;

        const steps = Math.round(Math.fround(want) * 120);
        if (whole(steps / 120))
            return steps / 120;

        for (let i = 1; i < 90; i++) {
            if (whole((steps + i) / 120))
                return (steps + i) / 120;

            if (steps - i > 0 && whole((steps - i) / 120))
                return (steps - i) / 120;

        }
        // nothing near divides it, and hyprland picks by itself
        return want;
    }

    function transformOf(key) {
        const t = root.setupOf(key).transform;
        if (t !== undefined)
            return Number(t);

        const o = root.output(key);
        return o ? o.transform : 0;
    }

    function setTransform(key, t) {
        root.tryOut(key, {
            "transform": Number(t)
        });
    }

    readonly property var transforms: [
        { "key": 0, "label": I18n.tr("Landscape"), "short": "0°" },
        { "key": 1, "label": I18n.tr("Portrait"), "short": "90°" },
        { "key": 2, "label": I18n.tr("Landscape flipped"), "short": "180°" },
        { "key": 3, "label": I18n.tr("Portrait flipped"), "short": "270°" }
    ]

    function transformLabel(t) {
        const hit = root.transforms.find((x) => {
            return x.key === t;
        });
        return hit ? hit.label : "Flipped " + t;
    }

    // a rotated output swaps the side its size is measured on
    function isRotated(key) {
        const t = root.transformOf(key);
        return t === 1 || t === 3 || t === 5 || t === 7;
    }

    function vrrOf(key) {
        const v = root.setupOf(key).vrr;
        if (v !== undefined)
            return Number(v);

        const o = root.output(key);
        return o && o.vrr ? 1 : 0;
    }

    function setVrr(key, v) {
        root.write(key, {
            "vrr": Number(v)
        });
    }

    function isOn(key) {
        return root.setupOf(key).off !== true;
    }

    // the last output on cannot be switched off, or there is nothing to switch
    // it back on from
    function canTurnOff(key) {
        return root.isOn(key) ? root.onCount > 1 : true;
    }

    function setOn(key, on) {
        if (!on && !root.canTurnOff(key))
            return ;

        root.write(key, {
            "off": on ? undefined : true
        });
    }

    function mirrorOf(key) {
        const m = root.setupOf(key).mirror;
        if (m !== undefined)
            return m;

        const o = root.output(key);
        return o ? o.mirrorOf : "";
    }

    function setMirror(key, name) {
        root.tryOut(key, {
            "mirror": name === "" ? undefined : name,
            "x": undefined,
            "y": undefined
        });
    }

    // ---- arrangement ------------------------------------------------------
    function isAuto(key) {
        const s = root.setupOf(key);
        return s.x === undefined || s.y === undefined;
    }

    function posOf(key) {
        const s = root.setupOf(key);
        if (s.x !== undefined && s.y !== undefined)
            return {
                "x": Number(s.x),
                "y": Number(s.y)
            };

        const o = root.output(key);
        return {
            "x": o ? o.x : 0,
            "y": o ? o.y : 0
        };
    }

    function setPos(key, x, y) {
        root.write(key, {
            "x": Math.round(x),
            "y": Math.round(y)
        });
    }

    // a whole arrangement in one write, { key: { x, y } }. moving one output by
    // hand and leaving the others on "auto" would let hyprland reshuffle them
    // around it, so a drag hands every output in the layout to this
    function place(positions) {
        const next = {};
        for (const k in root.setups) next[k] = root.setups[k];
        for (const key in positions) {
            const cur = {};
            for (const f in root.setupOf(key)) cur[f] = root.setupOf(key)[f];
            cur.x = Math.round(positions[key].x);
            cur.y = Math.round(positions[key].y);
            next[key] = cur;
        }
        Prefs.set("monitorSetups", JSON.stringify(next));
    }

    function autoArrange() {
        const next = {};
        for (const k in root.setups) {
            const cur = {};
            for (const f in root.setups[k]) {
                if (f !== "x" && f !== "y")
                    cur[f] = root.setups[k][f];

            }
            if (Object.keys(cur).length > 0)
                next[k] = cur;

        }
        Prefs.set("monitorSetups", JSON.stringify(next));
    }

    // the size an output takes up in the layout, after scale and rotation
    function layoutSize(key) {
        const o = root.output(key);
        if (!o)
            return {
                "w": 0,
                "h": 0
            };

        const mode = root.modeOf(key);
        let w = o.width;
        let h = o.height;
        const p = mode !== "" ? root.parseMode(mode + "Hz") : null;
        if (p) {
            w = p.w;
            h = p.h;
        }
        const s = Math.max(0.1, root.scaleOf(key));
        if (root.isRotated(key)) {
            const t = w;
            w = h;
            h = t;
        }
        return {
            "w": Math.round(w / s),
            "h": Math.round(h / s)
        };
    }

    // ---- which output the shell sits on -----------------------------------
    // keyed like everything else here, so a display that comes back on another
    // port keeps the shell; older configs hold a bare name and still resolve.
    // read off hyprland's own monitor list, not the probe, so it answers on the
    // first frame instead of waiting for a process
    function screenFor(key) {
        if (key === "")
            return null;

        return Quickshell.screens.find((s) => {
            if (s.name === key)
                return true;

            const m = Hyprland.monitorFor(s);
            return m !== null && root.keyFor(s.name, m.description) === key;
        }) || null;
    }

    function keyForName(name) {
        const o = root.outputs.find((x) => {
            return x.name === name;
        });
        return o ? o.key : String(name || "");
    }

    function keyOf(screen) {
        return screen ? root.keyForName(screen.name) : "";
    }

    function nameOf(key) {
        const o = root.output(key);
        return o ? o.name : key;
    }

    readonly property var shellScreen: root.screenFor(Prefs.monitorShellScreen)
    // the display being worked on, for the surfaces that follow you instead
    readonly property var focusedScreen: {
        const m = Hyprland.focusedMonitor;
        if (!m)
            return null;

        return Quickshell.screens.find((s) => {
            return s.name === m.name;
        }) || null;
    }
    // what the rest of the shell means by the main display: the one the bar is
    // on, the first otherwise. widgets and their presets sit on this one
    readonly property var mainScreen: root.shellScreen || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)
    // the outputs a surface can actually be placed on, in the page's order
    readonly property var shellKeys: root.outputs.filter((o) => {
        return root.screenFor(o.key) !== null;
    }).map((o) => {
        return o.key;
    })
    // the stored value normalised, so a legacy name still lights its chip
    readonly property string shellKey: root.keyOf(root.shellScreen)
    // where the surfaces actually go. a pick that is unplugged falls back to a
    // live display, because a surface left pointing at a dead one is not drawn
    // at all, and nothing brings it back short of a reload
    function placementFor(key) {
        if (key === "")
            return null;

        return root.screenFor(key) || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null);
    }

    readonly property var shellPlacement: root.placementFor(Prefs.monitorShellScreen)
    // "*" puts a bar on every display instead of one somewhere
    readonly property bool barEverywhere: Prefs.monitorBarScreen === "*"
    // the bar and dock may sit apart from the rest; empty follows the shell,
    // and with nothing picked at all, the display they were on before a restart.
    // with a bar everywhere this is the one that speaks for the shell
    readonly property var barPlacement: root.barEverywhere ? root.shellPlacement : (root.placementFor(Prefs.monitorBarScreen) || root.shellPlacement || root.rememberedScreen("bar"))
    // with a bar on every display, only one of them turns into notification
    // popups: the shell's own display, or the one being worked on
    readonly property var popupScreen: root.shellPlacement || root.focusedScreen || root.mainScreen
    readonly property var dockPlacement: root.placementFor(Prefs.monitorDockScreen) || root.shellPlacement || root.rememberedScreen("dock")

    // with no display picked, hyprland seats the bar and the dock on the one in
    // focus. super+r restarts the shell, which would send them after the focus,
    // so the display each lands on is kept for the session and a restart brings
    // them back to it. a new login starts afresh, from the focus
    readonly property string rememberedPath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/lucid-surfaces-" + (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "none") + ".json"
    // what the file held as the shell came up. read once, so noting where a
    // surface lands never moves it
    property var rememberedAtStart: ({})
    property var remembered: ({})

    function rememberedScreen(which) {
        return root.screenFor(root.rememberedAtStart[which] || "");
    }

    // "bar" | "dock", and the name of the display it is on
    function rememberScreen(which, name) {
        if (!name || root.remembered[which] === name)
            return;

        const next = Object.assign({}, root.remembered);
        next[which] = name;
        root.remembered = next;
        rememberedFile.setText(JSON.stringify(next));
    }

    // read here, before any surface asks for its display: blockLoading makes
    // text() wait for the file, where onLoaded comes only once hyprland has
    // seated them on the focus
    Component.onCompleted: {
        try {
            root.remembered = JSON.parse(rememberedFile.text()) || {};
        } catch (e) {
            root.remembered = {};
        }
        root.rememberedAtStart = root.remembered;
    }

    // unplugging a display tears down the surfaces that were on it for good:
    // handing them a live screen is not enough, only a remap brings them back
    property bool surfacesUp: true
    readonly property int screenCount: Quickshell.screens.length

    onShellPlacementChanged: root.remapSurfaces()
    onBarPlacementChanged: root.remapSurfaces()
    onDockPlacementChanged: root.remapSurfaces()
    onScreenCountChanged: root.remapSurfaces()

    function remapSurfaces() {
        root.surfacesUp = false;
        remapSettle.restart();
    }

    Timer {
        id: remapSettle

        interval: 150
        onTriggered: root.surfacesUp = true
    }

    function setShellScreen(key) {
        Prefs.monitorShellScreen = (key === undefined || key === null) ? "" : String(key);
    }

    function setBarScreen(key) {
        Prefs.monitorBarScreen = (key === undefined || key === null) ? "" : String(key);
    }

    function setDockScreen(key) {
        Prefs.monitorDockScreen = (key === undefined || key === null) ? "" : String(key);
    }

    // asks the shell to put a number on every screen, matching the page
    signal identifyRequested()

    function identify() {
        root.identifyRequested();
    }

    // what the map, the list and the Identify overlay all call a display
    function numberFor(key) {
        const at = root.orderedKeys.indexOf(key);
        return at < 0 ? "?" : String(at + 1);
    }

    function labelFor(key) {
        const o = root.output(key);
        if (!o)
            return key;

        const made = [o.make, o.model].filter((x) => {
            return x !== "" && x.indexOf("0x") !== 0;
        }).join(" ");
        return made !== "" ? made : (o.description !== "" ? o.description : o.name);
    }

    // a laptop's own panel, whatever port name the kernel gave it
    function isBuiltIn(key) {
        const o = root.output(key);
        return o !== null && /^(eDP|LVDS|DSI)/.test(o.name);
    }

    // what a box on the map is called: "Built-in", or who made it
    function shortLabel(key) {
        return root.isBuiltIn(key) ? I18n.tr("Built-in") : root.labelFor(key);
    }

    // the display the pointer is on in the map, which shows its number on the
    // real one; "" for none
    property string pointedAt: ""

    // the bar windows, handed over by shell.qml, so the map can mark the
    // displays a bar is really on, even when hyprland chose
    property var barWindows: []
    readonly property var barKeys: {
        if (!Prefs.barEnabled)
            return [];

        const out = [];
        for (const w of root.barWindows) {
            const k = w && w.visible ? root.keyOf(w.screen) : "";
            if (k !== "" && out.indexOf(k) < 0)
                out.push(k);

        }
        return out;
    }

    // the outputs left to right, which is the order a person describes them in
    readonly property var orderedKeys: root.shellKeys.slice().sort((a, b) => {
        const x = root.output(a);
        const y = root.output(b);
        return (x ? x.x : 0) - (y ? y.x : 0) || (x ? x.y : 0) - (y ? y.y : 0);
    })

    // "shell" | "bar" | "dock" -> the key it landed on, "" for automatic, or
    // null if the spec named nothing live
    function aimSurface(which, spec) {
        const every = String(spec === undefined || spec === null ? "" : spec).trim();
        if (which === "bar" && (every === "*" || every === "all" || every === "every" || every === "everywhere")) {
            root.setBarScreen("*");
            return "*";
        }
        const from = which === "bar" ? root.keyOf(root.barPlacement) : (which === "dock" ? root.keyOf(root.dockPlacement) : root.shellKey);
        const key = root.resolveKey(spec, from);
        if (key === null)
            return null;

        if (which === "bar")
            root.setBarScreen(key);
        else if (which === "dock")
            root.setDockScreen(key);
        else
            root.setShellScreen(key);
        return key;
    }

    // the displays left to right, and what is sitting on each
    function rundown() {
        const keys = root.orderedKeys;
        if (keys.length === 0)
            return "no displays";

        const lines = keys.map((k) => {
            const o = root.output(k);
            const on = [];
            if (root.keyOf(root.shellPlacement) === k)
                on.push("shell");

            if (root.barEverywhere || root.keyOf(root.barPlacement) === k)
                on.push("bar");

            if (root.keyOf(root.dockPlacement) === k)
                on.push("dock");

            return "  " + o.name + "  " + o.width + "x" + o.height + (o.description !== "" ? "  " + o.description : "") + (on.length > 0 ? "  <- " + on.join(", ") : "");
        });
        return lines.join("\n") + (Prefs.monitorShellScreen === "" ? "\n(shell display: automatic)" : "");
    }

    // the same, worded for a person: where it landed, or what went wrong
    function aimSurfaceLabel(which, spec) {
        const key = root.aimSurface(which, spec);
        if (key === null)
            return "no display called \"" + spec + "\", see: qs ipc call displays list";

        if (key === "*")
            return "every display";

        if (key !== "")
            return root.nameOf(key);

        return which === "shell" ? "automatic" : "follows the shell";
    }

    // one word for a display: an output name, its desc: key, where it sits in
    // the row, or where the shell is now. "" is the automatic setting
    function resolveKey(spec, from) {
        const want = String(spec === undefined || spec === null ? "" : spec).trim();
        if (want === "" || want === "auto" || want === "shell")
            return "";

        const keys = root.orderedKeys;
        if (keys.length === 0)
            return null;

        if (want === "left" || want === "middle" || want === "centre" || want === "center" || want === "right")
            return keys[want === "left" ? 0 : (want === "right" ? keys.length - 1 : Math.floor((keys.length - 1) / 2))];

        if (want === "here")
            return root.keyOf(root.focusedScreen);

        if (want === "next" || want === "prev") {
            const at = keys.indexOf(from !== "" ? from : root.keyOf(root.mainScreen));
            const step = want === "next" ? 1 : -1;
            return keys[((at < 0 ? 0 : at + step) % keys.length + keys.length) % keys.length];
        }
        if (root.output(want) !== null)
            return want;

        const byName = root.keyForName(want);
        return root.screenFor(byName) !== null ? byName : null;
    }

    // ---- workspaces ---------------------------------------------------------
    // shared: a workspace opens wherever you are. split: each one belongs to a
    // display, stored by key like the rest, so it follows the monitor between ports.
    // a split is kept for each set of displays, so the one made for the laptop
    // and one monitor comes back with that monitor, whatever another got meanwhile
    readonly property int workspaceCount: 10
    readonly property var workspacePrefs: {
        let p = {};
        try {
            p = JSON.parse(Prefs.monitorWorkspaces || "{}") || {};
        } catch (e) {
            p = {};
        }
        const assign = (p.assign && typeof p.assign === "object") ? p.assign : {};
        let plans = {};
        if (p.plans && typeof p.plans === "object")
            plans = p.plans;
        else if (Object.keys(assign).length > 0)
            plans[root.setupName(Object.values(assign))] = assign;
        return {
            "mode": p.mode === "split" ? "split" : "shared",
            "assign": assign,
            "plans": plans
        };
    }
    // the displays that can hold a workspace now, as one name for the set
    readonly property string workspaceSetup: root.setupName(root.workspaceKeys)
    readonly property var workspacePlan: ({
        "mode": root.workspacePrefs.mode,
        "assign": root.planFor(root.workspaceSetup)
    })
    readonly property bool workspacesSplit: root.workspacePlan.mode === "split"
    // split, but belonging to nothing plugged in, so hyprland places them itself
    readonly property int strayWorkspaces: {
        if (!root.workspacesSplit)
            return 0;

        let n = 0;
        for (let i = 1; i <= root.workspaceCount; i++) {
            const k = root.workspacePlan.assign[String(i)];
            if (!k || root.output(k) === null)
                n++;

        }
        return n;
    }

    function setupName(keys) {
        const out = [];
        for (const k of keys) {
            if (out.indexOf(k) === -1)
                out.push(k);

        }
        return out.sort().join("\n");
    }

    // the split kept for this set, or else the last one set, with what belonged
    // to a display gone handed in runs to the ones here that hold nothing
    function planFor(setup) {
        const kept = root.workspacePrefs.plans[setup];
        if (kept && typeof kept === "object")
            return kept;

        const last = root.workspacePrefs.assign;
        const keys = root.workspaceKeys;
        const out = {};
        const loose = [];
        for (let n = 1; n <= root.workspaceCount; n++) {
            const k = last[String(n)];
            if (!k)
                continue;

            out[String(n)] = k;
            if (keys.indexOf(k) === -1)
                loose.push(n);

        }
        const empty = keys.filter((k) => {
            return !Object.values(out).includes(k);
        });
        if (empty.length === 0)
            return out;

        const per = Math.ceil(loose.length / empty.length);
        loose.forEach((n, i) => {
            out[String(n)] = empty[Math.min(empty.length - 1, Math.floor(i / per))];
        });
        return out;
    }

    function writeWorkspaces(mode, assign) {
        const plans = {};
        for (const k in root.workspacePrefs.plans) plans[k] = root.workspacePrefs.plans[k]
        if (root.workspaceSetup !== "")
            plans[root.workspaceSetup] = assign;

        Prefs.set("monitorWorkspaces", JSON.stringify({
            "mode": mode,
            "assign": assign,
            "plans": plans
        }));
    }

    function workspacesOf(key) {
        const out = [];
        for (let n = 1; n <= root.workspaceCount; n++) {
            if (root.workspacePlan.assign[String(n)] === key)
                out.push(n);

        }
        return out;
    }

    // the displays a workspace can live on: on, and not showing another one
    readonly property var workspaceKeys: root.orderedKeys.filter((k) => {
        return root.isOn(k) && root.mirrorOf(k) === "";
    })

    // runs of workspaces, from the leftmost display to the rightmost
    function evenSplit() {
        const keys = root.workspaceKeys;
        const assign = {};
        if (keys.length === 0)
            return assign;

        const per = Math.ceil(root.workspaceCount / keys.length);
        for (let n = 1; n <= root.workspaceCount; n++) assign[String(n)] = keys[Math.min(keys.length - 1, Math.floor((n - 1) / per))]
        return assign;
    }

    function setWorkspaceMode(mode) {
        const assign = root.workspacePlan.assign;
        root.writeWorkspaces(mode, (mode === "split" && Object.keys(assign).length === 0) ? root.evenSplit() : assign);
    }

    function assignWorkspace(n, key) {
        const assign = {};
        for (const k in root.workspacePlan.assign) assign[k] = root.workspacePlan.assign[k]
        assign[String(n)] = key;
        root.writeWorkspaces("split", assign);
    }

    function splitEvenly() {
        root.writeWorkspaces("split", root.evenSplit());
    }

    // ---- the rules file ---------------------------------------------------
    function luaStr(s) {
        return "\"" + String(s).replace(/\\/g, "\\\\").replace(/"/g, "\\\"") + "\"";
    }

    readonly property string rulesLua: {
        let out = "-- written by Lucid Settings > Displays, and rewritten on every change there\n";
        out += "return {\n    monitors = {\n";
        const names = Object.keys(root.setups).sort();
        for (const key of names) {
            const s = root.setups[key];
            const fields = ["output = " + root.luaStr(key)];
            if (s.off === true) {
                fields.push("disabled = true");
                out += "        { " + fields.join(", ") + " },\n";
                continue;
            }
            fields.push("mode = " + root.luaStr(s.mode !== undefined ? s.mode : "preferred"));
            if (s.mirror !== undefined && s.mirror !== "")
                fields.push("mirror = " + root.luaStr(s.mirror));
            else
                fields.push("position = " + root.luaStr(s.x !== undefined && s.y !== undefined ? s.x + "x" + s.y : "auto"));
            // the scale it will really get, so hyprland has nothing to correct
            fields.push("scale = " + root.luaStr(s.scale !== undefined ? String(root.fitScale(root.currentRes(key), s.scale)) : "1"));
            fields.push("transform = " + (s.transform !== undefined ? s.transform : 0));
            fields.push("vrr = " + (s.vrr !== undefined ? s.vrr : 0));
            out += "        { " + fields.join(", ") + " },\n";
        }
        out += "    },\n";
        out += root.workspacesLua;
        out += "}\n";
        return out;
    }

    // each display opens on its lowest workspace
    readonly property string workspacesLua: {
        if (!root.workspacesSplit)
            return "";

        const assign = root.workspacePlan.assign;
        const first = {};
        for (let n = 1; n <= root.workspaceCount; n++) {
            const k = assign[String(n)];
            if (k && first[k] === undefined)
                first[k] = n;

        }
        if (Object.keys(first).length === 0)
            return "";

        let out = "    workspaces = {\n";
        for (let n = 1; n <= root.workspaceCount; n++) {
            const k = assign[String(n)];
            if (!k)
                continue;

            out += "        { workspace = " + root.luaStr(String(n)) + ", monitor = " + root.luaStr(k) + (first[k] === n ? ", default = true" : "") + " },\n";
        }
        return out + "    },\n";
    }

    // hyprland keeps a workspace rule once it has one, so a change to these
    // takes a reload; the monitor rules alone are applied in place
    function workspacePart(text) {
        const at = String(text).indexOf("    workspaces = {");
        return at < 0 ? "" : String(text).slice(at);
    }

    function writeRules() {
        // the split depends on what is plugged in, so it waits for the first look
        if (!Prefs.loaded || !dataFile.ready || !root.probed || root.rulesLua === dataFile.current)
            return ;

        dataFile.reloadAfter = root.workspacePart(dataFile.current) !== root.workspacePart(root.rulesLua);
        dataFile.current = root.rulesLua;
        dataFile.setText(root.rulesLua);
    }

    onRulesLuaChanged: rulesDebounce.restart()
    onProbedChanged: rulesDebounce.restart()

    // a workspace rule only places a workspace as it is made, so once the new
    // rules are in, the open ones are moved to their displays
    property bool gatherPending: false

    // a mode change takes the screen with it, so this waits out a drag
    Timer {
        id: rulesDebounce

        interval: 500
        repeat: false
        onTriggered: root.writeRules()
    }

    Connections {
        function onLoadedChanged() {
            rulesDebounce.restart();
        }

        target: Prefs
    }

    FileView {
        id: dataFile

        property bool ready: false
        property string current: ""
        property bool reloadAfter: false

        path: root.dataPath
        blockLoading: true
        printErrors: false
        onLoaded: {
            dataFile.current = dataFile.text();
            dataFile.ready = true;
            rulesDebounce.restart();
        }
        onLoadFailed: {
            dataFile.current = "";
            dataFile.ready = true;
            rulesDebounce.restart();
        }
        // the rules live in hyprland, so it re-reads once the file is on disk
        onSaved: {
            if (dataFile.reloadAfter) {
                root.gatherPending = true;
                // in turn with the pointer's setcursors (cursortheme.py)
                Quickshell.execDetached(["python3", Pointer.helper, "reload"]);
            } else {
                Quickshell.execDetached(["hyprctl", "eval", "if LucidMonitors then LucidMonitors.apply() end"]);
            }
            probeDebounce.restart();
        }
        // a dropped write would otherwise stay "current" and never be retried
        onSaveFailed: dataFile.current = ""
    }

    // missing after --no-hypr, and the page says so
    FileView {
        id: moduleFile

        path: root.modulePath
        printErrors: false
        // an install from before this page existed has the old monitors.lua,
        // which reads no data file, so the marker is what counts
        onLoaded: {
            root.moduleInstalled = moduleFile.text().indexOf("LucidMonitors") !== -1;
            root.moduleProbed = true;
        }
        onLoadFailed: {
            root.moduleInstalled = false;
            root.moduleProbed = true;
        }
    }

    // where the bar and dock were this session (rememberScreen), read in
    // Component.onCompleted
    FileView {
        id: rememberedFile

        path: root.rememberedPath
        blockLoading: true
        printErrors: false
    }

    property bool moduleInstalled: false
    property bool moduleProbed: false

}
