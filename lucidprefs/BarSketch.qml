import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs
import qs.lucidui as UI

// the bar as the Bar page has it, drawn to scale: its style and edge, the
// modules in their zones with their joins, the sizes, margins and blends, and
// with detail what each module shows. drawn as a top bar; a bottom one is the
// same picture flipped, with the faces turned back the right way up
Item {
    id: sketch

    // screen pixels to ours
    property real fit: 0.5
    // how many screen pixels the bar runs across
    property real span: 1920
    // what the modules show, not only their pills
    property bool detail: true
    // a module drawn open, its panel hanging from it: "auto" takes the system
    // module, else the clock; "" draws none
    property string openKey: ""
    // 0..1, how far an auto-hiding bar has slid off its edge
    property real away: 0
    // the dock's pinned apps, for the Apps module
    property var apps: []
    property var now: new Date()

    readonly property bool flip: Prefs.barBottom
    readonly property real barPx: Theme.dp(Prefs.barHeight)
    readonly property real h: Math.round(sketch.barPx * sketch.fit)
    readonly property real y0: Math.round(Prefs.effectiveBarTopMargin * sketch.fit)
    readonly property real side: Theme.dp(Prefs.barSideMargin) * sketch.fit
    readonly property real gap: Theme.dp(Prefs.barSpacing) * sketch.fit
    readonly property real rad: Math.min(Prefs.barPillRadius * sketch.fit, sketch.h / 2)
    readonly property real blend: Theme.dp(Prefs.barNotchFlare) * sketch.fit
    readonly property real corner: Theme.dp(Prefs.barFullCorner) * sketch.fit
    // notched end modules that run on to the screen's sides
    readonly property bool edgeRun: Prefs.barNotch && Prefs.barNotchEdge
    readonly property color ink: Theme.bgOpaque
    // how far the whole thing reaches from its edge, panel aside
    readonly property real reach: sketch.y0 + sketch.h + Math.max(Prefs.barNotch ? sketch.blend : 0, Prefs.barFull ? sketch.corner : 0)
    readonly property var trayItems: Tray.ordered(SystemTray.items ? SystemTray.items.values : [])
    readonly property var player: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
    readonly property int wsCount: Math.max(1, Math.min(10, Number(Prefs.workspacesShown) || 5))
    readonly property real slotPx: sketch.barPx - Theme.dp(4)
    readonly property string timeText: {
        const d = sketch.now;
        const hr = d.getHours();
        const hh = Prefs.clock24h ? String(hr).padStart(2, "0") : String(hr % 12 === 0 ? 12 : hr % 12);
        return hh + ":" + String(d.getMinutes()).padStart(2, "0");
    }
    readonly property string dayText: Prefs.clockShowDate ? sketch.now.toLocaleDateString(I18n.locale, "ddd d") : ""
    readonly property string mediaText: sketch.player ? (sketch.player.trackTitle || I18n.tr("Unknown")) : I18n.tr("Nothing playing")
    // every module placed: its zone, its x and width here, and how it meets its neighbours
    readonly property var layout: {
        const W = sketch.span * sketch.fit;
        const zones = {};
        for (const z of ["left", "centre", "right"]) {
            const keys = Prefs.barKeysOf(z).filter((k) => {
                return sketch.shownHere(k);
            });
            const items = [];
            let total = 0;
            for (let i = 0; i < keys.length; i++) {
                const joinL = i > 0 && Prefs.barJoinedNow(keys[i - 1], keys[i]);
                const joinR = i + 1 < keys.length && Prefs.barJoinedNow(keys[i], keys[i + 1]);
                const runL = sketch.edgeRun && z === "left" && i === 0;
                const runR = sketch.edgeRun && z === "right" && i === keys.length - 1;
                const padL = runL ? sketch.side : 0;
                const padR = runR ? sketch.side : 0;
                const w = sketch.spanOf(keys[i]) * sketch.fit + padL + padR;
                items.push({
                    "key": keys[i],
                    "zone": z,
                    "first": i === 0,
                    "last": i === keys.length - 1,
                    "joinL": joinL,
                    "joinR": joinR,
                    "runL": runL,
                    "runR": runR,
                    "padL": padL,
                    "padR": padR,
                    "w": w
                });
                total += w + (i + 1 < keys.length && !joinR ? sketch.gap : 0);
            }
            zones[z] = {
                "items": items,
                "total": total
            };
        }
        const inset = sketch.edgeRun ? 0 : sketch.side;
        const starts = {
            "left": inset,
            "centre": (W - zones.centre.total) / 2,
            "right": W - inset - zones.right.total
        };
        const out = [];
        for (const z of ["left", "centre", "right"]) {
            let x = starts[z];
            for (const it of zones[z].items) {
                // on whole pixels, so a blend meets its pill with no seam between
                const x0 = Math.round(x);
                const x1 = Math.round(x + it.w);
                it.x = x0;
                it.w = x1 - x0;
                out.push(it);
                x += (x1 - x0) + (it.joinR ? 0 : sketch.gap);
            }
        }
        return out;
    }
    // the module drawn open, and its panel
    readonly property var opened: {
        if (sketch.openKey === "")
            return null;

        const wanted = sketch.openKey === "auto" ? ["system", "clock", "notifications"] : [sketch.openKey];
        for (const k of wanted) {
            for (const m of sketch.layout) {
                if (m.key === k)
                    return m;

            }
        }
        return sketch.layout.length > 0 ? sketch.layout[sketch.layout.length - 1] : null;
    }
    readonly property bool morph: !Prefs.barPopupMode
    readonly property bool notchedPop: Prefs.barPopupMode && Prefs.barPopupNotched
    // the panels keep their size whatever the bar's content size
    readonly property real pu: sketch.fit * Theme.uiScale
    readonly property real panelPad: 14 * sketch.pu
    readonly property real tileH: 40 * sketch.pu
    readonly property real tileGap: 7 * sketch.pu
    readonly property real sliderH: 16 * sketch.pu
    readonly property real panelW: Math.round(Math.min(sketch.width - 2 * Math.max(sketch.side, 2), 330 * sketch.pu))
    readonly property real panelH: 2 * sketch.panelPad + 2 * sketch.tileH + 3 * sketch.tileGap + sketch.sliderH
    readonly property real panelR: Theme.shapeXl * sketch.fit
    readonly property real panelX: {
        if (!sketch.opened)
            return 0;

        const lo = Math.max(sketch.side, 2);
        return Math.round(Math.max(lo, Math.min(sketch.width - sketch.panelW - lo, sketch.opened.x + sketch.opened.w / 2 - sketch.panelW / 2)));
    }
    readonly property real panelY: sketch.morph ? sketch.y0 : (sketch.notchedPop ? sketch.y0 + sketch.h : sketch.y0 + sketch.h + Math.max(2, Theme.dp(Prefs.barPopupGap) * sketch.fit))
    // what the panel ends at, for a frame to leave room for
    readonly property real panelBottom: sketch.panelY + (sketch.morph ? sketch.h : 0) + sketch.panelH

    // how wide a screen the arrangement needs before the middle meets a side, in
    // screen pixels, so a preview can zoom in as far as the bar allows
    readonly property real needPx: 2 * (Theme.dp(Prefs.barSideMargin) + Math.max(sketch.needOf("left"), sketch.needOf("right")) + Theme.dp(Prefs.barZoneGap)) + sketch.needOf("centre")

    function needOf(zone) {
        const keys = Prefs.barKeysOf(zone).filter((k) => {
            return sketch.shownHere(k);
        });
        let w = 0;
        for (let i = 0; i < keys.length; i++) {
            w += sketch.spanOf(keys[i]);
            if (i + 1 < keys.length && !Prefs.barJoinedNow(keys[i], keys[i + 1]))
                w += Theme.dp(Prefs.barSpacing);

        }
        return w;
    }

    function bd(px) {
        return Theme.barDp(px);
    }

    function shownHere(k) {
        if (k === "privacy")
            return Prefs.privacyAlwaysShown;

        if (k === "tray")
            return sketch.trayItems.length > 0;

        if (k === "media")
            return !(Prefs.mediaHideIdle && sketch.player === null);

        if (k === "apps")
            return sketch.apps.length > 0;

        return true;
    }

    // a module's resting width in screen pixels, the way its face lays out
    function spanOf(k) {
        const pad = sketch.bd(14);
        switch (k) {
        case "workspaces":
            return sketch.wsCount * sketch.bd(12) + (sketch.wsCount - 1) * sketch.bd(7) + sketch.bd(10) + 2 * pad;
        case "window":
            return sketch.bd(16) + sketch.bd(8) + Math.min(sketch.bd(170), titleMetrics.advanceWidth) + 2 * pad;
        case "media":
            return sketch.bd(18) + sketch.bd(8) + Math.min(sketch.bd(150), mediaMetrics.advanceWidth) + 2 * pad;
        case "tray":
            return Math.min(4, sketch.trayItems.length) * sketch.slotPx + 2 * sketch.bd(6);
        case "start":
            return sketch.barPx;
        case "apps":
            return Math.min(5, sketch.apps.length) * sketch.slotPx + 2 * sketch.bd(6);
        case "clock":
            return (sketch.dayText !== "" ? dayMetrics.advanceWidth + sketch.bd(8) : 0) + timeMetrics.advanceWidth + (Prefs.clockStyle === "inline" ? 0 : sketch.bd(17)) + sketch.bd(30);
        case "system":
            return 3 * sketch.bd(17) + 2 * sketch.bd(10) + 2 * sketch.bd(16);
        default:
            return sketch.bd(17) + 2 * pad;
        }
    }

    implicitWidth: sketch.span * sketch.fit

    TextMetrics {
        id: titleMetrics

        font.family: Theme.fontFamily
        font.pixelSize: Theme.barFs(13)
        font.weight: Font.DemiBold
        text: I18n.tr("Lucid Settings")
    }

    TextMetrics {
        id: mediaMetrics

        font.family: Theme.fontFamily
        font.pixelSize: Theme.barFs(13)
        text: sketch.mediaText
    }

    TextMetrics {
        id: dayMetrics

        font.family: Theme.fontFamily
        font.pixelSize: Theme.barFs(13)
        font.weight: Font.Bold
        text: sketch.dayText
    }

    TextMetrics {
        id: timeMetrics

        font.family: Theme.fontFamily
        font.pixelSize: Theme.barFs(13)
        font.weight: Font.DemiBold
        text: sketch.timeText
    }

    // the clock's minute, while there is a face to show it
    Timer {
        interval: 15000
        repeat: true
        running: sketch.detail && sketch.visible
        onTriggered: sketch.now = new Date()
    }

    Item {
        id: bar

        width: sketch.width
        height: sketch.height
        y: -(sketch.reach + 2) * sketch.away

        // the full bar's strip, curving down into the screen's sides
        Rectangle {
            width: sketch.width
            height: sketch.h
            color: sketch.ink
            visible: Prefs.barFull
        }

        Fillet {
            x: 0
            y: sketch.h
            size: sketch.corner
            mirrored: true
            visible: Prefs.barFull
        }

        Fillet {
            x: sketch.width - sketch.corner
            y: sketch.h
            size: sketch.corner
            visible: Prefs.barFull
        }

        Repeater {
            model: sketch.layout

            Item {
                id: mod

                required property var modelData
                readonly property var m: mod.modelData
                readonly property bool isOpen: sketch.opened !== null && sketch.opened.key === mod.m.key
                // a notched pop-up wider than the module squares the corner it passes
                readonly property bool shelfL: mod.isOpen && sketch.notchedPop && sketch.panelX < mod.m.x - 0.5
                readonly property bool shelfR: mod.isOpen && sketch.notchedPop && sketch.panelX + sketch.panelW > mod.m.x + mod.m.w + 0.5
                // notched corners blend into the edge where there is room for the sweep
                readonly property bool blendL: Prefs.barNotch && !mod.m.joinL && !mod.m.runL && (mod.m.first || sketch.gap >= 2 * sketch.blend)
                readonly property bool blendR: Prefs.barNotch && !mod.m.joinR && !mod.m.runR && (mod.m.last || sketch.gap >= 2 * sketch.blend)
                readonly property real blendDepth: Math.max(0, Math.min(sketch.blend, sketch.h - sketch.rad))

                x: mod.m.x
                y: sketch.y0
                width: mod.m.w
                height: sketch.h

                Rectangle {
                    anchors.fill: parent
                    visible: !Prefs.barFull
                    color: sketch.ink
                    topLeftRadius: Prefs.barNotch || mod.m.joinL || mod.m.runL ? 0 : sketch.rad
                    topRightRadius: Prefs.barNotch || mod.m.joinR || mod.m.runR ? 0 : sketch.rad
                    bottomLeftRadius: mod.m.joinL || mod.m.runL || mod.shelfL ? 0 : sketch.rad
                    bottomRightRadius: mod.m.joinR || mod.m.runR || mod.shelfR ? 0 : sketch.rad
                }

                Fillet {
                    x: -width
                    size: sketch.blend
                    depth: mod.blendDepth
                    visible: mod.blendL && !Prefs.barFull
                }

                Fillet {
                    x: mod.width
                    size: sketch.blend
                    depth: mod.blendDepth
                    mirrored: true
                    visible: mod.blendR && !Prefs.barFull
                }

                // an end module running on to the side curves down into it
                Fillet {
                    x: 0
                    y: sketch.h
                    size: sketch.blend
                    mirrored: true
                    visible: mod.m.runL
                }

                Fillet {
                    x: mod.width - sketch.blend
                    y: sketch.h
                    size: sketch.blend
                    visible: mod.m.runR
                }

                // where two joined modules meet
                Rectangle {
                    x: -0.5
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: Math.round(sketch.h * 0.46)
                    color: Theme.outline
                    opacity: 0.6
                    visible: mod.m.joinL && Prefs.barJoinDividers
                }

                Loader {
                    x: mod.m.padL
                    width: mod.width - mod.m.padL - mod.m.padR
                    height: mod.height
                    active: sketch.detail
                    sourceComponent: {
                        switch (mod.m.key) {
                        case "workspaces":
                            return wsFace;
                        case "window":
                            return windowFace;
                        case "media":
                            return mediaFace;
                        case "tray":
                            return trayFace;
                        case "start":
                            return startFace;
                        case "apps":
                            return appsFace;
                        case "clock":
                            return clockFace;
                        default:
                            return iconFace;
                        }
                    }
                    onLoaded: item.key = mod.m.key

                    transform: Scale {
                        origin.y: sketch.h / 2
                        yScale: sketch.flip ? -1 : 1
                    }

                }

            }

        }

        // the open module's panel: grown out of the pill, or popped up under it
        Item {
            id: panel

            readonly property var m: sketch.opened
            // the pill and the panel are one piece flush on the edge, then the
            // sides take the bar's own blend into the edge
            readonly property bool flushTop: sketch.morph ? Prefs.barFlush : sketch.notchedPop

            visible: panel.m !== null
            x: sketch.panelX
            y: sketch.panelY
            width: sketch.panelW
            height: (sketch.morph ? sketch.h : 0) + sketch.panelH

            Rectangle {
                anchors.fill: parent
                color: sketch.ink
                topLeftRadius: panel.flushTop ? 0 : sketch.panelR
                topRightRadius: panel.flushTop ? 0 : sketch.panelR
                bottomLeftRadius: sketch.panelR
                bottomRightRadius: sketch.panelR
            }

            // morphing out of a notch: its corners sweep into the edge
            Fillet {
                x: -width
                size: sketch.blend
                visible: sketch.morph && Prefs.barNotch
            }

            Fillet {
                x: panel.width
                size: sketch.blend
                mirrored: true
                visible: sketch.morph && Prefs.barNotch
            }

            // out of the full bar: into the strip, as the screen's corners are
            Fillet {
                x: -width
                y: sketch.h
                size: sketch.corner
                visible: sketch.morph && Prefs.barFull
            }

            Fillet {
                x: panel.width
                y: sketch.h
                size: sketch.corner
                mirrored: true
                visible: sketch.morph && Prefs.barFull
            }

            // a notched pop-up into the pill it hangs from: beside the shelf where
            // the pill is wider, above it where the shelf is
            Fillet {
                readonly property real room: panel.m ? panel.m.x - sketch.panelX : 0

                x: panel.room > 0 ? panel.room - width : -width
                y: panel.room > 0 ? -height : 0
                size: Math.max(0, Math.min(sketch.blend, Math.abs(panel.room), sketch.h / 2))
                flipped: panel.room > 0
                visible: sketch.notchedPop && panel.m !== null && Math.abs(panel.room) > 0.5
            }

            Fillet {
                readonly property real room: panel.m ? sketch.panelX + sketch.panelW - (panel.m.x + panel.m.w) : 0

                x: panel.room > 0 ? panel.width - panel.room : panel.width
                y: panel.room > 0 ? -height : 0
                size: Math.max(0, Math.min(sketch.blend, Math.abs(panel.room), sketch.h / 2))
                mirrored: true
                flipped: panel.room > 0
                visible: sketch.notchedPop && panel.m !== null && Math.abs(panel.room) > 0.5
            }

            // what the panel holds, in small: quick settings for the system
            // module, the month for the clock, a list for the rest
            Item {
                id: inside

                readonly property string kind: !panel.m ? "" : (panel.m.key === "system" ? "tiles" : (panel.m.key === "clock" ? "month" : "list"))

                x: sketch.panelPad
                y: (sketch.morph ? sketch.h : 0) + sketch.panelPad
                width: sketch.panelW - 2 * sketch.panelPad
                height: sketch.panelH - 2 * sketch.panelPad
                visible: sketch.detail

                transform: Scale {
                    origin.y: (sketch.panelH - 2 * sketch.panelPad) / 2
                    yScale: sketch.flip ? -1 : 1
                }

                Grid {
                    id: tiles

                    visible: inside.kind === "tiles"
                    columns: 3
                    spacing: sketch.tileGap

                    Repeater {
                        model: ["wifi", "bluetooth", "dark_mode", "do_not_disturb_on", "nightlight", "mic"]

                        Rectangle {
                            required property string modelData
                            required property int index
                            readonly property bool on: index < 2

                            width: (inside.width - 2 * sketch.tileGap) / 3
                            height: sketch.tileH
                            radius: on ? height / 2 : Theme.shapeLg * sketch.fit
                            color: on ? Theme.accent : Theme.bgTile

                            UI.Icon {
                                anchors.centerIn: parent
                                name: parent.modelData
                                size: Math.round(18 * sketch.pu)
                                fill: parent.on ? 1 : 0
                                color: parent.on ? Theme.fgAccent : Theme.text
                                animateFill: false
                            }

                        }

                    }

                }

                Rectangle {
                    visible: inside.kind === "tiles"
                    y: tiles.height + 2 * sketch.tileGap
                    width: inside.width
                    height: sketch.sliderH
                    radius: height / 2
                    color: Theme.bgTile

                    Rectangle {
                        width: parent.width * 0.62
                        height: parent.height
                        radius: height / 2
                        color: Theme.accent
                    }

                }

                // this month, today picked out
                Column {
                    visible: inside.kind === "month"
                    width: inside.width
                    spacing: sketch.tileGap

                    Text {
                        text: sketch.now.toLocaleDateString(I18n.locale, "MMMM yyyy") // i18n-skip
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.max(4, Theme.fs(14) * sketch.fit)
                        font.weight: Font.DemiBold
                    }

                    Grid {
                        id: month

                        readonly property int lead: (new Date(sketch.now.getFullYear(), sketch.now.getMonth(), 1).getDay() + 6) % 7
                        readonly property real cell: (inside.width - 6 * month.spacing) / 7

                        columns: 7
                        spacing: 2 * sketch.pu

                        Repeater {
                            model: 35

                            Item {
                                required property int index
                                readonly property int day: index - month.lead + 1
                                readonly property bool today: day === sketch.now.getDate()

                                width: month.cell
                                height: Math.min(month.cell, (inside.height - Theme.fs(18) * sketch.fit - sketch.tileGap) / 5 - month.spacing)

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: parent.today ? Math.min(parent.width, parent.height) : Math.max(1.5, 4 * sketch.pu)
                                    height: width
                                    radius: width / 2
                                    color: parent.today ? Theme.accent : Theme.alpha(Theme.text, 0.4)
                                    visible: parent.day >= 1 && parent.day <= 31
                                }

                            }

                        }

                    }

                }

                // rows: a mark and two lines each
                Column {
                    visible: inside.kind === "list"
                    width: inside.width
                    spacing: sketch.tileGap * 1.5

                    Repeater {
                        model: 3

                        Row {
                            required property int index

                            spacing: 10 * sketch.pu

                            Rectangle {
                                width: sketch.tileH * 0.78
                                height: width
                                radius: width / 2
                                color: parent.index === 0 ? Theme.accent : Theme.bgTile
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5 * sketch.pu

                                Rectangle {
                                    width: inside.width * (0.5 - 0.08 * parent.parent.index)
                                    height: Math.max(1.5, 6 * sketch.pu)
                                    radius: height / 2
                                    color: Theme.alpha(Theme.text, 0.55)
                                }

                                Rectangle {
                                    width: inside.width * (0.34 + 0.06 * parent.parent.index)
                                    height: Math.max(1.5, 5 * sketch.pu)
                                    radius: height / 2
                                    color: Theme.alpha(Theme.text, 0.25)
                                }

                            }

                        }

                    }

                }

            }

        }

    }

    transform: Scale {
        origin.y: sketch.height / 2
        yScale: sketch.flip ? -1 : 1
    }

    // a concave corner piece: the fill hugs the top and right of its box, the way
    // the lucidbar's flares draw (mirrored for left, flipped for upward)
    component Fillet: Shape {
        id: fil

        property real size: 0
        property real depth: fil.size
        property bool mirrored: false
        property bool flipped: false

        width: fil.size
        height: fil.depth
        preferredRendererType: Shape.CurveRenderer
        visible: fil.size > 0.3 && fil.depth > 0.3

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: sketch.ink
            startX: fil.size
            startY: fil.depth

            PathArc {
                x: 0
                y: 0
                radiusX: Math.max(0.01, fil.size)
                radiusY: Math.max(0.01, fil.depth)
                direction: PathArc.Counterclockwise
            }

            PathLine {
                x: fil.size
                y: 0
            }

            PathLine {
                x: fil.size
                y: fil.depth
            }

        }

        transform: Scale {
            xScale: fil.mirrored ? -1 : 1
            yScale: fil.flipped ? -1 : 1
            origin.x: fil.width / 2
            origin.y: fil.height / 2
        }

    }

    // the faces, each in screen units times the fit
    Component {
        id: wsFace

        Item {
            id: ws

            property string key: ""
            readonly property int focusedId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
            readonly property var used: {
                const out = {};
                for (const w of Hyprland.workspaces.values) {
                    if (w.id > 0 && Monitors.windowsOn(w).length > 0)
                        out[w.id] = true;

                }
                return out;
            }

            Row {
                anchors.centerIn: parent
                spacing: sketch.bd(7) * sketch.fit

                Repeater {
                    model: sketch.wsCount

                    Item {
                        required property int index
                        readonly property int wid: index + 1
                        readonly property bool here: wid === ws.focusedId

                        width: (here ? sketch.bd(22) : sketch.bd(12)) * sketch.fit
                        height: sketch.h

                        Rectangle {
                            anchors.centerIn: parent
                            visible: Prefs.workspacesStyle !== "numbers" || parent.here
                            width: parent.here ? parent.width : (ws.used[parent.wid] ? sketch.bd(9) : sketch.bd(6)) * sketch.fit
                            height: parent.here ? sketch.bd(12) * sketch.fit : width
                            radius: parent.here || !ws.used[parent.wid] ? height / 2 : sketch.bd(3) * sketch.fit
                            color: parent.here ? Theme.accent : Theme.alpha(Theme.text, ws.used[parent.wid] ? 0.75 : 0.35)
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: Prefs.workspacesStyle === "numbers"
                            text: parent.wid
                            color: parent.here ? Theme.fgAccent : Theme.alpha(Theme.text, ws.used[parent.wid] ? 0.9 : 0.45)
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.max(4, Theme.barFs(11) * sketch.fit)
                            font.weight: Font.DemiBold
                        }

                    }

                }

            }

        }

    }

    Component {
        id: windowFace

        Item {
            property string key: ""

            Row {
                anchors.centerIn: parent
                spacing: sketch.bd(8) * sketch.fit

                Image {
                    anchors.verticalCenter: parent.verticalCenter
                    width: sketch.bd(16) * sketch.fit
                    height: width
                    source: Qt.resolvedUrl("settings.svg")
                    sourceSize.width: Math.ceil(width * 2)
                    sourceSize.height: Math.ceil(height * 2)
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, sketch.bd(170) * sketch.fit)
                    elide: Text.ElideRight
                    text: titleMetrics.text
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.max(4, Theme.barFs(13) * sketch.fit)
                    font.weight: Font.DemiBold
                }

            }

        }

    }

    Component {
        id: mediaFace

        Item {
            property string key: ""

            Row {
                anchors.centerIn: parent
                spacing: sketch.bd(8) * sketch.fit

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: sketch.bd(18) * sketch.fit
                    height: width
                    radius: width / 2
                    color: Theme.primaryContainer

                    UI.Icon {
                        anchors.centerIn: parent
                        name: "music_note"
                        size: Math.round(sketch.bd(12) * sketch.fit)
                        color: Theme.fgPrimaryContainer
                        animateFill: false
                    }

                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, sketch.bd(150) * sketch.fit)
                    elide: Text.ElideRight
                    text: sketch.mediaText
                    color: Theme.subtext
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.max(4, Theme.barFs(13) * sketch.fit)
                }

            }

        }

    }

    Component {
        id: trayFace

        Item {
            property string key: ""

            Row {
                anchors.centerIn: parent

                Repeater {
                    model: sketch.trayItems.slice(0, 4)

                    Item {
                        required property var modelData

                        width: sketch.slotPx * sketch.fit
                        height: sketch.h

                        IconImage {
                            anchors.centerIn: parent
                            implicitSize: Math.round(sketch.bd(16) * sketch.fit)
                            source: parent.modelData.icon
                        }

                    }

                }

            }

        }

    }

    Component {
        id: startFace

        Item {
            property string key: ""

            UI.LauncherGrid {
                anchors.centerIn: parent
                width: Math.round(Math.min(sketch.h * 0.62, sketch.bd(20) * sketch.fit))
                height: width
            }

        }

    }

    Component {
        id: appsFace

        Item {
            property string key: ""

            Row {
                anchors.centerIn: parent

                Repeater {
                    model: sketch.apps.slice(0, 5)

                    Item {
                        required property var modelData

                        width: sketch.slotPx * sketch.fit
                        height: sketch.h

                        SketchAppIcon {
                            anchors.centerIn: parent
                            size: Math.round(sketch.slotPx * sketch.fit * 0.74)
                            appId: parent.modelData.appId || ""
                            iconName: parent.modelData.iconName || ""
                            name: parent.modelData.name || ""
                        }

                    }

                }

            }

        }

    }

    Component {
        id: clockFace

        Item {
            property string key: ""

            Row {
                anchors.centerIn: parent
                spacing: sketch.bd(8) * sketch.fit

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: sketch.dayText !== ""
                    text: sketch.dayText
                    color: Theme.accent
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.max(4, Theme.barFs(13) * sketch.fit)
                    font.weight: Font.Bold
                }

                Rectangle {
                    readonly property bool chip: Prefs.clockStyle !== "inline"

                    anchors.verticalCenter: parent.verticalCenter
                    width: timeText.implicitWidth + (chip ? sketch.bd(17) * sketch.fit : 0)
                    height: chip ? Math.min(sketch.h, sketch.h * 0.66) : timeText.implicitHeight
                    radius: height / 2
                    color: chip ? Theme.primary : "transparent"

                    Text {
                        id: timeText

                        anchors.centerIn: parent
                        text: sketch.timeText
                        color: parent.chip ? Theme.fgAccent : Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.max(4, Theme.barFs(13) * sketch.fit)
                        font.weight: Font.DemiBold
                    }

                }

            }

        }

    }

    Component {
        id: iconFace

        Item {
            id: icons

            property string key: ""
            readonly property var names: {
                switch (icons.key) {
                case "system":
                    return ["wifi", "volume_up", "battery_full"];
                case "notifications":
                    return ["notifications"];
                case "power":
                    return ["power_settings_new"];
                case "privacy":
                    return ["mic"];
                default:
                    const m = Prefs.barModuleAt(icons.key);
                    return [m ? m.icon : "circle"];
                }
            }

            Row {
                anchors.centerIn: parent
                spacing: sketch.bd(10) * sketch.fit

                Repeater {
                    model: icons.names

                    UI.Icon {
                        required property string modelData

                        name: modelData
                        size: Math.round(sketch.bd(17) * sketch.fit)
                        color: icons.key === "privacy" ? Theme.accent : Theme.text
                        animateFill: false
                    }

                }

            }

        }

    }

}
