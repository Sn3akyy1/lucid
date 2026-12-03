import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs
import qs.lucidui as UI

// the dock as the Dock page has it, drawn to scale and sat on the bottom edge
// of its parent: style, blend, size, padding, spacing, radius and margin, your
// pinned apps and the open ones. with detail, the icons and their marks; an app
// drawn hovered swells, lifts and names itself the way the real one does
Item {
    id: sketch

    // screen pixels to ours
    property real fit: 0.5
    property bool detail: true
    // the pinned apps, as pinned.json holds them
    property var apps: []
    // 0..1, how far an auto-hiding dock has dropped off the edge
    property real away: 0
    // an app drawn hovered for a moment, to show what a hover setting changed
    property int demoHover: -1

    readonly property int hoverAt: sketch.demoHover
    readonly property real slot: sketch.slotPx * sketch.fit
    readonly property real inset: Prefs.dockIconInset * sketch.fit
    readonly property real spacing: Theme.dp(Prefs.dockSpacing) * sketch.fit
    readonly property real tall: sketch.tallPx * sketch.fit
    readonly property real rad: Math.min(Theme.rad(Prefs.dockRadius) * sketch.fit, Theme.pill(sketch.tall))
    readonly property real itemRad: Prefs.dockItemRadius * sketch.fit
    readonly property real blend: Prefs.dockNotch ? Theme.dp(Prefs.dockNotchFlare) * sketch.fit : 0
    readonly property real splitGap: Theme.dp(Prefs.dockSplitGap) * sketch.fit
    readonly property real splitPad: Theme.dp(10) * sketch.fit
    readonly property real margin: Prefs.effectiveDockBottomMargin * sketch.fit
    readonly property color ink: Theme.bgOpaque
    readonly property real swell: 0.12 * Prefs.dockHoverEffect
    readonly property real lift: Theme.dp(9) * Prefs.dockHoverEffect * sketch.fit
    // which windows are open, for the marks and the running group
    readonly property var open: {
        const out = {};
        for (const t of ToplevelManager.toplevels.values) {
            const id = String(t.appId || "").toLowerCase();
            if (id === "")
                continue;

            out[id] = out[id] === true || t.activated;
        }
        return out;
    }
    readonly property var pinned: sketch.apps.map((a) => {
        const id = String(a.appId || "").toLowerCase();
        return {
            "appId": a.appId || "",
            "iconName": a.iconName || "",
            "name": a.name || "",
            "running": sketch.open[id] !== undefined,
            "focused": sketch.open[id] === true
        };
    })
    // open apps that are not pinned, the way the dock adds them after a divider
    readonly property var running: {
        if (!Prefs.dockShowRunning)
            return [];

        const have = {};
        for (const a of sketch.apps)
            have[String(a.appId || "").toLowerCase()] = true;
        const out = [];
        for (const t of ToplevelManager.toplevels.values) {
            const id = String(t.appId || "").toLowerCase();
            if (id === "" || have[id])
                continue;

            have[id] = true;
            const own = id === "org.quickshell";
            const entry = own ? null : DesktopEntries.heuristicLookup(t.appId);
            out.push({
                "appId": t.appId,
                "iconName": own ? Quickshell.shellDir + "/lucidprefs/settings.svg" : (entry ? entry.icon : t.appId),
                "name": own ? I18n.tr("Lucid Settings") : (entry ? entry.name : t.appId),
                "running": true,
                "focused": sketch.open[id] === true
            });
            if (out.length === 3)
                break;

        }
        return out;
    }
    // the groups' widths in screen pixels: the launcher, the pins, the open apps
    // and what parts them, so a preview can pick its zoom from the dock's size
    readonly property real slotPx: Theme.dp(Prefs.dockIconSize)
    readonly property real pinsPx: sketch.pinned.length > 0 ? sketch.pinned.length * sketch.slotPx + (sketch.pinned.length - 1) * Theme.dp(Prefs.dockSpacing) : 0
    readonly property real runPx: sketch.running.length > 0 ? sketch.running.length * sketch.slotPx + (sketch.running.length - 1) * Theme.dp(Prefs.dockSpacing) : 0
    readonly property real sepPx: Prefs.dockSplit ? Theme.dp(Prefs.dockSplitGap) + 2 * Theme.dp(10) : Theme.dp(21)
    readonly property real edgePx: Prefs.dockSplit ? Theme.dp(10) : Theme.dp(12)
    readonly property real widthPx: sketch.slotPx + (sketch.pinsPx > 0 ? sketch.sepPx + sketch.pinsPx : 0) + (sketch.runPx > 0 ? sketch.sepPx + sketch.runPx : 0) + 2 * sketch.edgePx
    readonly property real tallPx: sketch.slotPx + Theme.dp(20)
    readonly property real pinsW: sketch.pinsPx * sketch.fit
    readonly property real runW: sketch.runPx * sketch.fit
    readonly property real sep: sketch.sepPx * sketch.fit
    readonly property real edgePad: sketch.edgePx * sketch.fit
    readonly property real dockW: sketch.widthPx * sketch.fit
    readonly property real dockX: (sketch.width - sketch.dockW) / 2
    readonly property real dockY: sketch.height - sketch.margin - sketch.tall + (sketch.tall + sketch.margin + 2) * sketch.away
    // where each app sits along the row, launcher first
    readonly property var cells: {
        const out = [];
        let x = sketch.edgePad;
        out.push({
            "kind": "launcher",
            "x": x
        });
        x += sketch.slot;
        if (sketch.pinned.length > 0) {
            x += sketch.sep;
            for (let i = 0; i < sketch.pinned.length; i++) {
                out.push(Object.assign({
                    "kind": "app",
                    "x": x
                }, sketch.pinned[i]));
                x += sketch.slot + sketch.spacing;
            }
            x -= sketch.spacing;
        }
        if (sketch.running.length > 0) {
            x += sketch.sep;
            for (let j = 0; j < sketch.running.length; j++) {
                out.push(Object.assign({
                    "kind": "app",
                    "x": x
                }, sketch.running[j]));
                x += sketch.slot + sketch.spacing;
            }
        }
        return out;
    }

    // how much an app swells: the one under the pointer, and with Magnify its
    // neighbours a little less
    function boostAt(i) {
        if (sketch.hoverAt < 0)
            return 0;

        const d = Math.abs(i - sketch.hoverAt);
        if (d === 0)
            return sketch.swell;

        if (!Prefs.dockMagnify || d > 2)
            return 0;

        return sketch.swell * (d === 1 ? 0.55 : 0.2);
    }

    // the slab, or the three islands once split
    Item {
        id: body

        x: Math.round(sketch.dockX)
        y: Math.round(sketch.dockY)
        width: Math.round(sketch.dockW)
        height: Math.round(sketch.tall)

        // an island: the slab, every corner round
        Rectangle {
            anchors.fill: parent
            visible: !Prefs.dockSplit && !Prefs.dockNotch
            color: sketch.ink
            radius: sketch.rad
        }

        // a notch: the slab and the blends that sweep out along the screen's edge
        // as one path, so no seam of wallpaper shows where they meet
        Shape {
            id: notch

            // how far up the sides the blends reach: no further than they run
            // straight, as the dock has it
            readonly property real b: sketch.blend
            readonly property real d: Math.max(0, Math.min(sketch.blend, sketch.tall - sketch.rad))
            readonly property real r: sketch.rad
            readonly property real lx: notch.b
            readonly property real rx: notch.b + body.width
            readonly property real by: body.height

            visible: !Prefs.dockSplit && Prefs.dockNotch
            x: -notch.b
            width: body.width + 2 * notch.b
            height: body.height
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: sketch.ink
                startX: 0
                startY: notch.by

                PathArc {
                    x: notch.lx
                    y: notch.by - notch.d
                    radiusX: Math.max(0.01, notch.b)
                    radiusY: Math.max(0.01, notch.d)
                    direction: PathArc.Counterclockwise
                }

                PathLine {
                    x: notch.lx
                    y: notch.r
                }

                PathArc {
                    x: notch.lx + notch.r
                    y: 0
                    radiusX: Math.max(0.01, notch.r)
                    radiusY: Math.max(0.01, notch.r)
                    direction: PathArc.Clockwise
                }

                PathLine {
                    x: notch.rx - notch.r
                    y: 0
                }

                PathArc {
                    x: notch.rx
                    y: notch.r
                    radiusX: Math.max(0.01, notch.r)
                    radiusY: Math.max(0.01, notch.r)
                    direction: PathArc.Clockwise
                }

                PathLine {
                    x: notch.rx
                    y: notch.by - notch.d
                }

                PathArc {
                    x: notch.rx + notch.b
                    y: notch.by
                    radiusX: Math.max(0.01, notch.b)
                    radiusY: Math.max(0.01, notch.d)
                    direction: PathArc.Counterclockwise
                }

                PathLine {
                    x: 0
                    y: notch.by
                }

            }

        }

        Repeater {
            model: Prefs.dockSplit ? [[0, sketch.slot], [sketch.slot + sketch.sep, sketch.pinsW], [sketch.slot + (sketch.pinsW > 0 ? sketch.sep + sketch.pinsW : 0) + sketch.sep, sketch.runW]] : []

            Rectangle {
                required property var modelData

                visible: modelData[1] > 0
                x: modelData[0]
                width: modelData[1] + 2 * sketch.splitPad
                height: sketch.tall
                radius: Math.min(sketch.rad, width / 2, height / 2)
                color: sketch.ink
            }

        }

        // the dividers between the groups on one slab
        Repeater {
            model: Prefs.dockSplit ? [] : [sketch.edgePad + sketch.slot + sketch.sep / 2, sketch.runW > 0 ? sketch.edgePad + sketch.slot + (sketch.pinsW > 0 ? sketch.sep + sketch.pinsW : 0) + sketch.sep / 2 : -1]

            Rectangle {
                required property real modelData

                visible: modelData > 0
                x: Math.round(modelData)
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: Math.round(sketch.slot * 0.5)
                color: Theme.outline
            }

        }

        Repeater {
            model: sketch.cells

            Item {
                id: cell

                required property var modelData
                required property int index
                readonly property real boost: sketch.boostAt(cell.index)
                readonly property bool isHovered: cell.index === sketch.hoverAt

                x: cell.modelData.x
                y: (sketch.tall - sketch.slot) / 2 - (cell.isHovered ? sketch.lift : sketch.lift * cell.boost / Math.max(0.001, sketch.swell) * 0.5)
                width: sketch.slot
                height: sketch.slot
                scale: 1 + cell.boost
                transformOrigin: Item.Bottom

                Behavior on y {
                    NumberAnimation {
                        duration: Theme.durShort
                        easing.type: Easing.OutCubic
                    }

                }

                Behavior on scale {
                    NumberAnimation {
                        duration: Theme.durShort
                        easing.type: Easing.OutCubic
                    }

                }

                Rectangle {
                    anchors.fill: parent
                    radius: sketch.itemRad
                    color: Theme.text
                    opacity: cell.isHovered ? Theme.stateHover : 0
                }

                UI.LauncherGrid {
                    anchors.fill: parent
                    anchors.margins: sketch.inset
                    visible: sketch.detail && cell.modelData.kind === "launcher"
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: sketch.inset
                    radius: Math.max(0, sketch.itemRad - sketch.inset)
                    color: Theme.alpha(Theme.text, 0.3)
                    visible: !sketch.detail
                }

                Loader {
                    anchors.fill: parent
                    active: sketch.detail && cell.modelData.kind === "app"

                    sourceComponent: SketchAppIcon {
                        size: sketch.slot
                        inset: sketch.inset
                        radius: sketch.itemRad
                        tile: Prefs.dockIconTiles
                        appId: cell.modelData.appId
                        iconName: cell.modelData.iconName
                        name: cell.modelData.name
                    }

                }

                // a dot for an open app, a bar for the one in front
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    // the dock's own sizes, which follow the icon (sc() in DockItem)
                    y: parent.height + 3 * sketch.slot / 46
                    width: (cell.modelData.focused ? 16 : 5) * sketch.slot / 46
                    height: Math.max(1.5, 3 * sketch.slot / 46)
                    radius: height / 2
                    color: Theme.accent
                    visible: Prefs.dockShowIndicators && cell.modelData.running === true
                }

                // Tooltips: the name over the hovered app
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.top
                    anchors.bottomMargin: Theme.dp(10) * sketch.fit
                    width: tipText.implicitWidth + Theme.dp(20) * sketch.fit
                    height: tipText.implicitHeight + Theme.dp(10) * sketch.fit
                    radius: height / 2
                    color: Theme.bgOpaque
                    scale: 1 / cell.scale
                    transformOrigin: Item.Bottom
                    visible: sketch.detail && Prefs.dockShowTooltips && cell.isHovered && cell.modelData.kind === "app"

                    Text {
                        id: tipText

                        anchors.centerIn: parent
                        text: cell.modelData.name || ""
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.max(5, Theme.fs(12) * sketch.fit)
                        font.weight: Font.Medium
                    }

                }

            }

        }

    }

}
