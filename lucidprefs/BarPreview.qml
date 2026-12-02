import QtQuick
import Quickshell
import qs

// the bar on your wallpaper, drawn from its settings: its style, edge, sizes and
// your modules in their zones. zoomed as far in as the arrangement allows: the
// space between the zones is shortened, everything else is to scale. the real
// bar shows the exact content, live, as its settings change
PreviewFrame {
    id: preview

    readonly property var barScreen: Monitors.barPlacement || Monitors.mainScreen
    readonly property real screenW: preview.barScreen ? preview.barScreen.width : 1920
    readonly property real screenH: preview.barScreen ? preview.barScreen.height : 1080
    readonly property real viewW: preview.innerWidth
    // drawn: the screen width it is drawn over, what the modules need, no closer
    // than 0.7x, no wider than the real screen unless the modules are
    readonly property real span: Math.min(Math.max(sketch.needPx, preview.viewW / 0.7), Math.max(preview.screenW, sketch.needPx))
    readonly property real fit: preview.viewW / preview.span
    readonly property var apps: pins.apps
    property string demoKey: ""

    title: I18n.tr("Your bar")
    summary: (Prefs.barFull ? I18n.tr("Full bar") : Prefs.barNotch ? I18n.tr("Notches") : I18n.tr("Islands")) + "  ·  " + (Prefs.barPopupMode ? (Prefs.barPopupNotched ? I18n.tr("notched pop-up") : I18n.tr("pop-up")) : I18n.tr("morph")) + (Prefs.barAutoHide ? I18n.tr("  ·  auto-hide") : "")
    // room for the bar and a panel open under it, in steps, so dragging a
    // slider only now and then moves the page under it
    viewHeight: Math.ceil((sketch.panelBottom + 16 * Theme.uiScale * preview.fit) / 16) * 16

    // the wallpaper behind the drawn bar, at its scale or wider to cover the frame
    DesktopBackdrop {
        readonly property real s: Math.max(preview.fit, preview.viewW / preview.screenW, preview.viewHeight / preview.screenH)

        x: (preview.viewW - width) / 2
        y: Prefs.barBottom ? preview.viewHeight - height : 0
        width: preview.screenW * s
        height: preview.screenH * s
    }

    BarSketch {
        id: sketch

        width: preview.viewW
        height: preview.viewHeight
        span: preview.span
        fit: preview.fit
        openKey: preview.demoKey
        apps: preview.apps
        opacity: Prefs.barEnabled ? 1 : 0.35
    }

    // a pop-up setting changed: the drawn bar opens a panel for a moment
    Timer {
        id: demoEnd

        interval: 2200
        onTriggered: preview.demoKey = ""
    }

    // switched on, the drawn bar shows it: off its edge, and back
    SequentialAnimation {
        id: hideDemo

        NumberAnimation {
            target: sketch
            property: "away"
            to: 1
            duration: Theme.barMs(320)
            easing.type: Easing.InCubic
        }

        PauseAnimation {
            duration: 900
        }

        NumberAnimation {
            target: sketch
            property: "away"
            to: 0
            duration: Theme.barMs(420)
            easing.type: Easing.OutCubic
        }

    }

    Connections {
        function demo() {
            if (!preview.visible)
                return ;

            preview.demoKey = "auto";
            demoEnd.restart();
        }

        function onBarPopupModeChanged() {
            demo();
        }

        function onBarPopupNotchedChanged() {
            demo();
        }

        function onBarPopupGapChanged() {
            demo();
        }

        function onBarAutoHideChanged() {
            hideDemo.stop();
            sketch.away = 0;
            if (Prefs.barAutoHide && preview.visible)
                hideDemo.start();

        }

        target: Prefs
    }

    PinnedApps {
        id: pins
    }

}
