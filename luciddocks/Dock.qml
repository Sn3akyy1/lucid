import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.lucidicons
import qs.lucidosd as OSD
import qs.lucidprefs as LP
import qs.lucidui as UI

PanelWindow {
    id: dockWindow

    PaletteFade {
        active: dockWindow.visible
    }

    PointerPoke {
    }

    property bool morphing: false
    property bool closingFromHidden: false
    readonly property bool dockBusy: dockWindow.menuInDock || dockWindow.dragging || (dockWindow.morphing && !dockWindow.launcherFromHidden && !dockWindow.closingFromHidden)
    property bool slidingAway: false
    readonly property bool heldByPointer: revealArea.containsMouse || restArea.containsMouse || (shellHover.hovered && !dockWindow.slidingAway)
    // on screen in its own right; a disabled dock never is
    readonly property bool dockWanted: Prefs.dockOn && (!dockWindow.hides || dockWindow.heldByPointer || Edit.active)
    // nor one stepping down for the osd's notch
    readonly property bool dockShown: dockWindow.dockWanted && !dockWindow.yieldsToOsd
    // shell.qml hands the osd over
    property var osd: null
    readonly property bool yieldsToOsd: !!dockWindow.osd && dockWindow.osd.holdsEdge && dockWindow.osd.screen === dockWindow.screen
    // with both notches the dock turns into the osd's card itself. the osd hands
    // itself over through stageOsd before it shows or goes
    readonly property bool osdHosted: !!dockWindow.osd && dockWindow.osd.dockHosts && dockWindow.osd.cardVisible
    // free to: notched, and nothing else holding it. the pointer on it is no hold:
    // it turns into the card under the pointer and back. a fullscreen window covers
    // the dock's layer but not the osd's, so over one the osd shows as its own card
    readonly property bool canHostOsd: Prefs.dockOn && Prefs.dockNotch && !dockWindow.dockBusy && !Edit.active && !dockWindow.editDragging && !dockWindow.underFullscreen
    readonly property bool underFullscreen: {
        const m = Hyprland.monitorFor(dockWindow.screen);
        return !!(m && m.activeWorkspace && m.activeWorkspace.hasFullscreen);
    }
    // a hidden dock the pointer brought up keeps its resting spot while it is the
    // card, so a pointer still there has it back in place after
    property bool osdPointerHold: false
    // the track came up under a resting pointer: no reach for it until the pointer
    // is off it once, or the card settled with the pointer elsewhere
    property bool osdHoverStale: false
    readonly property bool osdFaceHeld: !!dockWindow.osdFace && (dockWindow.osdFace.dragging || (dockWindow.osdFace.hovered && !dockWindow.osdHoverStale))
    // still the card while it sinks back into hiding after it
    property bool osdLeaving: false
    readonly property bool osdShaped: dockWindow.osdHosted || dockWindow.osdLeaving
    // came up from hiding already the card, so nothing on it morphs or fades
    property bool osdRising: false
    property bool osdMorphing: false
    // the two faces hand over in turn rather than both half there: ms, scaled where used
    property int osdFaceDelay: 0
    property int osdFaceFade: 0
    property int dockFaceDelay: 0
    property int dockFaceFade: 200
    readonly property int osdWidth: dockWindow.osd ? dockWindow.osd.targetWidth : 0
    readonly property int osdHeight: dockWindow.osd ? dockWindow.osd.targetHeight : 0
    readonly property var osdFace: osdFaceLoader.item
    // dynamic hiding only tucks the dock away while the workspace has windows
    readonly property bool hides: Prefs.dockAutoHide && (!Prefs.dockDynamicHide || dockWindow.dynamicHidden)
    readonly property bool dockRevealed: dockWindow.dockShown || dockWindow.dockBusy || dockWindow.osdHosted
    property bool launcherFromHidden: false
    // edit mode: the dock carried by its handle; pushed into the edge it notches,
    // pulled out of it it floats again
    property bool editDragging: false
    property real editStart: 0
    property real editMargin: 0
    readonly property bool editNotch: dockWindow.editDragging && dockWindow.editMargin <= Theme.dp(2)
    // with the bar on the bottom edge there is no dock, and the launcher stands on the
    // bar: on a notch or full bar it rises out of it, putting out a strip to its width;
    // over islands it floats a little above
    // a fullscreen window hides the bar's layer, so there it comes out of the screen edge
    readonly property bool onBar: {
        const m = Hyprland.monitorFor(dockWindow.screen);
        return Prefs.barHoldsBottom && !(m && m.activeWorkspace && m.activeWorkspace.hasFullscreen);
    }
    readonly property bool onFlushBar: dockWindow.onBar && Prefs.barFlush && dockWindow.launcherFromHidden
    // floating over the bar there is no edge to sink behind, so going away it fades too
    readonly property bool fadesOnBar: dockWindow.onBar && !dockWindow.onFlushBar
    readonly property bool renderAsNotch: dockWindow.onBar ? dockWindow.onFlushBar : ((Prefs.dockNotch && (!dockWindow.editDragging || dockWindow.editNotch)) || dockWindow.launcherFromHidden || dockWindow.editNotch)
    // the window ends on the bar's top, so going away it sinks into the bar
    readonly property int barLift: dockWindow.onBar ? Prefs.effectiveBarTopMargin + Theme.dp(Prefs.barHeight) : 0
    // a write to exclusiveZone puts exclusionMode back to Normal, so the mode is
    // asked for again once a move onto or off the bar has settled
    property int exclusionTick: 0
    // where it stands in screen x and how far it has risen, for the bar to meet it;
    // up until it has sunk out of sight, so the bar draws its strip only then
    readonly property var barCover: dockWindow.onFlushBar && shell.visible ? ({
        "l": (dockWindow.screen ? dockWindow.screen.width : dockWindow.width) / 2 - shell.width / 2,
        "r": (dockWindow.screen ? dockWindow.screen.width : dockWindow.width) / 2 + shell.width / 2,
        "up": dockWindow.dockRevealed || shell.height + shell.anchors.bottomMargin > 1
    }) : null
    // set by the bar: whether its own top runs on past each lower corner, so the
    // corner curves into it; past the bar's end the bar's strip meets it square
    property bool barUnderLeft: true
    property bool barUnderRight: true
    // split: the launcher, the pins and the running apps on islands of their own, which
    // close up into one slab as the launcher grows out of them and part again after
    readonly property int splitPad: Theme.dp(10)
    readonly property int splitGap: Theme.dp(Prefs.dockSplitGap)
    // 1 while the islands stand apart, 0 once they are one slab
    property real seam: 0
    readonly property bool splitWanted: Prefs.dockSplit && !dockWindow.menuInDock && !dockWindow.launcherFromHidden
    readonly property bool splitDrawn: Prefs.dockSplit && dockWindow.seam > 0.001

    onSplitWantedChanged: {
        seamApart.stop();
        seamTogether.stop();
        if (!Prefs.dockSplit) {
            dockWindow.seam = 0;
            return ;
        }
        if (dockWindow.splitWanted) {
            // a launcher on its way home has most of the way to shrink first
            seamWait.duration = shell.height > shell.implicitHeight + 1 ? Theme.ms(300) : 0;
            seamApart.restart();
        } else {
            seamTogether.restart();
        }
    }

    SequentialAnimation {
        id: seamApart

        PauseAnimation {
            id: seamWait
        }

        NumberAnimation {
            target: dockWindow
            property: "seam"
            to: 1
            duration: Theme.durDefaultSpatial
            easing.type: Easing.Bezier
            easing.bezierCurve: Theme.curveDefaultSpatial
        }

    }

    NumberAnimation {
        id: seamTogether

        target: dockWindow
        property: "seam"
        to: 0
        duration: Theme.durShort
        easing.type: Easing.Bezier
        easing.bezierCurve: Theme.easeEmphasizedAccel
    }

    // floating over the bar, it keeps the pop-up distance from it
    readonly property int placementMargin: dockWindow.onBar ? (dockWindow.onFlushBar ? 0 : Theme.dp(Prefs.barPopupGap)) : dockWindow.editDragging ? (dockWindow.editNotch ? 0 : Math.round(dockWindow.editMargin)) : (dockWindow.launcherFromHidden ? 0 : Prefs.effectiveDockBottomMargin)

    // the prefs first, while the drag still holds the dock where it is
    function commitEditPlacement() {
        if (dockWindow.editNotch) {
            if (!Prefs.dockNotch) {
                Edit.dockFloatStyle = Prefs.dockStyle;
                Prefs.dockStyle = "notch";
            }
        } else {
            if (Prefs.dockNotch)
                Prefs.dockStyle = Edit.dockFloatStyle || "island";

            Prefs.dockBottomMargin = Math.max(0, Math.min(60, Math.round(dockWindow.editMargin / Theme.uiScale)));
        }
        dockWindow.editDragging = false;
        Edit.dragging = false;
    }
    // wholly past the edge: a last row left on screen reads as a line. the blur
    // region's intersect keeps an off-surface shell from frosting the whole layer
    readonly property real hiddenOffset: dockWindow.dockRevealed ? 0 : -(shell.implicitHeight + dockWindow.placementMargin)
    // a disabled dock's panel exists only while the launcher is up or shrinking away
    readonly property bool shellShown: Prefs.dockOn || dockWindow.menuInDock || dockWindow.morphing

    onDockRevealedChanged: {
        if (dockWindow.dockRevealed) {
            dockWindow.slidingAway = false;
            slideAwayTimer.stop();
            if (!dockWindow.menuInDock && !dockWindow.morphing && !dockWindow.dragging && !dockWindow.snapPlacement)
                dockJelly.kickAfter(0.12, Math.round(Theme.durLong * 0.35));

        } else {
            dockWindow.slidingAway = true;
            slideAwayTimer.restart();
        }
    }

    Timer {
        id: slideAwayTimer

        interval: Theme.durLong
        onTriggered: dockWindow.slidingAway = false
    }

    // the monitor the dock sits on
    readonly property var dockMonitor: Hyprland.monitorFor(dockWindow.screen) || Hyprland.focusedMonitor
    // quickshell never marks a special workspace active, so this comes from the monitor
    readonly property string shownSpecial: {
        const o = dockWindow.dockMonitor ? dockWindow.dockMonitor.lastIpcObject : null;
        return o && o.specialWorkspace && o.specialWorkspace.name ? o.specialWorkspace.name : "";
    }
    // where the dock rests, down to the screen edge, in hyprland's coordinates
    readonly property rect dockFootprint: {
        const s = dockWindow.screen;
        if (!s)
            return Qt.rect(0, 0, 0, 0);

        const h = shell.implicitHeight + Prefs.effectiveDockBottomMargin;
        return Qt.rect(s.x + (s.width - shell.implicitWidth) / 2, s.y + s.height - h, shell.implicitWidth, h);
    }
    // the windows on screen: the monitor's workspace, plus a special one open over it
    readonly property var windowsOnScreen: {
        const out = {
            "inTheWay": false,
            "floating": false
        };
        const spaces = [dockWindow.dockMonitor ? dockWindow.dockMonitor.activeWorkspace : null];
        if (dockWindow.shownSpecial !== "") {
            for (const w of Hyprland.workspaces.values) {
                if (w.name === dockWindow.shownSpecial)
                    spaces.push(w);

            }
        }
        for (const ws of spaces) {
            if (!ws)
                continue;

            for (const t of Monitors.windowsOn(ws)) {
                const o = t.lastIpcObject;
                // no ipc data until the refresh an open event triggers
                if (!o || !o.at || !o.size || o.hidden)
                    continue;

                if (o.floating && !o.fullscreen)
                    out.floating = true;

                if (dockWindow.inTheWay(o))
                    out.inTheWay = true;

            }
        }
        return out;
    }
    readonly property bool workspaceBusy: dockWindow.windowsOnScreen.inTheWay
    readonly property bool dynamicWanted: Prefs.dockDynamicHide && dockWindow.workspaceBusy

    // a tiled window always counts; a floating one only where it touches the dock
    function inTheWay(o) {
        if (!o.floating || o.fullscreen)
            return true;

        const r = dockWindow.dockFootprint;
        return o.at[0] < r.x + r.width && o.at[0] + o.size[0] > r.x && o.at[1] < r.y + r.height && o.at[1] + o.size[1] > r.y;
    }
    // trails dynamicWanted, so a window flashing by or a quick run through
    // workspaces never moves the dock
    property bool dynamicHidden: false
    readonly property int dynamicHideDelay: 350
    readonly property int dynamicShowDelay: 500

    onDynamicWantedChanged: {
        if (dockWindow.dynamicHidden === dockWindow.dynamicWanted) {
            dynamicDelay.stop();
            return ;
        }
        dynamicDelay.interval = dockWindow.dynamicWanted ? dockWindow.dynamicHideDelay : dockWindow.dynamicShowDelay;
        dynamicDelay.restart();
    }

    Timer {
        id: dynamicDelay

        onTriggered: dockWindow.dynamicHidden = dockWindow.dynamicWanted
    }

    Timer {
        id: monitorRefresh

        interval: 8
        onTriggered: Hyprland.refreshMonitors()
    }

    property int shellResizeMs: Theme.ms(60)
    readonly property var morphCurve: [0.4, 0, 0.2, 1, 1, 1]
    // the shell's resize curve: the launcher's morph, or the osd's
    property var shellCurve: dockWindow.morphCurve
    // the shell as painted, jelly and all, sides on whole pixels: a flare meeting
    // one on a fractional line leaves a hairline of desktop between two soft edges
    readonly property real rawPaintX: shell.x + dockJelly.shiftX
    readonly property real rawPaintW: shell.width * dockJelly.xScale
    readonly property real paintX: Math.round(dockWindow.rawPaintX)
    readonly property real paintW: Math.round(dockWindow.rawPaintX + dockWindow.rawPaintW) - dockWindow.paintX
    readonly property real paintSX: shell.width > 0 ? dockWindow.paintW / shell.width : 1
    readonly property real paintY: shell.y + dockJelly.shiftY
    readonly property real paintH: shell.height * dockJelly.yScale
    // the edge blends beside a notch
    readonly property int blendSize: dockWindow.renderAsNotch && shell.visible ? Theme.dp(Prefs.dockNotchFlare) : 0
    // how far up the side the blends reach: no further than it runs straight. past
    // where the top corner starts to round, the curve's tip would stand off it in
    // a step, so a short card (the osd) takes them as quarter ellipses
    readonly property int blendDepth: Math.max(0, Math.min(dockWindow.blendSize, Math.floor(dockWindow.paintH - shell.radius)))
    readonly property real blendY: dockWindow.paintY + dockWindow.paintH - dockWindow.blendDepth

    // a drag reads the shell's resting geometry, so nothing wobbles under one
    onDraggingChanged: {
        if (dockWindow.dragging)
            dockJelly.rest();

    }

    // the one way in from outside the dock — the launcher's modes are its
    // own search prefixes, so callers pass the prefix they want
    function openLauncher(query) {
        dockWindow.setSearchText(query);
        dockWindow.aimLauncher();
        dockWindow.menuOpen = true;
    }

    // with the dock off the launcher belongs to no display, so it opens on the
    // one being worked on; with the dock on it grows out of the dock and stays
    // there. shell.qml moves the window, so this runs before menuOpen flips
    property var launcherScreen: null
    // dropped once the dock is back on, or once that display is unplugged:
    // a surface sent to a dead display is never drawn
    readonly property var launcherPlacement: !Prefs.dockOn && dockWindow.launcherScreen && Quickshell.screens.indexOf(dockWindow.launcherScreen) >= 0 ? dockWindow.launcherScreen : null

    function aimLauncher() {
        if (dockWindow.menuOpen)
            return ;

        dockWindow.launcherScreen = Prefs.dockOn ? null : Monitors.focusedScreen;
    }

    function pulseMorph() {
        dockWindow.shellResizeMs = Theme.ms(480);
        dockWindow.shellCurve = dockWindow.morphCurve;
        dockWindow.dockFaceDelay = 0;
        dockWindow.dockFaceFade = 200;
        dockWindow.morphing = true;
        morphTimer.restart();
    }

    function morphOsd(ms, curve) {
        dockWindow.shellResizeMs = ms;
        dockWindow.shellCurve = curve;
        dockWindow.osdMorphing = true;
        osdMorphTimer.interval = ms + Theme.ms(40);
        osdMorphTimer.restart();
    }

    // the osd is about to show as the dock, or to leave it. the morph is set up
    // here, before the shape changes: a Behavior reads its animation as it starts
    function stageOsd(show) {
        if (show === dockWindow.osdHosted)
            return ;

        osdLeave.stop();
        dockWindow.osdLeaving = false;
        if (show) {
            dockWindow.osdHoverStale = dockWindow.heldByPointer;
            dockWindow.osdPointerHold = dockWindow.heldByPointer && dockWindow.hides;
            // on screen, or still sliding away, it morphs in place; tucked away it
            // comes up already the card, on the dock's own way up
            dockWindow.osdRising = !dockWindow.dockShown && !dockWindow.slidingAway;
            dockWindow.osdFaceDelay = dockWindow.osdRising ? 0 : 100;
            dockWindow.osdFaceFade = dockWindow.osdRising ? 0 : 150;
            dockWindow.dockFaceDelay = 0;
            dockWindow.dockFaceFade = 110;
            if (!dockWindow.osdRising) {
                dockWindow.morphOsd(Theme.durEnter, Theme.easeEmphasizedDecel);
                dockJelly.kickAfter(0.1, Math.round(Theme.durEnter * 0.35));
            }
            return ;
        }
        // whatever else keeps it up keeps it there, so it turns back into the dock
        // in place. otherwise it sinks as the card and turns back out of sight
        if (dockWindow.dockShown || dockWindow.dockBusy) {
            dockWindow.osdRising = false;
            dockWindow.osdFaceDelay = 0;
            dockWindow.osdFaceFade = 100;
            dockWindow.dockFaceDelay = 90;
            dockWindow.dockFaceFade = 200;
            if (!dockWindow.menuInDock) {
                dockWindow.morphOsd(Theme.durLong, dockWindow.morphCurve);
                dockJelly.kickAfter(-0.1, Math.round(Theme.durLong * 0.85));
            }
        } else {
            dockWindow.osdPointerHold = false;
            dockWindow.osdLeaving = true;
            osdLeave.restart();
        }
    }

    // a step on the card it has turned into
    function jiggle(amp) {
        dockJelly.kick(amp);
    }

    // the card changing kind while the dock is it, volume to caps lock say
    onOsdWidthChanged: if (dockWindow.osdShaped && !dockWindow.menuInDock)
        dockWindow.morphOsd(Theme.durMedium, Theme.easeEmphasizedDecel)
    onOsdHeightChanged: if (dockWindow.osdShaped && !dockWindow.menuInDock)
        dockWindow.morphOsd(Theme.durMedium, Theme.easeEmphasizedDecel)

    Timer {
        id: osdMorphTimer

        onTriggered: {
            dockWindow.osdMorphing = false;
            dockWindow.dockFaceDelay = 0;
            dockWindow.dockFaceFade = 200;
            if (!dockWindow.osdFace || !dockWindow.osdFace.hovered)
                dockWindow.osdHoverStale = false;

            if (!dockWindow.osdShaped)
                dockWindow.osdPointerHold = false;

            if (!dockWindow.morphing) {
                dockWindow.shellResizeMs = Theme.ms(60);
                dockWindow.shellCurve = dockWindow.morphCurve;
            }
        }
    }

    // down and out of sight: the dock again
    Timer {
        id: osdLeave

        interval: Theme.durLong
        onTriggered: {
            dockWindow.osdFaceDelay = 0;
            dockWindow.osdFaceFade = 0;
            dockWindow.osdLeaving = false;
            dockWindow.osdRising = false;
        }
    }

    Connections {
        function onHoveredChanged() {
            if (!dockWindow.osdFace.hovered)
                dockWindow.osdHoverStale = false;

        }

        target: dockWindow.osdFace
        ignoreUnknownSignals: true
    }

    property bool snapPlacement: false
    property int contentFadeDelay: 0
    property bool menuOpen: false
    // a bar's Start module linked to the Apps module (shell.qml hands it over) takes
    // the launcher in the dock's stead, unless the dock's own button asked for it
    property var barLauncher: null
    property bool openedFromDock: false
    // where it is this time. both from the same inputs, so they never disagree
    readonly property bool menuInDock: dockWindow.menuOpen && (dockWindow.openedFromDock || !dockWindow.barLauncher)
    readonly property var launcherHost: dockWindow.menuOpen && !dockWindow.openedFromDock ? dockWindow.barLauncher : null
    // the module the face is lent to, from when it hosts until its panel has shut again
    property var faceLent: null

    onLauncherHostChanged: {
        if (dockWindow.launcherHost)
            dockWindow.faceLent = dockWindow.launcherHost;

    }
    // a Start module that stops hosting while open (unlinked, say) shuts it
    onBarLauncherChanged: {
        if (dockWindow.menuOpen && !dockWindow.openedFromDock)
            dockWindow.menuOpen = false;

    }

    function returnFace(host) {
        if (dockWindow.faceLent === host && dockWindow.launcherHost !== host)
            dockWindow.faceLent = null;

    }
    // the launcher face is ~64mb of delegates and nothing shows it until the
    // menu opens, so it is built on the first open and then kept
    property bool launcherBuilt: false

    // every write to the search field goes through here, so the face is built
    // before anything tries to set text on it
    // the wallpaper picker opens on the tab of what is on the desktop: Live for a
    // video. exact is the Pictures / Live switch asking for one tab in particular
    function setSearchText(text, exact) {
        if (text === ">wallpaper" && !exact && Prefs.liveWallpapers && LiveWall.isVideo(dockWindow.appliedWallpaper))
            text = ">live";

        dockWindow.launcherBuilt = true;
        if (launcherLoader.item)
            launcherLoader.item.searchText = text;
    }

    onMenuOpenChanged: {
        if (dockWindow.menuOpen)
            dockWindow.launcherBuilt = true;
        else
            dockWindow.openedFromDock = false;
        powerDisarm.stop();
        dockWindow.armedPower = "";
        // window titles only reach lastIpcObject on a refresh, and search reads them
        if (dockWindow.menuOpen)
            toplevelRefresh.restart();

        if (dockWindow.menuOpen) {
            // opened on the picker it was shut on: the mode stays the same, so
            // onModeChanged never rescans, and the strip would be as it was left
            if (dockWindow.pickerMode && Date.now() - wallpaperScanner.lastAsk > 400) {
                dockWindow.syncStripToCurrent(true);
                wallpaperScanner.scan();
                dockWindow.wallpaperArmed = false;
                wallpaperArmTimer.restart();
            }
        } else {
            dockWindow.dropStaleTemps();
            dockWindow.syncStripToCurrent();
        }
    }

    // the dock grows into the launcher only while it is in the dock; lent to a bar
    // module, the dock stays as it is
    onMenuInDockChanged: {
        if (dockWindow.menuInDock)
            dockWindow.faceLent = null;

        dockWindow.pulseMorph();
        // the launcher's momentum carries it past and back; a dock on screen squashes
        // as it lands, one tucked away has nowhere to land
        if (dockWindow.menuInDock)
            dockJelly.kickAfter(Math.min(0.045, Theme.dp(26) / Math.max(1, dockWindow.menuHeight)), Math.round(Theme.ms(480) * 0.68));
        else if (!dockWindow.launcherFromHidden)
            dockJelly.kickAfter(-0.12, Math.round(Theme.ms(480) * 0.85));
        dockWindow.contentFadeDelay = dockWindow.menuInDock ? 190 : 0;
        if (dockWindow.menuInDock) {
            // no dock on screen means it was opened from elsewhere, so it notches.
            // one only stepping down for the osd's notch is on its way back up
            dockWindow.launcherFromHidden = !dockWindow.dockWanted;
            dockWindow.closingFromHidden = false;
            dockWindow.snapPlacement = true;
            snapClear.restart();
        } else if (dockWindow.launcherFromHidden) {
            dockWindow.closingFromHidden = true;
            hideAfterClose.restart();
        } else {
            dockWindow.launcherFromHidden = false;
        }
    }

    // a wallpaper from outside the folder is listed only while it is on the
    // desktop. once it is not, it goes while the picker is shut, so the next
    // open never shows it, not even for a frame before the rescan lands
    function dropStaleTemps() {
        var fresh = (rows) => {
            return rows.filter((r) => {
                return !r.temp || r.path === wallpaperState.current;
            });
        };
        dockWindow.wallRows = {
            "wallpaper": fresh(dockWindow.wallRows.wallpaper),
            "live": fresh(dockWindow.wallRows.live)
        };
        var models = [wallpapersModel, liveModel];
        for (var m = 0; m < models.length; m++) {
            for (var i = models[m].count - 1; i >= 0; i--) {
                var row = models[m].get(i);
                if (row.temp && row.path !== wallpaperState.current)
                    models[m].remove(i);

            }
        }
        // shut, it goes back to the tab the wallpaper in use is in: swapping the
        // strip's model while the picker is being built leaves its cards overlapping
        var here = dockWindow.folderOfCurrent();
        if (here !== null)
            dockWindow.wallFolder = here;

        dockWindow.refillPicker();
    }

    Timer {
        id: hideAfterClose

        interval: Theme.durLong
        onTriggered: dockWindow.launcherFromHidden = false
    }

    Timer {
        id: snapClear

        interval: 16
        onTriggered: dockWindow.snapPlacement = false
    }

    onMenuWidthChanged: if (dockWindow.menuInDock)
        dockWindow.pulseMorph()
    onMenuHeightChanged: if (dockWindow.menuInDock)
        dockWindow.pulseMorph()

    Timer {
        id: morphTimer

        interval: Theme.ms(520)
        onTriggered: {
            dockWindow.morphing = false;
            if (!dockWindow.osdMorphing)
                dockWindow.shellResizeMs = Theme.ms(60);

            dockWindow.closingFromHidden = false;
        }
    }

    property string fallbackWallpaper: Qt.resolvedUrl("../assets/fallback.jpg").toString().replace("file://", "")
    property var scannedApps: []
    readonly property string currentTheme: Prefs.currentTheme
    property string pendingWallpaper: ""
    property point pendingOrigin: Qt.point(-1, -1)
    property string appliedWallpaper: ""
    // what the picker asked set-wallpaper.sh for since the desktop last caught up
    property var requestedWallpapers: ({})
    property bool wallpaperArmed: false
    // a pin on its way to the desktop keeps the dock up, or the drag would lose its source
    readonly property bool dragging: pinnedRow.dragging || pinnedRow.sending || runningRow.dragging
    // an in-dock drag takes the whole window for input; a pin in the air to the desktop must
    // not, or the window (most of the screen's lower part) takes the drop instead of the desktop
    readonly property bool maskWhole: (pinnedRow.dragging && !pinnedRow.sending) || runningRow.dragging || dockWindow.editDragging

    readonly property var clientsData: {
        var out = [];
        var tl = Monitors.windows;
        for (var i = 0; i < tl.length; i++) {
            var o = tl[i].lastIpcObject;
            if (o && o.class)
                out.push(o);

        }
        return out;
    }
    readonly property int activeWorkspaceId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
    readonly property string focusedAddress: {
        var t = Hyprland.activeToplevel;
        return t && t.lastIpcObject && t.lastIpcObject.address ? t.lastIpcObject.address : "";
    }

    // quickshell only fills lastIpcObject on an explicit refresh, so without
    // this a new window waits out the poll below before it reaches the dock
    Timer {
        id: toplevelRefresh

        interval: 8
        onTriggered: Hyprland.refreshToplevels()
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            switch (event.name) {
            case "openwindow":
            case "closewindow":
            case "movewindow":
            case "movewindowv2":
                toplevelRefresh.restart();
                break;
            case "activespecial":
            case "activespecialv2":
                if (Prefs.dockDynamicHide)
                    monitorRefresh.restart();

                break;
            // fresh floating geometry for dynamic hiding
            case "changefloatingmode":
            case "fullscreen":
            case "workspacev2":
                if (Prefs.dockDynamicHide)
                    toplevelRefresh.restart();

                break;
            }
        }
    }

    // safety net for anything the events above miss
    Timer {
        interval: 4000
        // floating windows move without an event, so dynamic hiding keeps checking
        running: dockWindow.visible && (dockWindow.menuOpen || dockWindow.dockRevealed || (Prefs.dockDynamicHide && dockWindow.windowsOnScreen.floating))
        repeat: true
        onTriggered: Hyprland.refreshToplevels()
    }

    onClientsDataChanged: {
        dockWindow.syncRunningApps();
        // open windows are search results too
        if (dockWindow.menuOpen && dockWindow.mode === "apps" && dockWindow.filterQuery !== "" && Prefs.launcherWindows)
            dockWindow.rebuildResults();

    }

    // every one of these changes the rows or their measured height, and the
    // height is cached rather than bound
    Connections {
        target: Prefs

        function onLauncherDensityChanged() {
            dockWindow.rebuildResults();
        }

        function onLauncherContentScaleChanged() {
            dockWindow.rebuildResults();
        }

        function onLauncherRowsChanged() {
            dockWindow.rebuildResults();
        }

        function onLauncherFrequentFirstChanged() {
            dockWindow.rebuildResults();
        }

        function onLauncherCalculatorChanged() {
            dockWindow.rebuildResults();
        }

        function onLauncherSettingsResultsChanged() {
            dockWindow.rebuildResults();
        }

        function onLauncherWebRowChanged() {
            dockWindow.rebuildResults();
        }

        function onLauncherHiddenAppsChanged() {
            dockWindow.rebuildResults();
        }

        function onLauncherWindowsChanged() {
            dockWindow.rebuildResults();
        }

        function onLauncherAppActionsChanged() {
            dockWindow.rebuildResults();
        }

        function onLauncherAppDescriptionsChanged() {
            dockWindow.rebuildResults();
        }

        function onLauncherPowerSearchChanged() {
            dockWindow.rebuildResults();
        }

        function onLauncherAddressFirstChanged() {
            dockWindow.rebuildResults();
        }

    }

    readonly property string rawQuery: launcherLoader.item ? launcherLoader.item.searchText : ""

    function modeFor(raw) {
        var q = raw.toLowerCase();
        if (q.indexOf(">wallpaper") === 0)
            return "wallpaper";

        if (q.indexOf(">theme") === 0)
            return "theme";

        if (q.indexOf(">clip") === 0)
            return "clipboard";

        if (q.indexOf(">live") === 0)
            return "live";

        if (q.indexOf(">") === 0)
            return "commands";

        // single-character prefixes: ? searches the web, $ runs a command, : finds an emoji
        if (q.indexOf("?") === 0)
            return "web";

        if (q.indexOf("$") === 0)
            return "run";

        if (q.indexOf(":") === 0)
            return "emoji";

        return "apps";
    }

    function prefixFor(mode) {
        if (mode === "wallpaper")
            return ">wallpaper";

        if (mode === "theme")
            return ">theme";

        if (mode === "clipboard")
            return ">clip";

        if (mode === "live")
            return ">live";

        if (mode === "commands")
            return ">";

        if (mode === "web")
            return "?";

        if (mode === "run")
            return "$";

        if (mode === "emoji")
            return ":";

        return "";
    }

    function queryFor(raw) {
        return raw.substring(dockWindow.prefixFor(dockWindow.modeFor(raw)).length).trim();
    }

    readonly property string mode: dockWindow.modeFor(dockWindow.rawQuery)
    // the mode the panel is showing. it trails `mode` while the face fades the
    // old one out, so the panel takes the new size along with the new rows
    readonly property string shownMode: launcherLoader.item ? launcherLoader.item.displayMode : dockWindow.mode
    readonly property bool shownPicker: dockWindow.shownMode === "wallpaper" || dockWindow.shownMode === "live"
    // pictures and videos share the picker: one tab each
    readonly property bool pickerMode: dockWindow.mode === "wallpaper" || dockWindow.mode === "live"
    // the cards on show: Pictures and Live trade theirs at the swap too
    readonly property var pickerModel: dockWindow.pickerModelFor(dockWindow.shownMode)
    readonly property string filterQuery: dockWindow.queryFor(dockWindow.rawQuery)
    // everything the scan found, by kind; the models above hold one tab's worth,
    // or what a search matched across every folder
    property var wallRows: ({
        "wallpaper": [],
        "live": []
    })
    // the subfolder whose tab was picked, "" for the folder itself
    property string wallFolder: ""
    // the picker opened before its first scan knew where the wallpaper in use is:
    // the scan settles the tab before it fills, or the strip took two models in a row
    property bool wallFollowCurrent: false
    readonly property string wallKind: dockWindow.shownMode === "live" ? "live" : "wallpaper"
    readonly property var wallFolders: dockWindow.foldersOf(dockWindow.wallKind)
    // a folder with no subfolders keeps the picker as it always was
    readonly property bool wallFoldersOn: dockWindow.wallFolders.length > 1
    readonly property string wallFolderShown: dockWindow.folderShownFor(dockWindow.wallKind)
    readonly property bool wallSearching: dockWindow.pickerMode && dockWindow.filterQuery !== ""
    readonly property int wallFolderBarH: dockWindow.wallFoldersOn ? Theme.dp(32) + Theme.dp(12) : 0

    onRawQueryChanged: {
        // a new query never inherits an armed restart
        powerDisarm.stop();
        dockWindow.armedPower = "";
        // another mode's rows wait for the face to fade the old ones out; it
        // calls back on swapped(), and that rebuild reads the query as it is then
        if (launcherLoader.item && launcherLoader.item.holdFor(dockWindow.modeFor(dockWindow.rawQuery)))
            return ;

        dockWindow.rebuildResults();
        // the face already reset itself, but against the pre-rebuild rows
        if (launcherLoader.item)
            launcherLoader.item.resetSelection();

        // a search in the picker looks through every folder
        if (dockWindow.pickerMode && dockWindow.refillPicker())
            dockWindow.syncStripToCurrent(true);

    }
    // onModeChanged reads the mode itself: pickerMode and pickerModel may not
    // have caught up with it yet when the handler runs
    onModeChanged: {
        if (dockWindow.mode === "wallpaper" || dockWindow.mode === "live") {
            // it opens on the tab the wallpaper in use is in
            var here = dockWindow.folderOfCurrent();
            if (here !== null)
                dockWindow.wallFolder = here;

            dockWindow.wallFollowCurrent = here === null;
            dockWindow.refillPicker();
            // the cards outlive the menu, so the strip is on the current picture
            // from the first frame rather than once the rescan lands; on the
            // other tab (Pictures while a video plays) it starts at the first.
            // while the face fades the old mode out, that waits for the swap
            if (!launcherLoader.item || !launcherLoader.item.holdFor(dockWindow.mode))
                dockWindow.syncStripToCurrent(true);

            wallpaperScanner.scan();
            dockWindow.wallpaperArmed = false;
            wallpaperArmTimer.restart();
        } else {
            dockWindow.wallpaperArmed = false;
        }
        if (dockWindow.mode === "clipboard")
            Clip.refresh();

    }

    readonly property var allCommands: [{
        "id": "wallpaper",
        "name": I18n.tr("Choose Wallpaper"),
        "desc": I18n.tr("Browse and set a new desktop wallpaper"),
        "glyph": DockIcons.wallpaper
    }, {
        "id": "shuffle",
        "name": I18n.tr("Shuffle Wallpaper"),
        "desc": I18n.tr("Pick a random wallpaper from this theme's folder"),
        "glyph": DockIcons.shuffle
    }, {
        "id": "theme",
        "name": I18n.tr("Switch Theme"),
        "desc": I18n.tr("Change the colour scheme"),
        "glyph": DockIcons.palette
    }, {
        "id": "clipboard",
        "name": I18n.tr("Clipboard History"),
        "desc": I18n.tr("Copy something you copied earlier"),
        "glyph": DockIcons.clipboard
    }, {
        "id": "power",
        "name": I18n.tr("Power"),
        "desc": I18n.tr("The full-screen way out: lock, sleep, log out, restart"),
        "glyph": DockIcons.power
    }, {
        "id": "keyboard",
        "name": I18n.tr("On-Screen Keyboard"),
        "desc": I18n.tr("Type with the pointer when there is no keyboard"),
        "glyph": DockIcons.keyboard
    }, {
        "id": "emoji",
        "name": I18n.tr("Emoji"),
        "desc": I18n.tr("Type : and a word, Return copies it"),
        "glyph": "mood"
    }, {
        "id": "run",
        "name": I18n.tr("Run a Command"),
        "desc": I18n.tr("Type $ and a command line"),
        "glyph": "terminal_2"
    }, {
        "id": "web",
        "name": I18n.tr("Search the Web"),
        "desc": I18n.tr("Type ? and what you are looking for"),
        "glyph": "travel_explore"
    }, {
        "id": "edit",
        "name": I18n.tr("Edit Desktop"),
        "desc": I18n.tr("Move the bar's modules, restyle the bar and the dock, right on the desktop"),
        "glyph": "edit"
    }, {
        "id": "settings",
        "name": I18n.tr("Settings"),
        "desc": I18n.tr("Open Lucid's settings"),
        "glyph": DockIcons.settings
    }]
    readonly property var searchEngines: ({
        "duckduckgo": {
            "name": "DuckDuckGo",
            "url": "https://duckduckgo.com/?q="
        },
        "google": {
            "name": I18n.tr("Google"),
            "url": "https://www.google.com/search?q="
        },
        "brave": {
            "name": I18n.tr("Brave Search"),
            "url": "https://search.brave.com/search?q="
        },
        "startpage": {
            "name": I18n.tr("Startpage"),
            "url": "https://www.startpage.com/do/search?q="
        },
        "kagi": {
            "name": I18n.tr("Kagi"),
            "url": "https://kagi.com/search?q="
        }
    })
    readonly property var engine: dockWindow.searchEngines[Prefs.launcherSearchEngine] || dockWindow.searchEngines.duckduckgo
    property var emojiList: []
    property bool emojiWanted: false
    // shared with the settings app, see Prefs.themeCatalogue
    readonly property var allThemes: Prefs.themeCatalogue

    readonly property int iconSlot: Theme.dp(Prefs.dockIconSize)
    readonly property int iconGap: Theme.dp(Prefs.dockSpacing)
    readonly property int slotPitch: dockWindow.iconSlot + dockWindow.iconGap
    readonly property real maxDockWidth: dockWindow.screen ? dockWindow.screen.width : 1920
    property real dragHeadroom: Theme.dp(220)

    // the results Settings -> Launcher -> Rows asks for, each at its tallest (two
    // lines), so the count runs out before the room does
    readonly property real menuRowsRoom: Math.max(1, Prefs.launcherRows) * (Prefs.launcherRowTwo + Prefs.launcherRowGap) - Prefs.launcherRowGap + Prefs.launcherListPad
    // the surface: the screen's height, the drag headroom included. fixed, not
    // fitted to the rows: hyprland animates a layer that changes size, so a
    // surface following the rows slid the whole dock on every step of it
    readonly property int menuMaxHeight: Math.round((dockWindow.screen ? dockWindow.screen.height : 1080) - dockWindow.dragHeadroom)
    // how much of the panel is chrome, not results
    readonly property int panelPadding: Theme.dp(36)
    readonly property int wallCardCount: 5
    readonly property int wallCardGap: Theme.dp(10)
    readonly property int wallHeroW: Math.max(Theme.dp(280), Math.min(Theme.dp(420), Math.round(dockWindow.maxDockWidth * 0.177)))
    readonly property int wallHeroH: Math.round(dockWindow.wallHeroW * 0.62)
    // Settings -> Theme -> Strip: how fast the neighbours shrink (mid and small as shares of the hero)
    readonly property var wallSteps: ({
        "soft": [0.82, 0.64],
        "normal": [0.70, 0.44],
        "steep": [0.56, 0.30]
    })[Prefs.wallpaperStripSteps] || [0.70, 0.44]
    readonly property int wallMidW: Math.round(dockWindow.wallHeroW * dockWindow.wallSteps[0])
    readonly property int wallMidH: Math.round(dockWindow.wallMidW * 0.62)
    readonly property int wallSmallW: Math.round(dockWindow.wallHeroW * dockWindow.wallSteps[1])
    readonly property int wallSmallH: Math.round(dockWindow.wallSmallW * 0.62)
    // a fourth, tiny tier when the strip shows three neighbours on each side
    readonly property int wallTinyW: Math.round(dockWindow.wallSmallW * 0.68)
    readonly property int wallTinyH: Math.round(dockWindow.wallTinyW * 0.62)
    // the panel's width for the other styles, which lay themselves out in whatever
    // they are given: what the strip takes with its default look, so that a wide
    // strip (soft steps, three neighbours) does not widen the panel for them too
    readonly property int wallBaseWidth: dockWindow.wallHeroW + 2 * (Math.round(dockWindow.wallHeroW * 0.70) + dockWindow.wallCardGap) + 2 * (Math.round(dockWindow.wallHeroW * 0.44) + dockWindow.wallCardGap)
    readonly property int wallStripWidth: dockWindow.wallHeroW + 2 * (dockWindow.wallMidW + dockWindow.wallCardGap) + 2 * (dockWindow.wallSmallW + dockWindow.wallCardGap) + (Prefs.wallpaperStripSides === 3 ? 2 * (dockWindow.wallTinyW + dockWindow.wallCardGap) : 0)
    readonly property int wallHoverRoom: Theme.dp(12)
    // Tiles: the panel is cut to its grid. More rows make it taller and fewer
    // wallpapers narrower, instead of the tiles shrinking to fit a fixed panel
    readonly property bool wallIsTiles: Prefs.wallpaperPickerStyle === "tiles"
    readonly property int wallTilesRows: Math.max(2, Math.min(5, Math.round(Prefs.wallpaperTilesRows) || 2))
    readonly property int wallTilesBase: Math.round(dockWindow.wallHeroH * 0.5)
    // what the grid leaves around itself: a margin above, the caption and one below
    readonly property int wallTilesChrome: Theme.dp(56)
    // a grid may stand taller than the other panels (it grows with its rows) but not
    // past this; only then do the tiles shrink, and the width follows the real size
    readonly property real wallTilesContentMax: Math.max(dockWindow.menuContentMax, Math.round((dockWindow.screen ? dockWindow.screen.height : 1080) * 0.62))
    readonly property int wallTilesTile: Math.max(Theme.dp(40), Math.min(dockWindow.wallTilesBase, Math.floor((dockWindow.wallTilesContentMax - dockWindow.wallTilesChrome - dockWindow.wallFolderBarH) / dockWindow.wallTilesRows)))
    readonly property int wallTilesCellW: Prefs.wallpaperTilesAspect === "wide" ? Math.round(dockWindow.wallTilesTile * 16 / 9) : dockWindow.wallTilesTile
    // the Pictures / Live switch beside the picker, and the gap after it; only once
    // the folder holds a video, so a folder of pictures keeps the plain picker
    readonly property bool wallHasVideos: dockWindow.wallRows.live.length > 0 || LiveWall.isVideo(dockWindow.appliedWallpaper)
    readonly property int wallKindRailWidth: Prefs.liveWallpapers && dockWindow.wallHasVideos ? Theme.dp(108) : 0
    // with folder tabs, the fullest folder sets it, so the panel holds its width from tab to tab
    readonly property int wallTilesCount: dockWindow.wallFoldersOn ? Math.max(dockWindow.pickerModel.count, dockWindow.wallFolders.reduce((n, f) => {
        return Math.max(n, f.count);
    }, 0)) : dockWindow.pickerModel.count
    readonly property int wallTilesWidth: Math.ceil(dockWindow.wallTilesCount / dockWindow.wallTilesRows) * dockWindow.wallTilesCellW + Theme.dp(24)
    // Pills: the row with every wallpaper in it, when that is narrower than the
    // panel, so a short folder doesn't leave the panel wider than its pills
    // (from WallpaperPills.qml's pillW, fullPillMax and openW)
    readonly property int wallPillsWidth: {
        var slims = Math.max(0, dockWindow.pickerModel.count - 1);
        var gap = dockWindow.wallCardGap;
        var row;
        if (Prefs.wallpaperPillsShape === "full")
            row = Math.max(dockWindow.wallHeroW + slims * (64 + gap), Math.ceil(slims * (64 + gap) / 0.6));
        else if (Prefs.wallpaperPillsShape === "wave")
            row = Math.round(dockWindow.wallHeroW * 0.9) + slims * (40 + gap);
        else
            row = dockWindow.wallHeroW + slims * (52 + gap);
        // the tabs need the room, and a short folder must not narrow the panel under them
        if (dockWindow.wallFoldersOn)
            return dockWindow.wallBaseWidth + dockWindow.wallHoverRoom;

        return Math.min(dockWindow.wallBaseWidth + dockWindow.wallHoverRoom, row);
    }

    readonly property real menuWidth: {
        if (dockWindow.shownPicker) {
            if (dockWindow.wallIsTiles)
                return Math.min(Math.max(Prefs.launcherPanelWidth, dockWindow.wallTilesWidth + dockWindow.wallKindRailWidth + dockWindow.panelPadding + dockWindow.wallHoverRoom), dockWindow.maxDockWidth - 48);

            if (Prefs.wallpaperPickerStyle === "pills")
                return Math.min(Math.max(Prefs.launcherPanelWidth, dockWindow.wallPillsWidth + dockWindow.wallKindRailWidth + dockWindow.panelPadding), dockWindow.maxDockWidth - 48);

            return Math.min((Prefs.wallpaperPickerStyle === "strip" ? dockWindow.wallStripWidth : dockWindow.wallBaseWidth) + dockWindow.wallKindRailWidth + dockWindow.panelPadding + dockWindow.wallHoverRoom, dockWindow.maxDockWidth - 48);
        }

        // the list plus its preview pane
        if (dockWindow.shownMode === "clipboard")
            return Math.min(Math.round(Prefs.launcherPanelWidth * 1.4), dockWindow.maxDockWidth - 48);

        return Math.min(Prefs.launcherPanelWidth, dockWindow.maxDockWidth - 48);
    }
    property real resultsHeight: 0
    property int resultCount: 0
    // the rows asked for, or what the screen leaves once it is out of room
    readonly property real menuContentMax: Math.min(dockWindow.menuRowsRoom, dockWindow.menuMaxHeight - dockWindow.panelPadding - Prefs.launcherChromeH)
    // with no rows the panel is as tall as the empty state, not a fixed floor that cut it
    readonly property real menuContentMin: dockWindow.resultsHeight > 0 || !launcherLoader.item ? Theme.dp(70) : Math.max(Theme.dp(70), launcherLoader.item.emptyHeight)
    readonly property real menuHeight: {
        var content;
        if (dockWindow.shownPicker)
            content = (dockWindow.wallIsTiles ? dockWindow.wallTilesRows * dockWindow.wallTilesTile + dockWindow.wallTilesChrome : dockWindow.wallHeroH + Theme.dp(70)) + dockWindow.wallFolderBarH;
        // fixed, so deleting entries doesn't shrink the preview under the cursor
        else if (dockWindow.shownMode === "clipboard")
            content = dockWindow.menuContentMax;
        else
            content = Math.max(dockWindow.menuContentMin, dockWindow.resultsHeight);
        return Math.round(dockWindow.panelPadding + Prefs.launcherChromeH + content);
    }

    readonly property var classIndex: {
        var idx = {};
        for (var i = 0; i < dockWindow.scannedApps.length; i++) {
            var a = dockWindow.scannedApps[i];
            var keys = [];
            if (a.wmClass !== "")
                keys.push(a.wmClass.toLowerCase());

            keys.push(a.base.toLowerCase());
            keys.push(a.name.toLowerCase());
            for (var k = 0; k < keys.length; k++) {
                if (keys[k] !== "" && idx[keys[k]] === undefined)
                    idx[keys[k]] = a;

            }
        }
        return idx;
    }

    readonly property var desktopIndex: {
        var idx = {};
        for (var i = 0; i < dockWindow.scannedApps.length; i++) {
            var a = dockWindow.scannedApps[i];
            if (a.base !== "")
                idx[a.base.toLowerCase()] = a;

        }
        return idx;
    }

    readonly property var pinnedCommands: {
        var cmds = {};
        for (var i = 0; i < appListModel.count; i++) cmds[appListModel.get(i).command] = i;
        return cmds;
    }

    function entryForClass(cls) {
        var key = cls.toLowerCase();
        var hit = dockWindow.classIndex[key];
        if (hit)
            return hit;

        var dot = key.lastIndexOf(".");
        if (dot > 0 && dot < key.length - 1)
            return dockWindow.classIndex[key.substring(dot + 1)] || null;

        return null;
    }

    // the bar's apps module lists the same pins, by the same icons
    readonly property var pinnedList: pinnedAdapter.pinnedApps

    function iconFor(name) {
        return IconTheme.resolve(name);
    }

    // the bar's scratchpad stash goes through this so it shows the icons the dock shows
    function iconForClass(cls) {
        if (!cls || cls === "")
            return "";

        var entry = dockWindow.entryForClass(cls);
        return IconTheme.resolve(entry && entry.iconName !== "" ? entry.iconName : cls);
    }

    readonly property var pinnedAppIds: {
        var ids = {};
        for (var i = 0; i < appListModel.count; i++) {
            var appId = appListModel.get(i).appId;
            if (appId !== "")
                ids[appId.toLowerCase()] = true;

        }
        return ids;
    }

    function makeRow(kind, key, title, subtitle, opts) {
        opts = opts || {};
        return {
            "kind": kind,
            "key": key,
            "title": title,
            "subtitle": subtitle,
            "iconName": opts.iconName || "",
            "glyph": opts.glyph || "",
            "emoji": opts.emoji || "",
            "swatchBg": opts.swatchBg || "",
            "swatchAccent": opts.swatchAccent || "",
            "trailing": opts.trailing || "",
            "thumb": opts.thumb || "",
            "running": opts.running === true,
            "disabled": opts.disabled === true,
            "selectable": opts.selectable !== false,
            "payload": opts.payload || "",
            // the app's tile in lucid's icons, "" to keep its own
            "appSlot": opts.appSlot || ""
        };
    }

    function slotOfApp(app) {
        return app ? LucidIcons.appSlot(app.base, app.wmClass, app.iconName, app.name, app.cats) : "";
    }

    function headerRow(title) {
        return dockWindow.makeRow("header", "hdr-" + title, title, "", {
            "selectable": false
        });
    }

    function matchScore(app, q) {
        var s = dockWindow.nameScore(app.name, app.search, app.initials, q);
        // lucid's own apps answer to their name in the shell's language too
        var shown = OwnApps.shown(app.base, app.name);
        var desc = OwnApps.shown(app.base, app.desc);
        if (shown !== app.name || desc !== app.desc) {
            const initials = shown.split(/[\s\-_]+/).map(function(w) {
                return w.charAt(0);
            }).join("").toLowerCase();
            s = Math.max(s, dockWindow.nameScore(shown, (shown + " " + desc).toLowerCase(), initials, q));
        }
        return s;
    }

    function nameScore(name, search, initials, q) {
        var n = name.toLowerCase();
        if (n.indexOf(q) === 0)
            return 100;

        // a word-boundary hit beats a hit buried mid-word
        if (n.indexOf(" " + q) !== -1)
            return 90;

        if (n.indexOf(q) !== -1)
            return 80;

        if (search.indexOf(q) !== -1)
            return 50;

        // initials: "vsc" finds "Visual Studio Code"
        if (initials.indexOf(q) === 0)
            return 70;

        var i = 0;
        for (var c = 0; c < n.length && i < q.length; c++) {
            if (n.charAt(c) === q.charAt(i))
                i++;

        }
        return i === q.length ? 20 : -1;
    }

    function appRows(q) {
        var counts = usageAdapter.counts || {};
        var scored = [];
        for (var i = 0; i < dockWindow.scannedApps.length; i++) {
            var app = dockWindow.scannedApps[i];
            if (Prefs.isLauncherHidden(app.base))
                continue;

            var score = q !== "" ? dockWindow.matchScore(app, q) : 0;
            if (q !== "" && score < 0)
                continue;

            scored.push({
                "app": app,
                "score": score,
                "uses": counts[app.name.toLowerCase()] || 0
            });
        }
        scored.sort(function(a, b) {
            if (a.score !== b.score)
                return b.score - a.score;

            if (a.uses !== b.uses)
                return b.uses - a.uses;

            return OwnApps.shown(a.app.base, a.app.name).toLowerCase() < OwnApps.shown(b.app.base, b.app.name).toLowerCase() ? -1 : 1;
        });
        return scored;
    }

    // settings pages whose name or keywords hold every word typed
    function settingRows(q, limit) {
        var words = q.split(/\s+/).filter(function(w) {
            return w !== "";
        });
        if (words.length === 0)
            return [];

        var out = [];
        for (var i = 0; i < Prefs.settingsPages.length && out.length < limit; i++) {
            var pg = Prefs.settingsPages[i];
            var hay = (pg.label + " " + pg.title + " " + (pg.keys || "")).toLowerCase();
            if (!words.every(function(w) {
                return hay.indexOf(w) >= 0;
            }))
                continue;

            out.push(dockWindow.makeRow("setting", "set-" + pg.key, pg.title, pg.blurb, {
                "glyph": pg.icon,
                "payload": pg.key
            }));
        }
        return out;
    }

    // the names of every application with a window open, so a result can carry
    // the dock's own running mark
    readonly property var runningAppNames: {
        var out = {};
        for (var i = 0; i < dockWindow.clientsData.length; i++) {
            var entry = dockWindow.entryForClass(dockWindow.clientsData[i].class);
            if (entry)
                out[entry.name] = true;

        }
        return out;
    }

    // the rows carry text made when they were built
    Connections {
        function onStringsChanged() {
            if (dockWindow.menuOpen)
                dockWindow.rebuildResults();

        }

        target: I18n
    }

    onRunningAppNamesChanged: {
        if (dockWindow.menuOpen)
            dockWindow.rebuildResults();

    }

    function rowForApp(app) {
        return dockWindow.makeRow("app", "app-" + app.name, OwnApps.shown(app.base, app.name), Prefs.launcherAppDescriptions ? OwnApps.shown(app.base, app.desc) : "", {
            "iconName": app.iconName,
            "appSlot": dockWindow.slotOfApp(app),
            "payload": app.command,
            "running": dockWindow.runningAppNames[app.name] === true
        });
    }

    function looksUrl(q) {
        return /^(https?:\/\/)?[\w-]+(\.[\w-]+)+(\/\S*)?$/.test(q) && q.indexOf(" ") === -1;
    }

    function urlRow(q) {
        return dockWindow.makeRow("web", "web-url", I18n.tr("Open %1", q), I18n.tr("In your browser"), {
            "glyph": "open_in_new",
            "payload": /^https?:/.test(q) ? q : "https://" + q
        });
    }

    function webRow(q, searchOnly) {
        if (dockWindow.looksUrl(q) && !searchOnly)
            return dockWindow.makeRow("web", "web-url", I18n.tr("Open %1", q), I18n.tr("In your browser"), {
            "glyph": "open_in_new",
            "payload": /^https?:/.test(q) ? q : "https://" + q
        });

        return dockWindow.makeRow("web", "web-search", I18n.tr("Search %1 for “%2”", dockWindow.engine.name, q), I18n.tr("Opens in your browser"), {
            "glyph": "travel_explore",
            "payload": dockWindow.engine.url + encodeURIComponent(q)
        });
    }

    // found by a typed search, beside the apps. restart, shut down and log out
    // want a second Return, as on the session screen
    readonly property var powerCommands: Power.actions.map((a) => {
        const more = {
            "lock": [I18n.tr("Lock the session"), "screen", ""],
            "suspend": [I18n.tr("Sleep, keeping the session in memory"), "sleep", ""],
            "logout": [I18n.tr("End the session"), I18n.tr("sign out exit"), I18n.tr("log out")],
            "reboot": [I18n.tr("Reboot the computer"), "reboot", "restart"],
            "shutdown": [I18n.tr("Power the computer off"), I18n.tr("shutdown poweroff power off"), I18n.tr("shut down")]
        }[a.id] || ["", "", ""];
        return {
            "id": a.id,
            "name": a.label,
            "desc": more[0],
            "keywords": more[1],
            "confirm": more[2],
            "glyph": a.icon
        };
    })

    // 100 at the start, 90 at a word start, 80 anywhere, -1 when absent
    function textScore(text, q) {
        var at = text.indexOf(q);
        if (at === -1)
            return -1;

        if (at === 0)
            return 100;

        return text.indexOf(" " + q) !== -1 ? 90 : 80;
    }

    // every word of the query somewhere in the text, in any order
    function wordsIn(text, q) {
        var words = q.split(/\s+/);
        for (var i = 0; i < words.length; i++) {
            if (words[i] !== "" && text.indexOf(words[i]) === -1)
                return false;

        }
        return true;
    }

    // short queries only match names, or every command turns up for one letter
    function commandScore(cmd, q) {
        if (q.length < 2)
            return -1;

        var s = dockWindow.textScore(cmd.name.toLowerCase(), q);
        if (s === 80 && q.length < 3)
            s = -1;

        if (s >= 0)
            return s;

        if (q.length < 3)
            return -1;

        return dockWindow.wordsIn((cmd.name + " " + cmd.desc + " " + (cmd.keywords || "")).toLowerCase(), q) ? 60 : -1;
    }

    function windowScore(client, app, q) {
        var best = -1;
        if (app) {
            // no loose letter-by-letter hits: a window is there to be switched to on purpose
            var byApp = dockWindow.matchScore(app, q);
            if (byApp >= 50)
                best = byApp;

        } else {
            best = dockWindow.textScore(client.class.toLowerCase(), q);
        }
        var title = (client.title || "").toLowerCase();
        if (q.length >= 2) {
            var byTitle = dockWindow.textScore(title, q);
            // a title hit ranks under the same hit on the app's own name
            if (byTitle >= 0)
                best = Math.max(best, byTitle - 15);
            else if (q.length >= 3 && dockWindow.wordsIn(title, q))
                best = Math.max(best, 55);
        }
        // the window behind the launcher is the one least likely wanted
        if (best >= 0 && client.address === dockWindow.focusedAddress)
            best -= 25;

        return best;
    }

    readonly property var kindRank: ({
        "window": 0,
        "app": 1,
        "command": 2,
        "power": 3,
        "action": 4
    })

    // score, then kind, then each kind's own order (carried in tie, since sort isn't stable)
    function byRank(items) {
        return items.sort(function(x, y) {
            if (x.score !== y.score)
                return y.score - x.score;

            var k = dockWindow.kindRank[x.kind] - dockWindow.kindRank[y.kind];
            return k !== 0 ? k : x.tie - y.tie;
        });
    }

    function rowForWindow(client, app) {
        var name = app ? OwnApps.shown(app.base, app.name) : client.class;
        var ws = client.workspace ? client.workspace.name : "";
        // special workspaces keep their own name, numbered ones read as words
        if (ws !== "" && client.workspace.id > 0)
            ws = I18n.tr("Workspace %1", ws);
        else if (ws.indexOf("special:") === 0)
            ws = ws.substring(8);
        return dockWindow.makeRow("window", "win-" + client.address, client.title && client.title !== "" ? client.title : name, ws !== "" ? name + " · " + ws : name, {
            "iconName": app ? app.iconName : client.class,
            "appSlot": app ? dockWindow.slotOfApp(app) : LucidIcons.slotFor(client.class, client.class, ""),
            "payload": client.address
        });
    }

    // nested rows sit under their app, so they drop the icon and the app name
    function rowForAction(app, action, nested) {
        return dockWindow.makeRow("action", "act-" + app.name + "-" + action.name, OwnApps.shown(app.base, action.name), nested ? "" : OwnApps.shown(app.base, app.name), {
            "iconName": nested ? "" : app.iconName,
            "appSlot": nested ? "" : dockWindow.slotOfApp(app),
            "glyph": nested ? "chevron_right" : "",
            "payload": JSON.stringify({
                "app": app.name,
                "command": action.command
            })
        });
    }

    // a typed search: windows, apps, commands, the power actions and apps' own
    // actions in one ranking, an address first when nothing matches it better
    function searchRows(text, q, rows, scoredApps) {
        var ranked = [];
        for (var a = 0; a < scoredApps.length; a++) ranked.push({
            "kind": "app",
            "score": scoredApps[a].score,
            "tie": a,
            "app": scoredApps[a].app
        })
        if (Prefs.launcherWindows) {
            var wins = [];
            for (var w = 0; w < dockWindow.clientsData.length; w++) {
                var c = dockWindow.clientsData[w];
                if (!c.address)
                    continue;

                var owner = dockWindow.entryForClass(c.class);
                var ws = dockWindow.windowScore(c, owner, q);
                if (ws >= 0)
                    wins.push({
                    "kind": "window",
                    "score": ws,
                    // most recently focused first
                    "tie": c.focusHistoryID === undefined ? 999 : c.focusHistoryID,
                    "client": c,
                    "app": owner
                });

            }
            ranked = ranked.concat(dockWindow.byRank(wins).slice(0, 6));
        }
        for (var m = 0; m < dockWindow.allCommands.length; m++) {
            var cs = dockWindow.commandScore(dockWindow.allCommands[m], q);
            if (cs >= 0)
                ranked.push({
                "kind": "command",
                "score": cs,
                "tie": m,
                "cmd": dockWindow.allCommands[m]
            });

        }
        // never from two letters: "re" shouldn't put Restart one Return away
        if (Prefs.launcherPowerSearch && q.length >= 3) {
            for (var pw = 0; pw < dockWindow.powerCommands.length; pw++) {
                var ps = dockWindow.commandScore(dockWindow.powerCommands[pw], q);
                if (ps >= 0)
                    ranked.push({
                    "kind": "power",
                    "score": ps,
                    "tie": pw,
                    "cmd": dockWindow.powerCommands[pw]
                });

            }
        }
        ranked = dockWindow.byRank(ranked);
        // the leading app, on a real name hit, lists its actions right under it
        var expanded = null;
        if (Prefs.launcherAppActions) {
            for (var r = 0; r < ranked.length; r++) {
                if (ranked[r].kind !== "app")
                    continue;

                if (ranked[r].score >= 90 && ranked[r].app.actions.length > 0)
                    expanded = ranked[r].app;

                break;
            }
        }
        if (Prefs.launcherAppActions && q.length >= 3) {
            var acts = [];
            for (var p = 0; p < dockWindow.scannedApps.length; p++) {
                var host = dockWindow.scannedApps[p];
                if (host === expanded || Prefs.isLauncherHidden(host.base))
                    continue;

                for (var x = 0; x < host.actions.length; x++) {
                    var act = host.actions[x];
                    const actShown = OwnApps.shown(host.base, act.name);
                    var actScore = Math.max(dockWindow.textScore(act.name.toLowerCase(), q), actShown !== act.name ? dockWindow.textScore(actShown.toLowerCase(), q) : -1);
                    // "zen private" finds Zen's New Private Window
                    if (actScore < 0 && (dockWindow.wordsIn((host.name + " " + act.name).toLowerCase(), q) || dockWindow.wordsIn((OwnApps.shown(host.base, host.name) + " " + actShown).toLowerCase(), q)))
                        actScore = 65;

                    // below the apps: "new" is mostly a way to find an app
                    if (actScore >= 0)
                        acts.push({
                        "kind": "action",
                        "score": actScore - 20,
                        "tie": acts.length,
                        "app": host,
                        "action": act
                    });

                }
            }
            ranked = dockWindow.byRank(ranked.concat(dockWindow.byRank(acts).slice(0, 5)));
        }
        // an address beats weak name matches, not a real hit
        if (Prefs.launcherAddressFirst && dockWindow.looksUrl(text) && (ranked.length === 0 || ranked[0].score < 80))
            rows.push(dockWindow.urlRow(text));

        for (var i = 0; i < ranked.length; i++) {
            var it = ranked[i];
            if (it.kind === "window") {
                rows.push(dockWindow.rowForWindow(it.client, it.app));
            } else if (it.kind === "app") {
                rows.push(dockWindow.rowForApp(it.app));
                if (it.app === expanded) {
                    for (var n = 0; n < Math.min(5, expanded.actions.length); n++) rows.push(dockWindow.rowForAction(expanded, expanded.actions[n], true))
                }
            } else if (it.kind === "action") {
                rows.push(dockWindow.rowForAction(it.app, it.action, false));
            } else if (it.kind === "command") {
                rows.push(dockWindow.makeRow("command", "cmd-" + it.cmd.id, it.cmd.name, it.cmd.desc, {
                    "glyph": it.cmd.glyph,
                    "payload": it.cmd.id
                }));
            } else if (it.kind === "power") {
                var armed = dockWindow.armedPower === it.cmd.id;
                rows.push(dockWindow.makeRow("power", "pow-" + it.cmd.id, it.cmd.name, armed ? "Press Return again to " + it.cmd.confirm : it.cmd.desc, {
                    "glyph": it.cmd.glyph,
                    "payload": it.cmd.id
                }));
            }
        }
    }

    // the power action waiting on a second press; one at a time, for rows and buttons alike
    property string armedPower: ""

    onArmedPowerChanged: {
        if (dockWindow.menuOpen && dockWindow.mode === "apps" && dockWindow.filterQuery !== "")
            dockWindow.rebuildResults();

    }

    Timer {
        id: powerDisarm

        interval: 3000
        onTriggered: dockWindow.armedPower = ""
    }

    // restart, shut down and log out lose unsaved work: the first press only arms them
    function requestPower(id) {
        var risky = id === "reboot" || id === "shutdown" || id === "logout";
        if (risky && dockWindow.armedPower !== id) {
            dockWindow.armedPower = id;
            powerDisarm.restart();
            return ;
        }
        powerDisarm.stop();
        dockWindow.armedPower = "";
        dockWindow.menuOpen = false;
        Power.run(id);
    }

    // after the launcher lets go of the keyboard, or its focus grab hands focus back behind us
    Timer {
        id: windowFocus

        property string address: ""

        interval: 60
        onTriggered: Hyprland.dispatch("hl.dsp.focus({ window = \"address:" + windowFocus.address + "\" })")
    }

    function emojiRows(q, limit) {
        var words = q.toLowerCase().split(/\s+/).filter((x) => {
            return x !== "";
        });
        var out = [];
        var list = dockWindow.emojiList;
        for (var i = 0; i < list.length && out.length < limit; i++) {
            var em = list[i];
            var hay = em.n + " " + (em.k || "");
            if (words.length && !words.every((x) => {
                return hay.indexOf(x) >= 0;
            }))
                continue;

            out.push(dockWindow.makeRow("emoji", "emoji-" + i, em.n, "", {
                "emoji": em.e,
                "payload": em.e
            }));
        }
        return out;
    }

    function rebuildResults() {
        // nothing lands under a fade-out (a clipboard refresh, a window opening):
        // the swap rebuilds once it is out of sight
        if (launcherLoader.item && launcherLoader.item.holding)
            return ;

        var raw = dockWindow.rawQuery;
        var mode = dockWindow.modeFor(raw);
        var rows = [];
        var q = dockWindow.queryFor(raw).toLowerCase();
        if (mode === "apps") {
            var calc = Prefs.launcherCalculator ? DockCalc.evaluate(dockWindow.queryFor(raw)) : "";
            if (calc !== "")
                rows.push(dockWindow.makeRow("calc", "calc", calc, dockWindow.queryFor(raw), {
                    "glyph": DockIcons.equals,
                    "payload": calc
                }));

            var scored = dockWindow.appRows(q);
            if (q === "") {
                var rest = scored.slice().sort(function(a, b) {
                    return OwnApps.shown(a.app.base, a.app.name).toLowerCase() < OwnApps.shown(b.app.base, b.app.name).toLowerCase() ? -1 : 1;
                });
                var often = Prefs.launcherFrequentFirst ? scored.filter(function(x) {
                    return x.uses > 0;
                }).sort(function(a, b) {
                    return b.uses - a.uses;
                }).slice(0, 5) : [];
                // one frequent app ahead of a full alphabet is not worth the break
                if (often.length < 2)
                    often = [];

                if (often.length > 0) {
                    rows.push(dockWindow.headerRow(I18n.tr("Frequent")));
                    for (var f = 0; f < often.length; f++) rows.push(dockWindow.rowForApp(often[f].app));
                    rows.push(dockWindow.headerRow(I18n.tr("All apps")));
                }
                for (var r = 0; r < rest.length; r++) rows.push(dockWindow.rowForApp(rest[r].app));
            } else {
                dockWindow.searchRows(dockWindow.queryFor(raw), q, rows, scored);
                var addressUp = rows.length > 0 && rows[0].key === "web-url";
                var pages = Prefs.launcherSettingsResults ? dockWindow.settingRows(q, 3) : [];
                if (pages.length > 0) {
                    rows.push(dockWindow.headerRow(I18n.tr("Settings")));
                    rows = rows.concat(pages);
                }
                if (Prefs.launcherWebRow && calc === "") {
                    rows.push(dockWindow.headerRow(I18n.tr("Web")));
                    rows.push(dockWindow.webRow(dockWindow.queryFor(raw), addressUp));
                }
            }
        } else if (mode === "commands") {
            for (var c = 0; c < dockWindow.allCommands.length; c++) {
                var cmd = dockWindow.allCommands[c];
                if (q === "" || cmd.name.toLowerCase().indexOf(q) !== -1)
                    rows.push(dockWindow.makeRow("command", "cmd-" + cmd.id, cmd.name, cmd.desc, {
                        "glyph": cmd.glyph,
                        "payload": cmd.id
                    }));

            }
            if (q !== "") {
                var found = Prefs.launcherSettingsResults ? dockWindow.settingRows(q, 6) : [];
                if (found.length > 0) {
                    rows.push(dockWindow.headerRow(I18n.tr("Settings")));
                    rows = rows.concat(found);
                }
            }
        } else if (mode === "web") {
            var wq = dockWindow.queryFor(raw);
            if (wq !== "")
                rows.push(dockWindow.webRow(wq));
            else
                rows.push(dockWindow.headerRow(I18n.tr("Type what to search %1 for", dockWindow.engine.name)));
        } else if (mode === "run") {
            var line = dockWindow.queryFor(raw);
            if (line !== "") {
                rows.push(dockWindow.makeRow("run", "run-bg", I18n.tr("Run  %1", line), I18n.tr("In the background"), {
                    "glyph": "play_arrow",
                    "payload": line
                }));
                rows.push(dockWindow.makeRow("runterm", "run-term", I18n.tr("Run in a terminal"), I18n.tr("Keeps the window open to read the output"), {
                    "glyph": "terminal_2",
                    "payload": line
                }));
            } else {
                rows.push(dockWindow.headerRow(I18n.tr("Type a command line to run")));
            }
        } else if (mode === "emoji") {
            dockWindow.emojiWanted = true;

            rows = dockWindow.emojiRows(q, 48);
        } else if (mode === "clipboard") {
            var ents = Clip.entries;
            for (var e = 0; e < ents.length; e++) {
                var ent = ents[e];
                if (q !== "" && ent.preview.toLowerCase().indexOf(q) === -1)
                    continue;

                rows.push(dockWindow.makeRow("clip", "clip-" + ent.id, ent.preview, ent.meta, {
                    "glyph": dockWindow.clipGlyph(ent),
                    "thumb": ent.isImage ? ent.id : "",
                    "swatchBg": ent.kind === "color" ? ent.color : "",
                    "payload": ent.id
                }));
            }
        } else if (mode === "theme") {
            for (var t = 0; t < dockWindow.allThemes.length; t++) {
                var th = dockWindow.allThemes[t];
                if (q !== "" && th.name.toLowerCase().indexOf(q) === -1)
                    continue;

                rows.push(dockWindow.makeRow("theme", "theme-" + th.id, th.name, th.desc, {
                    "swatchBg": th.swatchBg,
                    "swatchAccent": th.swatchAccent,
                    "trailing": th.id === dockWindow.currentTheme ? "check" : "",
                    "payload": th.id
                }));
            }
        }
        dockWindow.syncResults(rows);
    }

    function syncResults(rows) {
        // a key can repeat: frequent apps show up again in the full list
        var wanted = {};
        for (var j = 0; j < rows.length; j++) wanted[rows[j].key] = (wanted[rows[j].key] || 0) + 1;
        for (var i = resultsModel.count - 1; i >= 0; i--) {
            var key = resultsModel.get(i).key;
            if (!wanted[key])
                resultsModel.remove(i, 1);
            else
                wanted[key]--;
        }
        for (var k = 0; k < rows.length; k++) {
            var existing = -1;
            for (var m = k; m < resultsModel.count; m++) {
                if (resultsModel.get(m).key === rows[k].key) {
                    existing = m;
                    break;
                }
            }
            if (existing === -1) {
                resultsModel.insert(k, rows[k]);
            } else {
                if (existing !== k)
                    resultsModel.move(existing, k, 1);

                resultsModel.set(k, rows[k]);
            }
        }
        if (resultsModel.count > rows.length)
            resultsModel.remove(rows.length, resultsModel.count - rows.length);

        dockWindow.resultsHeight = dockWindow.measure(rows);
        var pickable = 0;
        for (var n = 0; n < rows.length; n++) {
            if (rows[n].selectable)
                pickable++;

        }
        dockWindow.resultCount = pickable;
        if (launcherLoader.item)
            launcherLoader.item.resultsChanged();
    }

    // must agree with LauncherList.rowHeight()
    // a longer list ends on a whole row: the last of the results Settings asks
    // for (headings are not counted), or the one that runs past the room left
    function measure(rows) {
        if (rows.length === 0)
            return 0;

        var gap = Prefs.launcherRowGap;
        var h = 0;
        var results = 0;
        for (var i = 0; i < rows.length; i++) {
            if (rows[i].kind === "header")
                h += Prefs.launcherRowHeader;
            else if (rows[i].kind === "calc")
                h += Prefs.launcherRowCalc;
            else
                h += rows[i].subtitle !== "" ? Prefs.launcherRowTwo : Prefs.launcherRowOne;
            if (rows[i].kind !== "header") {
                results++;
                // only while more follow: a list that fits keeps its bottom margin
                if (i < rows.length - 1 && (results >= Prefs.launcherRows || h >= dockWindow.menuContentMax))
                    return h;

            }
            h += gap;
        }
        // that last gap was one too many; the pad is the view's bottom margin
        return h - gap + Prefs.launcherListPad;
    }

    function hideResult(index) {
        var row = resultsModel.get(index);
        if (!row || row.kind !== "app")
            return ;

        var app = null;
        for (var i = 0; i < dockWindow.scannedApps.length; i++) {
            if ("app-" + dockWindow.scannedApps[i].name === row.key) {
                app = dockWindow.scannedApps[i];
                break;
            }
        }
        if (app)
            Prefs.setLauncherHidden(app.base, true);

    }

    function activateResult(index) {
        var row = resultsModel.get(index);
        if (!row || !row.selectable || row.disabled)
            return;

        if (row.kind === "app") {
            Quickshell.execDetached(["sh", "-c", row.payload]);
            // counted by the English name: the title may be a translation
            dockWindow.recordLaunch(row.key.substring(4));
            dockWindow.menuOpen = false;
        } else if (row.kind === "setting") {
            dockWindow.menuOpen = false;
            Prefs.settingsRequested(row.payload);
        } else if (row.kind === "calc") {
            Quickshell.execDetached(["wl-copy", "--", row.payload]);
            dockWindow.menuOpen = false;
        } else if (row.kind === "clip") {
            Clip.copy(row.payload);
            dockWindow.menuOpen = false;
        } else if (row.kind === "theme") {
            dockWindow.switchTheme(row.payload);
        } else if (row.kind === "command") {
            dockWindow.runCommand(row.payload);
        } else if (row.kind === "web") {
            dockWindow.menuOpen = false;
            Qt.openUrlExternally(row.payload);
        } else if (row.kind === "run") {
            dockWindow.menuOpen = false;
            Quickshell.execDetached(["sh", "-c", row.payload]);
        } else if (row.kind === "runterm") {
            dockWindow.menuOpen = false;
            // the shell stays behind the command so its output can be read
            Quickshell.execDetached(["sh", "-c", "exec xdg-terminal-exec sh -c \"$1; echo; printf 'done, press Return'; read _\"", "sh", row.payload]);
        } else if (row.kind === "emoji") {
            Quickshell.execDetached(["wl-copy", "--", row.payload]);
            dockWindow.menuOpen = false;
        } else if (row.kind === "window") {
            dockWindow.menuOpen = false;
            windowFocus.address = row.payload;
            windowFocus.restart();
        } else if (row.kind === "action") {
            var act = JSON.parse(row.payload);
            Quickshell.execDetached(["sh", "-c", act.command]);
            dockWindow.recordLaunch(act.app);
            dockWindow.menuOpen = false;
        } else if (row.kind === "power") {
            dockWindow.requestPower(row.payload);
        }
    }

    function clipGlyph(ent) {
        switch (ent.kind) {
        case "image":
        case "color":
            return "";
        case "url":
            return DockIcons.link;
        case "email":
            return DockIcons.mail;
        case "text":
            return DockIcons.notes;
        }
        return DockIcons.clipboard;
    }

    // clipboard rows are the only removable ones
    function deleteResult(index) {
        var row = resultsModel.get(index);
        if (!row || row.kind !== "clip")
            return;

        Clip.remove(row.payload);
    }

    function runCommand(id) {
        if (id === "wallpaper") {
            dockWindow.setSearchText(">wallpaper");
        } else if (id === "theme") {
            dockWindow.setSearchText(">theme");
        } else if (id === "power") {
            dockWindow.menuOpen = false;
            dockWindow.openSession();
        } else if (id === "clipboard") {
            dockWindow.setSearchText(">clip");
        } else if (id === "shuffle") {
            wallpaperShuffle.pick();
            dockWindow.menuOpen = false;
        } else if (id === "keyboard") {
            dockWindow.menuOpen = false;
            Prefs.keyboardRequested();
        } else if (id === "settings") {
            dockWindow.menuOpen = false;
            Prefs.settingsRequested("");
        } else if (id === "edit") {
            dockWindow.menuOpen = false;
            Edit.enter("");
        } else if (id === "emoji") {
            dockWindow.setSearchText(":");
        } else if (id === "run") {
            dockWindow.setSearchText("$");
        } else if (id === "web") {
            dockWindow.setSearchText("?");
        }
    }

    function recordLaunch(name) {
        var counts = usageAdapter.counts || {};
        var key = name.toLowerCase();
        counts[key] = (counts[key] || 0) + 1;
        usageAdapter.counts = counts;
        dockWindow.rebuildResults();
    }

    // a live wallpaper is the video, not the frame set-wallpaper.sh puts under it
    function currentWallpaperPath() {
        try {
            var p = currentWallFile.text().trim();
            if (p.indexOf("/lucid/live-frames/") === -1)
                return p;

            var live = LiveWall.video !== "" ? LiveWall.video : currentLiveFile.text().split("\n")[0].trim();
            return live !== "" ? live : p;
        } catch (e) {
            return "";
        }
    }

    function requestWallpaper(path) {
        if (!dockWindow.wallpaperArmed || path === "" || path === dockWindow.appliedWallpaper)
            return;

        dockWindow.pendingWallpaper = path;
        // where the card being previewed sits, for transitions that grow from it
        var picker = launcherLoader.item ? launcherLoader.item.wallStrip : null;
        dockWindow.pendingOrigin = picker ? Qt.point(picker.originX, picker.originY) : Qt.point(-1, -1);
        wallpaperDebounce.restart();
    }

    // a point given as fractions of this window, as fractions of the screen it is on:
    // the window is as wide as the panel, centred, and sits on the bottom edge
    function screenFraction(o) {
        if (!o || o.x < 0 || o.x > 1 || o.y < 0 || o.y > 1 || !dockWindow.screen || dockWindow.screen.width <= 0 || dockWindow.screen.height <= 0)
            return null;

        var sx = ((dockWindow.screen.width - dockWindow.width) / 2 + o.x * dockWindow.width) / dockWindow.screen.width;
        var sy = (dockWindow.screen.height - dockWindow.height + o.y * dockWindow.height) / dockWindow.screen.height;
        if (sx < 0 || sx > 1 || sy < 0 || sy > 1)
            return null;

        return Qt.point(sx, sy);
    }

    // origin: where the picked card sits, as fractions of the window (or nothing);
    // with Settings -> Theme -> Origin on "chosen card" the transition grows from there.
    // WALL_POS counts y from the bottom, set-wallpaper.sh ignores it for other types
    function applyWallpaper(path, origin) {
        if (path === "")
            return;

        dockWindow.appliedWallpaper = path;
        wallpaperState.current = path;
        if (!dockWindow.menuOpen)
            dockWindow.dropStaleTemps();

        dockWindow.requestedWallpapers[path] = true;
        var cmd = [Quickshell.env("HOME") + "/.config/hypr/scripts/wallpaper/set-wallpaper.sh", path];
        var pos = dockWindow.screenFraction(origin);
        if (Prefs.wallTransOrigin === "card" && pos)
            cmd = ["env", "WALL_POS=" + pos.x.toFixed(3) + "," + (1 - pos.y).toFixed(3)].concat(cmd);

        Quickshell.execDetached(cmd);
    }

    // the wallpaper on the desktop changed. One the picker asked for earlier can
    // land late (a video's first frame takes ffmpeg a while) while the selection
    // has moved on: that is not news, and following it would pull the selection
    // back. Anything else (a keybind, another tool) moves the picker to it.
    function desktopWallpaperChanged() {
        var p = dockWindow.currentWallpaperPath();
        if (p === "")
            return;

        if (p === dockWindow.appliedWallpaper) {
            dockWindow.requestedWallpapers = {};
            return;
        }
        if (dockWindow.requestedWallpapers[p] === true)
            return;

        dockWindow.requestedWallpapers = {};
        dockWindow.appliedWallpaper = p;
        wallpaperState.current = p;
        if (!dockWindow.menuOpen)
            dockWindow.dropStaleTemps();

        dockWindow.syncStripToCurrent();
    }

    function pickerModelFor(mode) {
        return mode === "live" ? liveModel : wallpapersModel;
    }

    // the tabs for one kind: the folder itself first, then its subfolders by name,
    // each with how many it holds. a wallpaper from outside the folder has no tab
    function foldersOf(kind) {
        var rows = dockWindow.wallRows[kind] || [];
        var counts = {};
        for (var i = 0; i < rows.length; i++) {
            if (!rows[i].temp)
                counts[rows[i].folder] = (counts[rows[i].folder] || 0) + 1;

        }
        var subs = Object.keys(counts).filter((k) => {
            return k !== "";
        }).sort((a, b) => {
            return a.localeCompare(b, undefined, {
                "sensitivity": "base",
                "numeric": true
            });
        });
        var dir = String(Prefs.wallpaperDir).replace(/\/+$/, "");
        var out = [];
        if (counts[""])
            out.push({
            "key": "",
            "name": dir.substring(dir.lastIndexOf("/") + 1),
            "count": counts[""]
        });

        for (var s = 0; s < subs.length; s++) out.push({
            "key": subs[s],
            "name": subs[s],
            "count": counts[subs[s]]
        })
        return out;
    }

    // the tab picked when this kind has it, else the one the wallpaper in use is
    // in, else the first: Live and Pictures do not always share their folders
    function folderShownFor(kind) {
        var tabs = dockWindow.foldersOf(kind);
        if (tabs.length === 0)
            return "";

        var has = (key) => {
            return tabs.some((t) => {
                return t.key === key;
            });
        };
        if (has(dockWindow.wallFolder))
            return dockWindow.wallFolder;

        var cur = dockWindow.folderOfCurrent();
        return cur !== null && has(cur) ? cur : tabs[0].key;
    }

    // null while the wallpaper in use is not one the scan listed
    function folderOfCurrent() {
        var kinds = ["wallpaper", "live"];
        for (var k = 0; k < kinds.length; k++) {
            var rows = dockWindow.wallRows[kinds[k]] || [];
            for (var i = 0; i < rows.length; i++) {
                if (rows[i].path === wallpaperState.current)
                    return rows[i].temp ? null : rows[i].folder;

            }
        }
        return null;
    }

    // puts one tab's wallpapers in each model, or every match while a search is
    // typed. true when what the picker shows changed
    function refillPicker() {
        // read off the query itself: from onRawQueryChanged the bindings on it may not have moved yet
        var raw = dockWindow.rawQuery;
        var m = dockWindow.modeFor(raw);
        var words = m === "wallpaper" || m === "live" ? dockWindow.queryFor(raw).toLowerCase().split(/\s+/).filter((w) => {
            return w !== "";
        }) : [];
        var matches = (r) => {
            var base = r.path.substring(r.path.lastIndexOf("/") + 1).toLowerCase();
            var hay = base + " " + r.folder.toLowerCase();
            return words.every((w) => {
                return hay.indexOf(w) >= 0;
            });
        };
        var changed = false;
        var kinds = [["wallpaper", wallpapersModel], ["live", liveModel]];
        for (var k = 0; k < kinds.length; k++) {
            var tab = dockWindow.folderShownFor(kinds[k][0]);
            var pick = (dockWindow.wallRows[kinds[k][0]] || []).filter((r) => {
                return words.length > 0 ? matches(r) : (r.temp || r.folder === tab);
            });
            changed = wallpaperScanner.fill(kinds[k][1], pick) || changed;
        }
        return changed;
    }

    function pickFolder(key) {
        dockWindow.wallFollowCurrent = false;
        dockWindow.wallFolder = key;
        // a tab shows that folder, so a search in progress gives way to it
        if (dockWindow.wallSearching)
            dockWindow.setSearchText(dockWindow.wallKind === "live" ? ">live" : ">wallpaper", true);

        dockWindow.refillPicker();
        dockWindow.syncStripToCurrent(true);
        // the palettes of a subfolder are worked out as it is opened, not all at once
        if (key !== "")
            Quickshell.execDetached(["sh", "-c", "[ -x \"$0\" ] && exec \"$0\" \"$@\"", Quickshell.env("HOME") + "/.config/hypr/scripts/wallpaper/set-wallpaper.sh", "--warm"].concat(Prefs.liveWallpapers ? ["--live"] : []).concat([String(Prefs.wallpaperDir).replace(/\/+$/, "") + "/" + key]));

    }

    function stepFolder(delta) {
        var tabs = dockWindow.wallFolders;
        if (tabs.length < 2)
            return ;

        var at = 0;
        for (var i = 0; i < tabs.length; i++) {
            if (tabs[i].key === dockWindow.wallFolderShown)
                at = i;

        }
        dockWindow.pickFolder(tabs[(at + delta + tabs.length) % tabs.length].key);
    }

    function syncStripToCurrent(orFirst) {
        var model = dockWindow.pickerModelFor(dockWindow.mode);
        for (var i = 0; i < model.count; i++) {
            if (model.get(i).path === wallpaperState.current) {
                if (launcherLoader.item)
                    launcherLoader.item.setWallpaperIndex(i);

                return;
            }
        }
        // not in this tab: the index left from the other one may not even exist here
        if (orFirst && launcherLoader.item)
            launcherLoader.item.setWallpaperIndex(0);
    }

    function switchTheme(id) {
        // built from one colour rather than from a picture, so the wallpaper
        // stays as it is and there is no folder to look in
        if (id === "colour") {
            Quickshell.execDetached(["sh", "-c", "echo colour > \"$0/.cache/current_theme\" && \"$0/.config/lucid/apply-colour.sh\"", Quickshell.env("HOME")]);
            dockWindow.menuOpen = false;
            return ;
        }
        themeSwitchProbe.pendingId = id;
        themeSwitchProbe.command = ["sh", "-c", "d=\"" + Prefs.wallpaperDirFor(id) + "\"; " + "[ -d \"$d\" ] && find \"$d\" -maxdepth 1 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) | sort | head -n1; true"];
        themeSwitchProbe.running = true;
        dockWindow.menuOpen = false;
    }

    function openSession() {
        Quickshell.execDetached(["qs", "ipc", "call", "session", "open"]);
    }

    // the two built-in pins are stored under their English names and shown in
    // the shell's language, so a language change never rewrites the pins
    function builtinName(key) {
        return key === "files" ? "Files" : (key === "terminal" ? "Terminal" : "");
    }

    function loadAppsFromDisk() {
        var apps = null;
        try {
            var raw = pinnedFile.text();
            if (raw && raw.trim() !== "") {
                var parsed = JSON.parse(raw);
                apps = parsed.pinnedApps;
            }
        } catch (e) {
            console.warn("pinned.json parse failed, falling back to defaults:", e);
        }
        if (!apps || apps.length === 0)
            apps = pinnedAdapter.pinnedApps;

        appListModel.clear();
        for (var i = 0; i < apps.length; i++) {
            var a = apps[i];
            appListModel.append({
                "appKey": a.appKey,
                "iconName": a.iconName,
                "command": a.command,
                "appId": a.appId,
                "displayName": dockWindow.builtinName(a.appKey) || a.name || a.appId || a.appKey,
                "justAdded": false
            });
        }
    }

    function persistOrder() {
        var arr = [];
        for (var i = 0; i < appListModel.count; i++) {
            var item = appListModel.get(i);
            arr.push({
                "appKey": item.appKey,
                "iconName": item.iconName,
                "command": item.command,
                "appId": item.appId,
                "name": item.displayName
            });
        }
        pinnedAdapter.pinnedApps = arr;
    }

    function removePinnedAt(index) {
        if (index < 0 || index >= appListModel.count)
            return;

        appListModel.remove(index, 1);
        dockWindow.persistOrder();
        dockWindow.syncRunningApps();
    }

    function focusCommand(cls) {
        return "hyprctl eval 'local w=nil for i,win in pairs(hl.get_windows()) do if win.class==\"" + cls + "\" then w=win end end if w then hl.dispatch(hl.dsp.focus({window=w})) end'";
    }

    function pinRunningApp(cls, index) {
        var entry = dockWindow.entryForClass(cls);
        if (entry) {
            dockWindow.addPinned(cls, entry.iconName, entry.command, entry.name, index);
            return;
        }
        pinLookup.pendingClass = cls;
        pinLookup.pendingIndex = index === undefined ? -1 : index;
        pinLookup.command = ["sh", "-c", "dirs=\"$HOME/.local/share/applications /usr/share/applications /var/lib/snapd/desktop/applications /var/lib/flatpak/exports/share/applications\"; " + "f=''; " + "for d in $dirs; do m=$(grep -lis \"StartupWMClass=" + cls + "\" \"$d\"/*.desktop 2>/dev/null | head -n1); [ -n \"$m\" ] && f=\"$m\" && break; done; " + "if [ -z \"$f\" ]; then for d in $dirs; do [ -f \"$d/" + cls + ".desktop\" ] && f=\"$d/" + cls + ".desktop\" && break; done; fi; " + "if [ -f \"$f\" ]; then grep '^Exec=' \"$f\" | head -n1 | cut -d= -f2- | sed 's/ %[a-zA-Z]//g'; fi"];
        pinLookup.running = true;
    }

    function addPinned(cls, iconName, command, name, index) {
        if (command === "")
            return false;

        var dupe = dockWindow.pinnedCommands[command];
        if (dupe !== undefined) {
            dockWindow.bumpPinned(dupe);
            return false;
        }
        var at = (index === undefined || index < 0 || index > appListModel.count) ? appListModel.count : index;
        appListModel.insert(at, {
            "appKey": "pinned-" + cls.toLowerCase() + "-" + Date.now() + "-" + at,
            "iconName": iconName !== "" ? iconName : cls,
            "command": command,
            "appId": cls,
            "displayName": name !== "" ? name : cls,
            "justAdded": true
        });
        dockWindow.persistOrder();
        for (var k = runningAppsModel.count - 1; k >= 0; k--) {
            if (runningAppsModel.get(k).appId === cls) {
                runningAppsModel.remove(k, 1);
                break;
            }
        }
        return true;
    }

    function bumpPinned(index) {
        pinnedRow.bump(index);
    }

    readonly property bool pointerOnDock: shellHover.hovered && !dockWindow.menuInDock

    readonly property int pinDropIndex: {
        if (runningRow.pinDragCenter < 0)
            return -1;

        var lx = pinnedRow.mapFromItem(null, runningRow.pinDragCenter, 0).x;
        return Math.max(0, Math.min(appListModel.count, Math.round(lx / dockWindow.slotPitch)));
    }
    property bool pinArmed: false

    // the slot an armed icon opens counts as pinned row, so opening it can't disarm the icon
    function updatePinArm() {
        if (runningRow.pinDragCenter < 0) {
            dockWindow.pinArmed = false;
            return;
        }
        var lx = pinnedRow.mapFromItem(null, runningRow.pinDragCenter, 0).x;
        var slots = appListModel.count + (dockWindow.pinArmed ? 1 : 0);
        dockWindow.pinArmed = lx < slots * dockWindow.slotPitch;
    }

    function shQuote(v) {
        return "'" + v.split("'").join("'\\''") + "'";
    }

    function localPaths(urls) {
        var out = [];
        for (var i = 0; i < urls.length; i++) {
            var u = urls[i].toString();
            if (u.indexOf("file://") !== 0)
                continue;

            try {
                out.push(decodeURIComponent(u.substring(7)));
            } catch (e) {
                out.push(u.substring(7));
            }
        }
        return out;
    }

    function pinDroppedPaths(paths, index) {
        var unresolved = [];
        var at = index;
        for (var i = 0; i < paths.length; i++) {
            var path = paths[i];
            if (path.length > 8 && path.substring(path.length - 8) === ".desktop") {
                var base = path.substring(path.lastIndexOf("/") + 1, path.length - 8).toLowerCase();
                var entry = dockWindow.desktopIndex[base];
                if (entry) {
                    if (dockWindow.addPinned(entry.wmClass !== "" ? entry.wmClass : entry.base, entry.iconName, entry.command, entry.name, at) && at >= 0)
                        at += 1;

                    continue;
                }
            }
            unresolved.push(path);
        }
        if (unresolved.length === 0)
            return;

        dropResolver.resolve(unresolved, at);
    }

    // a pin dragged along the bar's apps module to another pin's place
    function movePinned(appId, to) {
        for (var i = 0; i < appListModel.count; i++) {
            if (appListModel.get(i).appId.toLowerCase() === appId.toLowerCase()) {
                if (i !== to && to >= 0 && to < appListModel.count) {
                    appListModel.move(i, to, 1);
                    dockWindow.persistOrder();
                }
                return;
            }
        }
    }

    function unpinApp(appId) {
        for (var i = appListModel.count - 1; i >= 0; i--) {
            if (appListModel.get(i).appId.toLowerCase() === appId.toLowerCase()) {
                dockWindow.removePinnedAt(i);
                return;
            }
        }
    }

    function syncRunningApps() {
        var seen = {};
        var pinned = dockWindow.pinnedAppIds;
        if (!Prefs.dockShowRunning) {
            runningAppsModel.clear();
            return;
        }
        for (var i = 0; i < dockWindow.clientsData.length; i++) {
            var cls = dockWindow.clientsData[i].class;
            if (!cls || cls === "")
                continue;

            var key = cls.toLowerCase();
            if (pinned[key] || seen[key])
                continue;

            seen[key] = true;
            var existingIdx = -1;
            for (var j = 0; j < runningAppsModel.count; j++) {
                if (runningAppsModel.get(j).appId.toLowerCase() === key) {
                    existingIdx = j;
                    break;
                }
            }
            if (existingIdx !== -1)
                continue;

            var entry = dockWindow.entryForClass(cls);
            runningAppsModel.append({
                "appKey": "running-" + key,
                "iconName": entry ? entry.iconName : cls,
                "command": entry ? entry.command : dockWindow.focusCommand(cls),
                "appId": cls,
                "displayName": entry ? entry.name : cls,
                "justAdded": true
            });
        }
        for (var k = runningAppsModel.count - 1; k >= 0; k--) {
            if (!seen[runningAppsModel.get(k).appId.toLowerCase()])
                runningAppsModel.remove(k, 1);

        }
    }

    function openStackPopup(item, appId, iconName, launchCommand) {
        if (stackPopup.popupVisible && stackPopup.appId.toLowerCase() === appId.toLowerCase()) {
            stackPopup.popupVisible = false;
            return;
        }
        var localPos = item.mapToItem(null, 0, 0);
        var groups = {};
        var order = [];
        for (var i = 0; i < dockWindow.clientsData.length; i++) {
            var c = dockWindow.clientsData[i];
            if (!c.class || c.class.toLowerCase() !== appId.toLowerCase() || !c.workspace)
                continue;

            var ws = c.workspace.id;
            if (!groups[ws]) {
                groups[ws] = [];
                order.push(ws);
            }
            groups[ws].push(c);
        }
        var arr = [];
        for (var o = 0; o < order.length; o++) arr.push({
            "workspaceId": order[o],
            "workspaceName": groups[order[o]][0].workspace.name || "",
            "count": groups[order[o]].length,
            "address": groups[order[o]][0].address
        });
        stackPopup.groups = arr;
        stackPopup.iconName = iconName;
        stackPopup.appId = appId;
        stackPopup.launchCommand = launchCommand;
        stackPopup.anchorLocalX = localPos.x + item.width / 2;
        stackPopup.anchorLocalY = localPos.y;
        stackPopup.popupVisible = true;
    }

    function openContextMenu(item, appId, isPinned, command) {
        // in edit mode a right click is for the dock's own options
        if (Edit.active) {
            dockWindow.editDock();
            return ;
        }
        var count = 0;
        for (var i = 0; i < dockWindow.clientsData.length; i++) {
            var c = dockWindow.clientsData[i];
            if (c.class && c.class.toLowerCase() === appId.toLowerCase())
                count++;

        }
        contextMenu.openFor(item, appId, isPinned, command, count);
    }

    function editDock() {
        Edit.openSheet("dock", "", "right", dockWindow.screen ? dockWindow.screen.name : "");
    }

    function handleContextAction(id) {
        var appId = contextMenu.appId;
        if (id === "pin")
            dockWindow.pinRunningApp(appId);
        else if (id === "unpin")
            dockWindow.unpinApp(appId);
        else if (id === "newWindow" && contextMenu.command !== "")
            Quickshell.execDetached(["sh", "-c", contextMenu.command]);
        else if (id === "close")
            dockWindow.closeAppWindows(appId, false);
        else if (id === "closeAll")
            dockWindow.closeAppWindows(appId, true);
    }

    function closeAppWindows(appId, all) {
        var addrs = [];
        for (var i = 0; i < dockWindow.clientsData.length; i++) {
            var c = dockWindow.clientsData[i];
            if (c.class && c.class.toLowerCase() === appId.toLowerCase() && c.address)
                addrs.push(c.address);

        }
        var targets = all ? addrs : addrs.slice(0, 1);
        for (var j = 0; j < targets.length; j++) Hyprland.dispatch("hl.dsp.window.close({window='address:" + targets[j] + "'})");
    }

    // off for a beat when displays change, so a surface torn down with an
    // unplugged one is remapped rather than staying gone until a reload
    visible: Monitors.surfacesUp
    // on the bar the launcher keeps its own place by margin, over the bar's zone
    margins.bottom: dockWindow.barLift
    exclusionMode: (dockWindow.exclusionTick, Prefs.barHoldsBottom) ? ExclusionMode.Ignore : ExclusionMode.Normal
    exclusiveZone: (!Prefs.loaded || !Prefs.dockOn || Prefs.dockAutoHide) ? 0 : (shell.implicitHeight + Prefs.effectiveDockBottomMargin + Prefs.shellGap)
    onOnBarChanged: Qt.callLater(() => {
        return dockWindow.exclusionTick++;
    })
    WlrLayershell.keyboardFocus: dockWindow.menuInDock ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    // over a fullscreen window hyprland fades the top layer out, so a closing
    // launcher keeps the overlay until it has shrunk and gone down
    WlrLayershell.layer: (dockWindow.menuInDock || dockWindow.morphing) ? WlrLayer.Overlay : WlrLayer.Top
    color: "transparent"
    implicitWidth: Math.max(dockWindow.maxDockWidth, dockWindow.menuWidth)
    implicitHeight: dockWindow.menuMaxHeight + dockWindow.dragHeadroom

    anchors {
        bottom: true
    }

    Component.onCompleted: {
        dockWindow.loadAppsFromDisk();
        dockWindow.appliedWallpaper = dockWindow.currentWallpaperPath();
        if (dockWindow.appliedWallpaper === "")
            dockWindow.applyWallpaper(dockWindow.fallbackWallpaper);

        appScanner.running = true;
        if (Prefs.loaded)
            wallpaperScanner.scan(false);

        dockWindow.seam = dockWindow.splitWanted ? 1 : 0;
    }

    Connections {
        function onThemeChangeRequested(id) {
            dockWindow.switchTheme(id);
        }

        function onWallpapersChanged() {
            wallpaperScanner.scan();
        }

        function onWallpaperDirChanged() {
            wallpaperScanner.scan(false);
        }

        // the videos are only listed while live wallpapers are on, and the Live
        // tab goes with them
        function onLiveWallpapersChanged() {
            wallpaperScanner.scan(false);
            if (!Prefs.liveWallpapers && dockWindow.mode === "live")
                dockWindow.setSearchText(">wallpaper", true);

        }

        // the strip's cards and thumbnails are ready before it first opens
        function onLoadedChanged() {
            if (Prefs.loaded)
                wallpaperScanner.scan(false);

        }

        function onDockShowRunningChanged() {
            dockWindow.syncRunningApps();
        }

        function onPinnedResetRequested() {
            appListModel.clear();
            var defaults = pinnedAdapter.pinnedApps;
            for (var i = 0; i < defaults.length; i++) {
                var a = defaults[i];
                appListModel.append({
                    "appKey": a.appKey,
                    "iconName": a.iconName,
                    "command": a.command,
                    "appId": a.appId,
                    "displayName": dockWindow.builtinName(a.appKey) || a.name || a.appId || a.appKey,
                    "justAdded": false
                });
            }
            dockWindow.persistOrder();
            dockWindow.syncRunningApps();
        }

        target: Prefs
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            if (!dockWindow.menuOpen)
                dockWindow.setSearchText("");

            dockWindow.aimLauncher();
            dockWindow.menuOpen = !dockWindow.menuOpen;
        }

        function open(): void {
            dockWindow.openLauncher("");
        }

        function close(): void {
            dockWindow.menuOpen = false;
        }

        // the hidden-applications list, by desktop file id, for scripting the
        // same thing the row's button and the settings page do
        function hide(id: string): string {
            if (id === "")
                return "usage: hide <desktop-file-id>";

            Prefs.setLauncherHidden(id, true);
            return I18n.tr("hidden: %1", id);
        }

        function unhide(id: string): string {
            if (id === "")
                return "usage: unhide <desktop-file-id>";

            Prefs.setLauncherHidden(id, false);
            return I18n.tr("shown: %1", id);
        }

        function hidden(): string {
            return Prefs.hiddenLauncherApps.join("\n");
        }

        function wallpaper(): void {
            dockWindow.openLauncher(">wallpaper");
        }

        function live(): void {
            dockWindow.openLauncher(">live");
        }

        function theme(): void {
            dockWindow.openLauncher(">theme");
        }

        // qs ipc call launcher power: the full-screen session screen
        function power(): void {
            dockWindow.menuOpen = false;
            dockWindow.openSession();
        }

        function emoji(): void {
            dockWindow.openLauncher(":");
        }

        // a second call closes it, so one key both opens and dismisses it
        function clipboard(): void {
            if (dockWindow.menuOpen && dockWindow.mode === "clipboard")
                dockWindow.menuOpen = false;
            else
                dockWindow.openLauncher(">clip");
        }

        function blur(): void {
            dockWindow.menuOpen = false;
            Prefs.settingsRequested("glass");
        }

        function command(): void {
            dockWindow.setSearchText(">");
            dockWindow.aimLauncher();
            dockWindow.menuOpen = true;
        }

        function shuffle(): void {
            wallpaperShuffle.pick();
        }

        function search(q: string): void {
            dockWindow.setSearchText(q);
            dockWindow.aimLauncher();
            dockWindow.menuOpen = true;
        }

    }

    HyprlandFocusGrab {
        id: launcherGrab

        windows: [dockWindow].concat(Edit.active ? Edit.windows : [])
        active: dockWindow.menuInDock && grabArm.armed
        onCleared: {
            if (grabArm.armed)
                dockWindow.menuOpen = false;

        }
    }

    Timer {
        id: grabArm

        property bool armed: false

        interval: 250
        running: dockWindow.menuInDock
        onTriggered: grabArm.armed = true
        onRunningChanged: {
            if (!grabArm.running)
                grabArm.armed = false;

        }
    }

    // where the dock rests, while the pointer that brought it up has it turned
    // into the osd's narrower card: still the dock's to the pointer
    MouseArea {
        id: restArea

        x: Math.round((parent.width - shell.implicitWidth) / 2)
        width: shell.implicitWidth
        anchors.bottom: parent.bottom
        height: shell.implicitHeight + dockWindow.placementMargin
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        enabled: dockWindow.osdPointerHold && !dockWindow.osdLeaving
        visible: restArea.enabled
    }

    // touching this strip reveals the dock
    MouseArea {
        id: revealArea

        x: shell.x
        width: shell.width
        anchors.bottom: parent.bottom
        height: dockWindow.dockRevealed ? dockWindow.placementMargin + Theme.dp(3) : Theme.dp(3)
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        enabled: Prefs.dockOn && Prefs.dockAutoHide
        visible: Prefs.dockOn && Prefs.dockAutoHide
    }

    // both dock popups live in one layer window of their own: hyprland frosts
    // layer surfaces, and a popup surface never picked up the blur
    PanelWindow {
        id: dockOverlay

        // the dock's surface is bottom-anchored and centred, so its own local
        // coordinates land here once shifted by this much
        readonly property real dockX: (dockOverlay.width - dockWindow.width) / 2
        readonly property real dockY: dockOverlay.height - dockWindow.height
        readonly property var card: contextMenu.menuVisible ? contextMenu : (stackPopup.popupVisible ? stackPopup : null)
        readonly property real cx: dockOverlay.card ? Math.ceil(dockOverlay.card.paintX - 0.002) : 0
        readonly property real cy: dockOverlay.card ? Math.ceil(dockOverlay.card.paintY - 0.002) : 0
        readonly property real cw: dockOverlay.card ? Math.max(0, Math.floor(dockOverlay.card.paintX + dockOverlay.card.paintW + 0.002) - dockOverlay.cx) : 0
        readonly property real ch: dockOverlay.card ? Math.max(0, Math.floor(dockOverlay.card.paintY + dockOverlay.card.paintH + 0.002) - dockOverlay.cy) : 0

        screen: dockWindow.screen
        color: "transparent"
        visible: contextMenu.showing || stackPopup.showing
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "lucid-dockmenu"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        // only the open card takes clicks; everything else falls through
        mask: Region {
            x: dockOverlay.cx
            y: dockOverlay.cy
            width: dockOverlay.cw
            height: dockOverlay.ch
        }

        BackgroundEffect.blurRegion: (Theme.blurAmount > 0 && dockOverlay.card !== null) ? dockBlur : null

        Region {
            id: dockBlur

            x: dockOverlay.cx
            y: dockOverlay.cy
            width: dockOverlay.cw
            height: dockOverlay.ch
            radius: contextMenu.menuVisible ? Theme.radiusMd : Theme.radiusXl
        }

        ContextMenu {
            id: contextMenu

            anchors.fill: parent
            hostWindow: dockWindow
            grabWindow: dockOverlay
            originX: dockOverlay.dockX
            originY: dockOverlay.dockY
            onActionChosen: (id) => dockWindow.handleContextAction(id)
        }

        StackPopup {
            id: stackPopup

            anchors.fill: parent
            hostWindow: dockWindow
            grabWindow: dockOverlay
            originX: dockOverlay.dockX
            originY: dockOverlay.dockY
            activeWorkspaceId: dockWindow.activeWorkspaceId
        }

    }

    ListModel {
        id: appListModel
    }

    ListModel {
        id: runningAppsModel
    }

    ListModel {
        id: resultsModel
    }

    ListModel {
        id: wallpapersModel
    }

    // the videos in the same folder, with Settings -> Theme -> Live wallpapers on
    ListModel {
        id: liveModel
    }

    // the strip rescan rides on wallpaperDir, which follows the theme
    onCurrentThemeChanged: dockWindow.rebuildResults()

    Connections {
        function onEntriesChanged() {
            if (dockWindow.mode === "clipboard")
                dockWindow.rebuildResults();

        }

        target: Clip
    }

    // the emoji picker's own list, read the first time : is typed
    FileView {
        id: emojiFile

        path: dockWindow.emojiWanted ? Qt.resolvedUrl("../lucidmoji/emoji.json") : ""
        printErrors: false
        onLoaded: {
            try {
                dockWindow.emojiList = JSON.parse(emojiFile.text()).emoji || [];
            } catch (e) {
                dockWindow.emojiList = [];
            }
            if (dockWindow.mode === "emoji")
                dockWindow.rebuildResults();

        }
    }

    // read once at start, before LiveWall has loaded it
    FileView {
        id: currentLiveFile

        path: Quickshell.env("HOME") + "/.cache/current_live_wallpaper"
        blockLoading: true
        printErrors: false
    }

    // the frame under a video lands in current_wallpaper either side of the video
    // itself, so the video is taken from LiveWall as well
    Connections {
        function onVideoChanged() {
            dockWindow.desktopWallpaperChanged();
        }

        target: LiveWall
    }

    FileView {
        id: currentWallFile

        path: Quickshell.env("HOME") + "/.cache/current_wallpaper"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            dockWindow.desktopWallpaperChanged();
        }
    }

    FileView {
        id: usageFile

        path: Qt.resolvedUrl("./usage.json")
        blockLoading: true
        onAdapterUpdated: writeAdapter()

        adapter: JsonAdapter {
            id: usageAdapter

            property var counts: ({})
        }

    }

    FileView {
        id: wallpaperStateFile

        path: Qt.resolvedUrl("./wallpaper.json")
        blockLoading: true
        onAdapterUpdated: writeAdapter()

        adapter: JsonAdapter {
            id: wallpaperState

            property string current: ""
        }

    }

    FileView {
        id: pinnedFile

        path: Qt.resolvedUrl("./pinned.json")
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()

        adapter: JsonAdapter {
            id: pinnedAdapter

            // last-resort fallback only — the installer writes pinned.json from
            // what is actually installed. keep this generic: no absolute paths,
            // nothing that is not on a stock system. no I18n here either: a
            // default that reads anything is a binding, and a language change
            // would re-run it and save these two over the pins
            property var pinnedApps: [{
                "appKey": "files",
                "iconName": "system-file-manager",
                "command": "xdg-open " + Quickshell.env("HOME"),
                "appId": "files",
                "name": "Files" // i18n-skip: DockItem shows it translated
            }, {
                "appKey": "terminal",
                "iconName": "utilities-terminal",
                "command": "xdg-terminal-exec",
                "appId": "terminal",
                "name": "Terminal" // i18n-skip: DockItem shows it translated
            }]
        }

    }

    Process {
        id: appScanner

        command: ["sh", "-c", "for d in \"$HOME/.local/share/applications\" \"$HOME/.local/share/flatpak/exports/share/applications\" /var/lib/flatpak/exports/share/applications /usr/local/share/applications /usr/share/applications /var/lib/snapd/desktop/applications; do [ -d \"$d\" ] && find \"$d\" -maxdepth 1 -name '*.desktop' -print0; done | awk -v RS='\\0' -F/ '!seen[$NF]++ { printf \"%s%c\", $0, 0 }' | xargs -0 -r awk -v de=\"${XDG_CURRENT_DESKTOP:-Hyprland}\" 'function clean(v) { gsub(/\\|/, \" \", v); gsub(/\\r/, \"\", v); return v } function inde(l,   i, j, n, m, a, b) { n = split(l, a, \";\"); m = split(de, b, \":\"); for (i = 1; i <= n; i++) { if (a[i] == \"\") continue; for (j = 1; j <= m; j++) if (a[i] == b[j]) return 1 } return 0 } function flush(   n, e, ids, na, k, id, ae, al) { n = clean(name); e = clean(ex); if (nodisp || hidden) return; if (type != \"\" && type != \"Application\") return; if (only != \"\" && !inde(only)) return; if (notin != \"\" && inde(notin)) return; if (n == \"\" || e == \"\") return; gsub(/ ?%[a-zA-Z]/, \"\", e); sub(/[ \\t]+$/, \"\", e); if (term == \"true\") e = \"kitty -e \" e; al = \"\"; na = split(actlist, ids, \";\"); for (k = 1; k <= na; k++) { id = ids[k]; if (id == \"\" || !(id in AN) || !(id in AE)) continue; ae = clean(AE[id]); gsub(/ ?%[a-zA-Z]/, \"\", ae); sub(/[ \\t]+$/, \"\", ae); if (ae == \"\") continue; if (term == \"true\") ae = \"kitty -e \" ae; al = al (al == \"\" ? \"\" : \"\\036\") clean(AN[id]) \"\\037\" ae } print n \"|\" clean(icon) \"|\" clean(kw \" \" gen \" \" com \" \" cats) \"|\" e \"|\" clean(wm) \"|\" base \"|\" al \"|\" clean(com != \"\" ? com : gen) \"|\" clean(cats) } BEGINFILE { name=\"\"; icon=\"\"; ex=\"\"; kw=\"\"; gen=\"\"; com=\"\"; cats=\"\"; wm=\"\"; type=\"\"; term=\"\"; only=\"\"; notin=\"\"; nodisp=0; hidden=0; insec=0; actlist=\"\"; act=\"\"; delete AN; delete AE; base=FILENAME; sub(/.*\\//, \"\", base); sub(/\\.desktop$/, \"\", base) } /^[ \\t]*\\[/ { insec = ($0 ~ /^\\[Desktop Entry\\]/) ? 1 : 0; act = \"\"; if ($0 ~ /^\\[Desktop Action /) { act = $0; sub(/^\\[Desktop Action /, \"\", act); sub(/\\].*$/, \"\", act) } next } act != \"\" && /^Name=/ { if (!(act in AN)) AN[act] = substr($0, 6); next } act != \"\" && /^Exec=/ { if (!(act in AE)) AE[act] = substr($0, 6); next } !insec { next } /^Actions=/ { if (actlist == \"\") actlist = substr($0, 9) } /^Name=/ { if (name == \"\") name = substr($0, 6) } /^Icon=/ { if (icon == \"\") icon = substr($0, 6) } /^Exec=/ { if (ex == \"\") ex = substr($0, 6) } /^Keywords=/ { if (kw == \"\") { kw = substr($0, 10); gsub(/;/, \" \", kw) } } /^GenericName=/ { if (gen == \"\") gen = substr($0, 13) } /^Comment=/ { if (com == \"\") com = substr($0, 9) } /^Categories=/ { if (cats == \"\") { cats = substr($0, 12); gsub(/;/, \" \", cats) } } /^StartupWMClass=/ { if (wm == \"\") wm = substr($0, 16) } /^Type=/ { if (type == \"\") type = substr($0, 6) } /^Terminal=/ { if (term == \"\") term = substr($0, 10) } /^OnlyShowIn=/ { if (only == \"\") only = substr($0, 12) } /^NotShowIn=/ { if (notin == \"\") notin = substr($0, 11) } /^NoDisplay=true/ { nodisp = 1 } /^Hidden=true/ { hidden = 1 } ENDFILE { flush() }'"]

        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.split("\n");
                var seen = {};
                var arr = [];
                for (var i = 0; i < lines.length; i++) {
                    if (lines[i].trim() === "")
                        continue;

                    var p = lines[i].split("|");
                    if (p.length < 6)
                        continue;

                    var name = p[0];
                    var key = name.toLowerCase();
                    if (seen[key])
                        continue;

                    seen[key] = true;
                    // first letter of each word, for acronym matching
                    var initials = name.split(/[\s\-_]+/).map(function(w) {
                        return w.charAt(0);
                    }).join("").toLowerCase();
                    // [Desktop Action] entries: name and command split by US, entries by RS
                    var actions = [];
                    var packed = p.length > 6 && p[6] !== "" ? p[6].split("\u001e") : [];
                    for (var a = 0; a < packed.length; a++) {
                        var pair = packed[a].split("\u001f");
                        if (pair.length === 2 && pair[0] !== "" && pair[1] !== "")
                            actions.push({
                            "name": pair[0],
                            "command": pair[1]
                        });

                    }
                    arr.push({
                        "name": name,
                        "iconName": p[1],
                        "search": (name + " " + p[2] + " " + p[5]).toLowerCase(),
                        "initials": initials,
                        "command": p[3],
                        "wmClass": p[4],
                        "base": p[5],
                        "actions": actions,
                        // the Comment, or the GenericName without one; never the name again
                        "desc": p.length > 7 && p[7].toLowerCase() !== key ? p[7] : "",
                        // what kind of app it is, for lucid's icons when no table knows it
                        "cats": p.length > 8 ? p[8].split(" ").filter(function(c) {
                            return c !== "";
                        }) : []
                    });
                }
                dockWindow.scannedApps = arr;
                LucidIcons.catalog = arr;
                var names = {};
                for (var n = 0; n < arr.length; n++) names[arr[n].base] = arr[n].name
                Prefs.launcherAppNames = names;
                dockWindow.rebuildResults();
                dockWindow.syncRunningApps();
            }
        }

    }

    Timer {
        interval: 20000
        running: true
        repeat: true
        onTriggered: appScanner.running = true
    }

    Process {
        id: pinLookup

        property string pendingClass: ""
        property int pendingIndex: -1

        stdout: StdioCollector {
            onStreamFinished: {
                var cmd = text.trim();
                if (cmd === "")
                    return;

                dockWindow.addPinned(pinLookup.pendingClass, "", cmd, "", pinLookup.pendingIndex);
            }
        }

    }

    Timer {
        id: wallpaperDebounce

        interval: 250
        onTriggered: dockWindow.applyWallpaper(dockWindow.pendingWallpaper, dockWindow.pendingOrigin)
    }

    Timer {
        id: wallpaperArmTimer

        interval: 400
        onTriggered: dockWindow.wallpaperArmed = true
    }

    Process {
        id: wallpaperShuffle

        function pick() {
            wallpaperShuffle.running = false;
            // from the tab the picker was last on: its folder, and below it
            // as deep as the picker lists
            var root = String(Prefs.wallpaperDir).replace(/\/+$/, "");
            var tab = dockWindow.folderShownFor("wallpaper");
            wallpaperShuffle.command = ["sh", "-c", "t=\"$1\"; depth=2; " + "if [ -z \"$2\" ] || [ ! -d \"$1/$2\" ]; then depth=1; else t=\"$1/$2\"; fi; " + "[ -d \"$t\" ] || exit 0; " + "find \"$t\" -maxdepth \"$depth\" -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) -printf '%P\\n' " + "| grep -v -e '^\\.' -e '/\\.' | shuf -n1 | awk -v t=\"$t\" 'NF { print t \"/\" $0 }'", "sh", root, tab];
            wallpaperShuffle.running = true;
        }

        stdout: StdioCollector {
            onStreamFinished: {
                var p = text.trim();
                if (p !== "" && p !== dockWindow.appliedWallpaper)
                    dockWindow.applyWallpaper(p);

            }
        }

    }

    Process {
        id: themeSwitchProbe

        property string pendingId: ""

        stdout: StdioCollector {
            onStreamFinished: {
                var id = themeSwitchProbe.pendingId;
                var found = text.trim();
                var wallpaper = found;

                // already browsing that folder, so keep the picture and just
                // re-derive the theme. only while the folder still has one:
                // otherwise this re-applies a path that no longer exists,
                // set-wallpaper.sh bails on the missing file, and the fallback
                // below never gets its turn
                if (found !== "" && dockWindow.appliedWallpaper.indexOf(Prefs.wallpaperDirFor(id) + "/") === 0)
                    wallpaper = dockWindow.appliedWallpaper;

                // an empty theme folder is the normal state on a fresh install.
                // last word, so nothing above can override it back to a dead path
                if (wallpaper === "")
                    wallpaper = dockWindow.fallbackWallpaper;

                // the theme is switched before the wallpaper and never gated on
                // it: bailing out here used to leave the palette on the old theme
                var home = Quickshell.env("HOME");
                if (id === "matugen" || id === "pywal") {
                    Quickshell.execDetached(["sh", "-c", "echo " + id + " > " + home + "/.cache/current_theme"]);
                } else {
                    Quickshell.execDetached(["sh", "-c", "echo " + id + " > " + home + "/.cache/current_theme && " + home + "/.config/lucid/apply-theme.sh " + id]);
                }
                dockWindow.applyWallpaper(wallpaper);
            }
        }

    }

    Process {
        id: wallpaperScanner

        // typing a folder that turns up empty shouldn't swap the desktop out
        property bool applyFallbackIfEmpty: true
        readonly property string script: Qt.resolvedUrl("./wallpaper-thumbs.sh").toString().replace("file://", "")

        // a scan asked for while one runs waits for it: stopping one cut its
        // output short, which read as an empty folder and put up the fallback
        property bool again: false
        // when the last was asked for, so an open right after a mode change skips its own
        property double lastAsk: 0

        function scan(applyFallback) {
            wallpaperScanner.lastAsk = Date.now();
            wallpaperScanner.applyFallbackIfEmpty = applyFallback !== false;
            if (wallpaperScanner.running) {
                wallpaperScanner.again = true;
                return ;
            }
            // the wallpaper in use goes along: one from outside the folder (lumen's
            // "set as wallpaper") is listed too while it is in use, marked temp
            var inUse = wallpaperState.current || dockWindow.currentWallpaperPath();
            wallpaperScanner.command = [wallpaperScanner.script, Prefs.wallpaperDir].concat(Prefs.liveWallpapers ? ["live"] : []).concat(inUse !== "" ? ["--also", inUse] : []);
            wallpaperScanner.running = true;
        }

        onExited: {
            if (!wallpaperScanner.again)
                return ;

            wallpaperScanner.again = false;
            wallpaperScanner.scan(wallpaperScanner.applyFallbackIfEmpty);
        }

        // the same files keep their cards, and with them their decoded images:
        // a rebuild decoded every one again on each open
        function fill(model, rows) {
            var same = rows.length === model.count;
            for (var j = 0; same && j < rows.length; j++) {
                same = model.get(j).path === rows[j].path && model.get(j).temp === rows[j].temp;
            }
            if (same) {
                for (var m = 0; m < rows.length; m++) {
                    if (model.get(m).thumb !== rows[m].thumb)
                        model.setProperty(m, "thumb", rows[m].thumb);

                }
                return false;
            }
            model.clear();
            for (var r = 0; r < rows.length; r++) {
                var base = rows[r].path.substring(rows[r].path.lastIndexOf("/") + 1);
                var dot = base.lastIndexOf(".");
                model.append({
                    "path": rows[r].path,
                    "name": dot > 0 ? base.substring(0, dot) : base,
                    "thumb": rows[r].thumb,
                    "temp": rows[r].temp
                });
            }
            return true;
        }

        stdout: StdioCollector {
            onStreamFinished: {
                // path, the small copy the strip decodes ("" until it exists),
                // "video" for a live wallpaper, "temp" for one from outside, and
                // the subfolder it is in ("" at the top)
                var pictures = [];
                var videos = [];
                var lines = text.split("\n");
                for (var i = 0; i < lines.length; i++) {
                    var cols = lines[i].split("\t");
                    var p = cols[0].trim();
                    if (p !== "")
                        (cols.length > 2 && cols[2].trim() === "video" ? videos : pictures).push({
                        "path": p,
                        "thumb": cols.length > 1 ? cols[1].trim() : "",
                        "temp": cols.length > 3 && cols[3].trim() === "temp",
                        "folder": cols.length > 4 ? cols[4] : ""
                    });

                }
                dockWindow.wallRows = {
                    "wallpaper": pictures,
                    "live": videos
                };
                if (dockWindow.wallFollowCurrent || !dockWindow.menuOpen) {
                    var here = dockWindow.folderOfCurrent();
                    if (here !== null)
                        dockWindow.wallFolder = here;

                    dockWindow.wallFollowCurrent = false;
                }
                var changed = dockWindow.refillPicker();
                // a picture without its thumbnail shows the original, a video shows
                // nothing: look again while the thumbnails are being cut
                if (videos.some((v) => {
                    return v.thumb === "";
                }) && thumbRetry.tries < 10) {
                    thumbRetry.tries++;
                    thumbRetry.restart();
                } else {
                    thumbRetry.tries = 0;
                }
                if (pictures.length === 0 && videos.length === 0) {
                    if (wallpaperScanner.applyFallbackIfEmpty && dockWindow.appliedWallpaper !== dockWindow.fallbackWallpaper)
                        dockWindow.applyWallpaper(dockWindow.fallbackWallpaper);

                    return;
                }
                // the open already put the strip on the current picture
                if (!changed)
                    return;

                var model = dockWindow.pickerModel;
                var want = wallpaperState.current;
                var idx = 0;
                for (var k = 0; k < model.count; k++) {
                    if (model.get(k).path === want) {
                        idx = k;
                        break;
                    }
                }
                if (launcherLoader.item)
                    launcherLoader.item.setWallpaperIndex(idx);
            }
        }

    }

    Timer {
        id: thumbRetry

        property int tries: 0

        interval: 1500
        onTriggered: wallpaperScanner.scan(false)
    }

    Process {
        id: wallpaperWatch

        stdout: StdioCollector {
            onStreamFinished: {
                var out = text.trim();
                var missing = out.indexOf("MISSING") !== -1;
                var first = "";
                var m = out.match(/FIRST:(.*)/);
                if (m)
                    first = m[1].trim();

                var onFallback = dockWindow.appliedWallpaper === "" || dockWindow.appliedWallpaper === dockWindow.fallbackWallpaper;
                if (onFallback) {
                    if (first !== "")
                        dockWindow.applyWallpaper(first);

                } else if (missing) {
                    dockWindow.applyWallpaper(first !== "" ? first : dockWindow.fallbackWallpaper);
                }
            }
        }

    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: {
            if (dockWindow.pickerMode)
                return;

            wallpaperWatch.command = ["sh", "-c", "d=\"" + Prefs.wallpaperDir + "\"; " + "cur=\"$1\"; " + "if [ -n \"$cur\" ] && [ ! -f \"$cur\" ]; then echo MISSING; fi; " + "if [ -d \"$d\" ]; then " + "f=$(find \"$d\" -maxdepth 1 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) | sort | head -n1); " + "if [ -z \"$f\" ]; then f=$(find \"$d\" -mindepth 2 -maxdepth 3 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) -printf '%P\\n' | grep -v -e '^\\.' -e '/\\.' | sort | head -n1); [ -n \"$f\" ] && f=\"$d/$f\"; fi; " + "if [ -n \"$f\" ]; then echo \"FIRST:$f\"; fi; " + "fi; exit 0", "sh", dockWindow.appliedWallpaper];
            wallpaperWatch.running = true;
        }
    }

    Process {
        id: dropResolver

        property var pendingPaths: []
        property int insertIndex: -1

        readonly property string script: 'for p in "$@"; do ' + 'n=${p##*/}; ' + 'if [ -d "$p" ]; then printf "dir\tfolder\t%s\t\t\t%s\n" "$n" "$p"; ' + 'elif [ "${p%.desktop}" != "$p" ]; then ' + 'nm=$(sed -n "s/^Name=//p" "$p" | head -n1); ' + 'ic=$(sed -n "s/^Icon=//p" "$p" | head -n1); ' + 'ex=$(sed -n "s/^Exec=//p" "$p" | head -n1 | sed "s/ *%[a-zA-Z]//g"); ' + 'wm=$(sed -n "s/^StartupWMClass=//p" "$p" | head -n1); ' + '[ -z "$nm" ] && nm="$n"; ' + 'printf "app\t%s\t%s\t%s\t%s\t%s\n" "$ic" "$nm" "$ex" "$wm" "$p"; ' + 'else ' + 'c=$(gio info -a standard::icon "$p" 2>/dev/null | sed -n "s/.*standard::icon: //p" | tr "," "\n" | sed "s/^ *//;s/ *$//" | grep -v -- "-symbolic$"); ' + 'f=""; ' + 'for i in $c; do ' + 'if [ -n "$(find "$HOME/.local/share/icons" /usr/share/icons -iname "$i.*" 2>/dev/null | head -n1)" ]; then f="$i"; break; fi; ' + 'done; ' + '[ -z "$f" ] && f=text-x-generic; ' + 'printf "file\t%s\t%s\t\t\t%s\n" "$f" "$n" "$p"; ' + 'fi; done'

        function resolve(paths, index) {
            dropResolver.running = false;
            dropResolver.pendingPaths = paths;
            dropResolver.insertIndex = index;
            dropResolver.command = ["sh", "-c", dropResolver.script, "sh"].concat(paths);
            dropResolver.running = true;
        }

        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.split("\n");
                var at = dropResolver.insertIndex;
                for (var i = 0; i < lines.length; i++) {
                    if (lines[i].trim() === "")
                        continue;

                    var f = lines[i].split("\t");
                    if (f.length < 6)
                        continue;

                    var kind = f[0];
                    var icon = f[1];
                    var name = f[2];
                    var exec = f[3];
                    var wm = f[4];
                    var path = f[5];
                    var added = false;
                    if (kind === "app" && exec !== "") {
                        added = dockWindow.addPinned(wm !== "" ? wm : name, icon, exec, name, at);
                    } else {
                        var display = name;
                        if (kind !== "dir") {
                            var dot = name.lastIndexOf(".");
                            if (dot > 0)
                                display = name.substring(0, dot);

                        }
                        added = dockWindow.addPinned(display, icon, "xdg-open " + dockWindow.shQuote(path), display, at);
                    }
                    if (added && at >= 0)
                        at += 1;

                }
            }
        }

    }

    Rectangle {
        id: shell

        property int pendingDropIndex: -1
        property bool dropActive: false
        property bool shellReady: false

        visible: dockWindow.shellShown
        opacity: dockWindow.fadesOnBar && !dockWindow.dockRevealed ? 0 : 1
        clip: dockWindow.menuInDock || dockWindow.morphing || dockWindow.osdMorphing
        anchors.bottom: parent.bottom
        anchors.bottomMargin: dockWindow.hiddenOffset + dockWindow.placementMargin
        anchors.horizontalCenter: parent.horizontalCenter
        implicitWidth: dockFace.implicitWidth
        implicitHeight: dockWindow.iconSlot + Theme.dp(20)
        width: dockWindow.menuInDock ? dockWindow.menuWidth : (dockWindow.osdShaped ? dockWindow.osdWidth : shell.implicitWidth)
        height: dockWindow.menuInDock ? dockWindow.menuHeight : (dockWindow.osdShaped ? dockWindow.osdHeight : shell.implicitHeight)
        radius: Math.min(Theme.rad(Prefs.dockRadius), Math.round(Theme.pill(shell.height)))
        // split, the islands below paint it
        color: dockWindow.splitDrawn ? "transparent" : Theme.bg
        // corners meeting the screen edge square off in notch mode
        bottomLeftRadius: dockWindow.renderAsNotch ? 0 : shell.radius
        bottomRightRadius: dockWindow.renderAsNotch ? 0 : shell.radius
        readonly property bool jellyWobbling: dockJelly.wobbling
        transform: [
            // held at its bottom edge, which a notch shares with the screen
            Jelly {
                id: dockJelly

                target: shell
                anchorY: 1
                frequency: shell.height > shell.implicitHeight + 1 ? 3.2 : 4.6
            },
            Scale {
                origin.x: dockJelly.shiftX
                xScale: dockWindow.rawPaintW > 0 ? dockWindow.paintW / dockWindow.rawPaintW : 1
            },
            Translate {
                x: dockWindow.paintX - dockWindow.rawPaintX
            }
        ]

        Component.onCompleted: readyTimer.start()

        HoverHandler {
            id: shellHover
        }

        TapHandler {
            enabled: Edit.active && !dockWindow.menuInDock
            acceptedButtons: Qt.RightButton
            onTapped: dockWindow.editDock()
        }

        Timer {
            id: readyTimer

            interval: 50
            onTriggered: shell.shellReady = true
        }

        Behavior on opacity {
            enabled: dockWindow.fadesOnBar

            NumberAnimation {
                duration: Theme.barMs(180)
                easing.type: Easing.OutCubic
            }

        }

        Behavior on anchors.bottomMargin {
            enabled: !dockWindow.snapPlacement && !dockWindow.editDragging

            NumberAnimation {
                duration: Theme.durLong
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.easeEmphasizedDecel
            }

        }

        Behavior on width {
            enabled: shell.shellReady && (dockWindow.morphing || dockWindow.osdMorphing)

            NumberAnimation {
                duration: dockWindow.shellResizeMs
                easing.type: Easing.Bezier
                easing.bezierCurve: dockWindow.shellCurve
            }

        }

        Behavior on height {
            enabled: shell.shellReady

            NumberAnimation {
                duration: dockWindow.shellResizeMs
                easing.type: Easing.Bezier
                easing.bezierCurve: dockWindow.shellCurve
            }

        }

        // split: an island per group, each hugging its group at seam 1. towards 0 they
        // spread over the shell between them and their inner corners square off, so
        // they close up into the slab the launcher grows from
        Item {
            id: islands

            readonly property real s: dockWindow.seam
            readonly property real pad: dockWindow.splitPad
            // the face's row, in the shell's coordinates
            readonly property real fx: dockFace.x + iconRow.x
            readonly property real lx0: islands.fx + launcherItem.x - islands.pad
            readonly property real lx1: islands.fx + launcherItem.x + launcherItem.width + islands.pad
            // the rows' own test, not visible: that reads false while the face is faded out
            readonly property bool hasPins: pinnedRow.width > 0.5 || pinnedRow.dragging
            readonly property real px0: islands.fx + pinnedRow.x - islands.pad
            readonly property real px1: islands.fx + pinnedRow.x + pinnedRow.width + islands.pad
            readonly property bool hasRunning: runningGroup.width > 0.5 || runningRow.dragging
            // the running apps' island buds off the one before it as the first arrives
            readonly property real rx0: (islands.hasPins ? islands.px1 : islands.lx1) + dockWindow.splitGap * runningGroup.fill
            readonly property real rx1: islands.fx + runningGroup.x + runningGroup.width + islands.pad * runningGroup.fill
            // where neighbours meet once closed up, leaving the end pieces wide enough
            // for the shell's own corners so nothing pops as the shell takes over
            readonly property real reach: shell.radius * 2
            readonly property real m1: Math.min(Math.max((islands.lx1 + (islands.hasPins ? islands.px0 : islands.rx0)) / 2, islands.reach), shell.width - islands.reach)
            readonly property real m2: Math.max(Math.min((islands.px1 + islands.rx0) / 2, shell.width - islands.reach), islands.m1)
            // the corner an island rounds where it faces a neighbour
            readonly property real inner: Math.min(Theme.rad(Prefs.dockRadius), Math.round(Theme.pill(shell.implicitHeight))) * islands.s

            function mix(closed, apart) {
                return closed + (apart - closed) * islands.s;
            }

            function corner(r, piece) {
                return Math.max(0, Math.min(r, piece.width / 2, piece.height / 2));
            }

            anchors.fill: parent
            visible: dockWindow.splitDrawn

            Rectangle {
                id: islandL

                readonly property bool joined: islands.hasPins || islands.hasRunning

                x: islands.mix(0, islands.lx0)
                y: islands.mix(0, dockFace.y)
                width: islands.mix(islandL.joined ? islands.m1 : shell.width, islands.lx1) - islandL.x
                height: shell.height - islandL.y
                color: Theme.bg
                topLeftRadius: islands.corner(shell.radius, islandL)
                bottomLeftRadius: islands.corner(shell.bottomLeftRadius, islandL)
                topRightRadius: islands.corner(islandL.joined ? islands.inner : shell.radius, islandL)
                bottomRightRadius: islands.corner(islandL.joined ? islands.inner : shell.bottomRightRadius, islandL)
            }

            Rectangle {
                id: islandP

                visible: islands.hasPins
                x: islands.mix(islands.m1, islands.px0)
                y: islandL.y
                width: islands.mix(islands.hasRunning ? islands.m2 : shell.width, islands.px1) - islandP.x
                height: islandL.height
                color: Theme.bg
                topLeftRadius: islands.corner(islands.inner, islandP)
                bottomLeftRadius: islands.corner(islands.inner, islandP)
                topRightRadius: islands.corner(islands.hasRunning ? islands.inner : shell.radius, islandP)
                bottomRightRadius: islands.corner(islands.hasRunning ? islands.inner : shell.bottomRightRadius, islandP)
            }

            Rectangle {
                id: islandR

                visible: islands.hasRunning && islandR.width > 0.5
                x: islands.mix(islands.hasPins ? islands.m2 : islands.m1, islands.rx0)
                y: islandL.y
                width: Math.max(0, islands.mix(shell.width, islands.rx1) - islandR.x)
                height: islandL.height
                color: Theme.bg
                topLeftRadius: islands.corner(islands.inner, islandR)
                bottomLeftRadius: islands.corner(islands.inner, islandR)
                topRightRadius: islands.corner(shell.radius, islandR)
                bottomRightRadius: islands.corner(shell.bottomRightRadius, islandR)
            }

        }

        DropArea {
            anchors.fill: parent
            keys: ["text/uri-list"]
            enabled: !dockWindow.menuInDock && Prefs.dockOn

            onEntered: (drag) => {
                if (dockWindow.localPaths(drag.urls).length === 0) {
                    drag.accepted = false;
                    return;
                }
                shell.dropActive = true;
            }
            onExited: {
                shell.dropActive = false;
                shell.pendingDropIndex = -1;
            }
            onPositionChanged: (drag) => {
                var mapped = pinnedRow.mapFromItem(shell, drag.x, drag.y);
                var candidate = Math.round(mapped.x / dockWindow.slotPitch);
                shell.pendingDropIndex = Math.max(0, Math.min(appListModel.count, candidate));
            }
            onDropped: (drop) => {
                var paths = dockWindow.localPaths(drop.urls);
                var at = shell.pendingDropIndex;
                shell.dropActive = false;
                shell.pendingDropIndex = -1;
                if (paths.length > 0)
                    dockWindow.pinDroppedPaths(paths, at);

            }
        }

        Item {
            id: dockFace

            implicitWidth: iconRow.implicitWidth + (Prefs.dockSplit ? dockWindow.splitPad * 2 : Theme.dp(24))
            width: shell.implicitWidth
            height: shell.implicitHeight
            // centred while the shell is narrower, as it is on its way to the osd's
            // card. an x rather than a left margin: the anchor reran it as the
            // shell resized and looped
            x: Math.min(0, (shell.width - shell.implicitWidth) / 2)
            anchors.bottom: parent.bottom
            opacity: (dockWindow.menuInDock || dockWindow.launcherFromHidden || dockWindow.osdShaped) ? 0 : 1
            visible: dockFace.opacity > 0

            Behavior on opacity {
                enabled: !dockWindow.launcherFromHidden && !dockWindow.osdRising

                SequentialAnimation {
                    PauseAnimation {
                        duration: Theme.ms(dockWindow.dockFaceDelay)
                    }

                    NumberAnimation {
                        duration: Theme.ms(dockWindow.dockFaceFade)
                    }

                }

            }

            Row {
                id: iconRow

                anchors.left: parent.left
                anchors.leftMargin: Prefs.dockSplit ? dockWindow.splitPad : Theme.dp(12)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.dp(10)

                DockItem {
                    id: launcherItem

                    displayName: I18n.tr("Launcher")
                    isToggle: true
                    pointerInside: dockWindow.pointerOnDock
                    toggleActive: dockWindow.menuInDock
                    iconContent: Component {
                        UI.LauncherGrid {
                            anchors.fill: parent
                            lit: launcherItem.hovered || dockWindow.menuInDock
                        }

                    }
                    onRequestToggle: {
                        // open in a bar's Start module, it comes down here instead
                        if (dockWindow.launcherHost) {
                            dockWindow.openedFromDock = true;
                            return ;
                        }
                        if (!dockWindow.menuOpen)
                            dockWindow.setSearchText("");

                        dockWindow.openedFromDock = !dockWindow.menuOpen;
                        dockWindow.aimLauncher();
                        dockWindow.menuOpen = !dockWindow.menuOpen;
                    }
                }

                // split, the gap between the launcher's island and the pins'
                Rectangle {
                    width: Prefs.dockSplit ? dockWindow.splitGap : 1
                    height: Math.round(dockWindow.iconSlot * 0.5)
                    color: Prefs.dockSplit ? "transparent" : Theme.outline
                    visible: !Prefs.dockSplit || islands.hasPins
                    anchors.verticalCenter: parent.verticalCenter
                }

                DockRow {
                    id: pinnedRow

                    dragMode: "reorder"
                    // with desktop icons on, a pin pulled off lands there instead of unpinning
                    desktopDrop: DesktopIcons.live
                    model: appListModel
                    clients: dockWindow.clientsData
                    activeWorkspaceId: dockWindow.activeWorkspaceId
                    focusedAddress: dockWindow.focusedAddress
                    ready: shell.shellReady
                    pointerInside: dockWindow.pointerOnDock
                    dropActive: shell.dropActive || dockWindow.pinArmed
                    reserveSlot: shell.dropActive || dockWindow.pinArmed
                    dropIndex: shell.dropActive ? shell.pendingDropIndex : dockWindow.pinDropIndex
                    onStackPopupRequested: (view, appId, iconName, command) => dockWindow.openStackPopup(view, appId, iconName, command)
                    onContextMenuRequested: (view, appId, command) => dockWindow.openContextMenu(view, appId, true, command)
                    onLaunchRecorded: (name) => dockWindow.recordLaunch(name)
                    onOrderChanged: dockWindow.persistOrder()
                    onRemoveRequested: (index) => dockWindow.removePinnedAt(index)
                }

                Item {
                    id: runningGroup

                    readonly property int lead: Prefs.dockSplit ? dockWindow.splitGap + dockWindow.splitPad : Theme.dp(21)
                    readonly property real fill: Math.min(1, runningRow.width / runningGroup.lead)

                    width: runningRow.width > 0.5 ? runningRow.width + runningGroup.lead * runningGroup.fill : 0
                    height: dockWindow.iconSlot
                    visible: runningGroup.width > 0.5 || runningRow.dragging

                    Rectangle {
                        visible: !Prefs.dockSplit
                        width: 1
                        height: Math.round(dockWindow.iconSlot * 0.5)
                        color: Theme.outline
                        opacity: runningGroup.fill
                        x: Math.round(runningGroup.lead / 2)
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    DockRow {
                        id: runningRow

                        x: runningGroup.lead
                        originX: shell.x + runningGroup.x
                        dragMode: "pin"
                        model: runningAppsModel
                        clients: dockWindow.clientsData
                        activeWorkspaceId: dockWindow.activeWorkspaceId
                        focusedAddress: dockWindow.focusedAddress
                        ready: shell.shellReady
                        onStackPopupRequested: (view, appId, iconName, command) => dockWindow.openStackPopup(view, appId, iconName, command)
                        onContextMenuRequested: (view, appId, command) => dockWindow.openContextMenu(view, appId, false, command)
                        onLaunchRecorded: (name) => dockWindow.recordLaunch(name)
                        pointerInside: dockWindow.pointerOnDock
                        pinArmed: dockWindow.pinArmed
                        dropIndex: dockWindow.pinDropIndex
                        onPinDragCenterChanged: dockWindow.updatePinArm()
                        onPinRequested: (appId, index, from) => {
                            pinnedRow.landFrom = from;
                            dockWindow.pinRunningApp(appId, index);
                            pinnedRow.landFrom = -1;
                        }
                    }

                }

            }

        }

        // the osd, while the dock is its card. built only where that can happen
        Loader {
            id: osdFaceLoader

            active: !!dockWindow.osd && ((Prefs.osdDockMorph && Prefs.osdNotch && Prefs.dockNotch) || dockWindow.osdShaped)
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: dockWindow.osdShaped ? shell.width : dockWindow.osdWidth
            height: dockWindow.osdShaped ? shell.height : dockWindow.osdHeight
            opacity: dockWindow.osdShaped ? 1 : 0
            visible: osdFaceLoader.opacity > 0

            sourceComponent: OSD.OsdFace {
                osd: dockWindow.osd
                live: osdFaceLoader.visible
            }

            Behavior on opacity {
                SequentialAnimation {
                    PauseAnimation {
                        duration: Theme.ms(dockWindow.osdFaceDelay)
                    }

                    NumberAnimation {
                        duration: Theme.ms(dockWindow.osdFaceFade)
                    }

                }

            }

        }

        Loader {
            id: launcherLoader

            active: dockWindow.launcherBuilt
            width: dockWindow.menuWidth - dockWindow.panelPadding
            height: dockWindow.menuHeight - dockWindow.panelPadding
            anchors.centerIn: parent
            opacity: dockWindow.menuInDock ? 1 : 0
            visible: launcherLoader.opacity > 0

            sourceComponent: LauncherFace {
                targetWidth: dockWindow.menuWidth - dockWindow.panelPadding
                targetHeight: dockWindow.menuHeight - dockWindow.panelPadding
                mode: dockWindow.mode
                model: resultsModel
                resultCount: dockWindow.resultCount
                wallpaperModel: dockWindow.pickerModel
                kindRailWidth: dockWindow.wallKindRailWidth
                folders: dockWindow.wallFoldersOn ? dockWindow.wallFolders : []
                folderShown: dockWindow.wallSearching ? "" : dockWindow.wallFolderShown
                folderSearching: dockWindow.wallSearching
                folderBarHeight: dockWindow.wallFolderBarH
                onFolderRequested: (key) => dockWindow.pickFolder(key)
                onFolderStepRequested: (delta) => dockWindow.stepFolder(delta)
                onPickerKindRequested: (kind) => dockWindow.setSearchText(kind === "live" ? ">live" : ">wallpaper", true)
                wallHeroW: dockWindow.wallHeroW
                wallHeroH: dockWindow.wallHeroH
                wallMidW: dockWindow.wallMidW
                wallMidH: dockWindow.wallMidH
                wallSmallW: dockWindow.wallSmallW
                wallSmallH: dockWindow.wallSmallH
                wallTinyW: dockWindow.wallTinyW
                wallTinyH: dockWindow.wallTinyH
                wallCardGap: dockWindow.wallCardGap
                appliedWallpaper: dockWindow.appliedWallpaper
                highlightQuery: dockWindow.filterQuery
                showPowerChips: Prefs.launcherPowerChips
                powerButtons: String(Prefs.launcherPowerButtons).split(",")
                armedPower: dockWindow.armedPower
                onPowerChipTapped: (id) => dockWindow.requestPower(id)
                onActivated: (index) => dockWindow.activateResult(index)
                onCloseRequested: dockWindow.menuOpen = false
                onBackRequested: dockWindow.setSearchText(dockWindow.mode === "commands" ? "" : ">")
                onModeRequested: (m) => {
                    if (m === "power") {
                        dockWindow.menuOpen = false;
                        dockWindow.openSession();
                        return ;
                    }
                    dockWindow.setSearchText(dockWindow.prefixFor(m));
                }
                onDeleteRequested: (index) => dockWindow.deleteResult(index)
                onHideRequested: (index) => dockWindow.hideResult(index)
                onSwapped: {
                    dockWindow.rebuildResults();
                    launcherLoader.item.resetSelection();
                    // the picker's cards came in with the swap: centre them now, and
                    // keep that from reading as a scrub that previews a picture
                    if (dockWindow.shownPicker) {
                        dockWindow.syncStripToCurrent(true);
                        dockWindow.wallpaperArmed = false;
                        wallpaperArmTimer.restart();
                    }
                }
                onClearRequested: Clip.wipe()
                onWallpaperPreviewed: (path) => dockWindow.requestWallpaper(path)
                onWallpaperChosen: (path) => {
                    var picker = launcherLoader.item ? launcherLoader.item.wallStrip : null;
                    dockWindow.applyWallpaper(path, picker ? Qt.point(picker.originX, picker.originY) : Qt.point(-1, -1));
                    dockWindow.menuOpen = false;
                }
            }

            Behavior on width {
                enabled: shell.shellReady

                NumberAnimation {
                    duration: dockWindow.shellResizeMs
                    easing.type: Easing.Bezier
                    easing.bezierCurve: dockWindow.morphCurve
                }

            }

            Behavior on height {
                enabled: shell.shellReady

                NumberAnimation {
                    duration: dockWindow.shellResizeMs
                    easing.type: Easing.Bezier
                    easing.bezierCurve: dockWindow.morphCurve
                }

            }

            Behavior on opacity {
                SequentialAnimation {
                    PauseAnimation {
                        duration: Theme.ms(dockWindow.contentFadeDelay)
                    }

                    NumberAnimation {
                        duration: Theme.ms(200)
                    }

                }

            }

        }

    }

    // the face goes where the launcher is shown, and stays with a bar module until
    // its panel has shut
    Binding {
        target: launcherLoader.item
        property: "parent"
        value: dockWindow.faceLent && dockWindow.faceLent.faceSlot ? dockWindow.faceLent.faceSlot : launcherLoader
        when: launcherLoader.item !== null
        restoreMode: Binding.RestoreNone
    }

    // edit mode: an outline along the dock's own edge, and a handle above it to carry it up or down
    DockEditOutline {
        dock: dockWindow
        shellItem: shell
        islands: [islandL, islandP, islandR]
        hot: shellHover.hovered || editHandle.hot
    }

    DockEditHandle {
        id: editHandle

        dock: dockWindow
        shellItem: shell
    }

    Connections {
        function onLauncherRequested() {
            dockWindow.openLauncher("");
        }

        target: Edit
    }

    Rectangle {
        visible: Prefs.debugRegions
        x: 0
        y: 0
        width: parent.width
        height: Math.max(0, shell.y)
        color: dockWindow.dragging ? "#3800e5ff" : "#1a00b0ff"
        border.color: dockWindow.dragging ? "#ff00e5ff" : "#8000b0ff"
        border.width: 2

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theme.dp(8)
            text: I18n.tr("dock surface headroom - %1 x %2 transparent", Math.round(parent.width), Math.round(parent.height)) + (dockWindow.dragging ? I18n.tr(" (INPUT LIVE: dragging)") : I18n.tr(", input masked out"))
            color: "#cc80d8ff"
            font.pixelSize: Theme.dp(12)
            font.variableAxes: Theme.axes(12, 420, 0)
            font.family: Theme.fontFamily
        }

    }

    mask: Region {
        x: dockWindow.maskWhole ? 0 : dockWindow.paintX
        y: dockWindow.maskWhole ? 0 : dockWindow.paintY
        width: dockWindow.maskWhole ? dockWindow.width : (dockWindow.shellShown ? dockWindow.paintW : 0)
        height: dockWindow.maskWhole ? dockWindow.height : (dockWindow.shellShown ? dockWindow.paintH : 0)

        Region {
            item: revealArea.enabled ? revealArea : null
        }

        Region {
            item: restArea.enabled ? restArea : null
        }

        Region {
            x: editHandle.x
            y: editHandle.y
            width: editHandle.shown ? editHandle.width : 0
            height: editHandle.shown ? editHandle.height : 0
        }

    }

    Repeater {
        model: dockWindow.renderAsNotch ? 2 : 0

        DockFlare {
            required property int index

            readonly property bool isRight: index === 1

            size: Theme.dp(Prefs.dockNotchFlare)
            depth: Math.max(0, Math.min(size, Math.floor(dockWindow.paintH - shell.radius)))
            mirrored: isRight
            x: isRight ? dockWindow.paintX + dockWindow.paintW : dockWindow.paintX - width
            y: dockWindow.paintY + dockWindow.paintH - height
            z: shell.z
            visible: dockWindow.renderAsNotch && shell.visible && (isRight ? dockWindow.barUnderRight : dockWindow.barUnderLeft)
        }

    }


    BackgroundEffect.blurRegion: (Theme.blurAmount > 0 && shell.shellReady && dockWindow.shellShown && shell.opacity > 0.5) ? dockBlurRegion : null

    function regionLo(v) {
        return Math.ceil(v - 0.002);
    }

    function regionHi(v) {
        return Math.floor(v + 0.002);
    }

    // the shell, or while it is split, one part per island. clipped to the surface:
    // hyprland frosts the whole layer for a region wholly outside it, and the jelly
    // squashing a hidden dock takes its last row past the edge
    Region {
        id: dockBlurRegion

        // the shell (the osd too, while it is the card) pulled in a pixel along its
        // curved corners only: the region is hard-edged, and kept to the painted
        // curve it frosts the curve's antialiasing, a ragged rim. two bands put the
        // flat edges back at full extent
        readonly property real topIn: shell.radius
        readonly property real bottomIn: Math.max(shell.bottomLeftRadius, shell.bottomRightRadius)
        readonly property real sideIn: Math.max(shell.radius, dockBlurRegion.bottomIn)

        intersection: Intersection.Intersect

        Region {
            x: dockWindow.regionLo(dockWindow.paintX + 1)
            y: dockWindow.regionLo(dockWindow.paintY + 1)
            width: dockWindow.splitDrawn ? 0 : Math.max(0, dockWindow.regionHi(dockWindow.paintX + dockWindow.paintW - 1) - dockWindow.regionLo(dockWindow.paintX + 1))
            height: Math.max(0, dockWindow.regionHi(dockWindow.paintY + dockWindow.paintH - 1) - dockWindow.regionLo(dockWindow.paintY + 1))
            radius: Math.max(0, shell.radius - 1)
            bottomLeftRadius: Math.max(0, shell.bottomLeftRadius - 1)
            bottomRightRadius: Math.max(0, shell.bottomRightRadius - 1)
        }

        Region {
            x: dockWindow.regionLo(dockWindow.paintX + dockBlurRegion.sideIn)
            y: dockWindow.regionLo(dockWindow.paintY)
            width: dockWindow.splitDrawn ? 0 : Math.max(0, dockWindow.regionHi(dockWindow.paintX + dockWindow.paintW - dockBlurRegion.sideIn) - dockWindow.regionLo(dockWindow.paintX + dockBlurRegion.sideIn))
            height: Math.max(0, dockWindow.regionHi(dockWindow.paintY + dockWindow.paintH) - dockWindow.regionLo(dockWindow.paintY))
        }

        Region {
            x: dockWindow.regionLo(dockWindow.paintX)
            y: dockWindow.regionLo(dockWindow.paintY + dockBlurRegion.topIn)
            width: dockWindow.splitDrawn ? 0 : Math.max(0, dockWindow.regionHi(dockWindow.paintX + dockWindow.paintW) - dockWindow.regionLo(dockWindow.paintX))
            height: Math.max(0, dockWindow.regionHi(dockWindow.paintY + dockWindow.paintH - dockBlurRegion.bottomIn) - dockWindow.regionLo(dockWindow.paintY + dockBlurRegion.topIn))
        }

        Region {
            x: dockWindow.regionLo(dockWindow.paintX + islandL.x * dockWindow.paintSX)
            y: dockWindow.regionLo(dockWindow.paintY + islandL.y * dockJelly.yScale)
            width: islandL.visible ? Math.max(0, dockWindow.regionHi(dockWindow.paintX + (islandL.x + islandL.width) * dockWindow.paintSX) - dockWindow.regionLo(dockWindow.paintX + islandL.x * dockWindow.paintSX)) : 0
            height: Math.max(0, dockWindow.regionHi(dockWindow.paintY + (islandL.y + islandL.height) * dockJelly.yScale) - dockWindow.regionLo(dockWindow.paintY + islandL.y * dockJelly.yScale))
            topLeftRadius: islandL.topLeftRadius
            topRightRadius: islandL.topRightRadius
            bottomLeftRadius: islandL.bottomLeftRadius
            bottomRightRadius: islandL.bottomRightRadius
        }

        Region {
            x: dockWindow.regionLo(dockWindow.paintX + islandP.x * dockWindow.paintSX)
            y: dockWindow.regionLo(dockWindow.paintY + islandP.y * dockJelly.yScale)
            width: islandP.visible ? Math.max(0, dockWindow.regionHi(dockWindow.paintX + (islandP.x + islandP.width) * dockWindow.paintSX) - dockWindow.regionLo(dockWindow.paintX + islandP.x * dockWindow.paintSX)) : 0
            height: Math.max(0, dockWindow.regionHi(dockWindow.paintY + (islandP.y + islandP.height) * dockJelly.yScale) - dockWindow.regionLo(dockWindow.paintY + islandP.y * dockJelly.yScale))
            topLeftRadius: islandP.topLeftRadius
            topRightRadius: islandP.topRightRadius
            bottomLeftRadius: islandP.bottomLeftRadius
            bottomRightRadius: islandP.bottomRightRadius
        }

        Region {
            x: dockWindow.regionLo(dockWindow.paintX + islandR.x * dockWindow.paintSX)
            y: dockWindow.regionLo(dockWindow.paintY + islandR.y * dockJelly.yScale)
            width: islandR.visible ? Math.max(0, dockWindow.regionHi(dockWindow.paintX + (islandR.x + islandR.width) * dockWindow.paintSX) - dockWindow.regionLo(dockWindow.paintX + islandR.x * dockWindow.paintSX)) : 0
            height: Math.max(0, dockWindow.regionHi(dockWindow.paintY + (islandR.y + islandR.height) * dockJelly.yScale) - dockWindow.regionLo(dockWindow.paintY + islandR.y * dockJelly.yScale))
            topLeftRadius: islandR.topLeftRadius
            topRightRadius: islandR.topRightRadius
            bottomLeftRadius: islandR.bottomLeftRadius
            bottomRightRadius: islandR.bottomRightRadius
        }

        // an edge blend: its square less the circle its curve is drawn from, a
        // pixel wider so the hard edge stays inside the curve's antialiasing
        Region {
            x: dockWindow.paintX - dockWindow.blendSize
            y: dockWindow.regionLo(dockWindow.blendY)
            // on a bottom bar a blend past the bar's end is not drawn, so it takes no blur
            width: dockWindow.barUnderLeft && dockWindow.blendDepth > 0 ? dockWindow.blendSize : 0
            height: dockWindow.regionHi(dockWindow.blendY + dockWindow.blendDepth) - dockWindow.regionLo(dockWindow.blendY)

            Region {
                shape: RegionShape.Ellipse
                intersection: Intersection.Subtract
                x: dockWindow.paintX - 2 * dockWindow.blendSize - 1
                y: Math.round(dockWindow.blendY) - dockWindow.blendDepth - 1
                width: 2 * dockWindow.blendSize + 2
                height: 2 * dockWindow.blendDepth + 2
            }

        }

        Region {
            x: dockWindow.paintX + dockWindow.paintW
            y: dockWindow.regionLo(dockWindow.blendY)
            width: dockWindow.barUnderRight && dockWindow.blendDepth > 0 ? dockWindow.blendSize : 0
            height: dockWindow.regionHi(dockWindow.blendY + dockWindow.blendDepth) - dockWindow.regionLo(dockWindow.blendY)

            Region {
                shape: RegionShape.Ellipse
                intersection: Intersection.Subtract
                x: dockWindow.paintX + dockWindow.paintW - 1
                y: Math.round(dockWindow.blendY) - dockWindow.blendDepth - 1
                width: 2 * dockWindow.blendSize + 2
                height: 2 * dockWindow.blendDepth + 2
            }

        }

    }

}
