import QtQuick
import Quickshell
import qs

// the dock on your wallpaper, close up: your pinned apps and the open ones,
// sized and placed as the settings below have it. a hover setting changed shows
// on one app for a moment; auto-hide switched on acts itself out
PreviewFrame {
    id: preview

    readonly property real screenW: Monitors.mainScreen ? Monitors.mainScreen.width : 1920
    readonly property real screenH: Monitors.mainScreen ? Monitors.mainScreen.height : 1080
    readonly property real viewW: preview.innerWidth
    // a stretch of the bottom edge around the dock, no closer than 0.9x
    readonly property real span: Math.min(Math.max(sketch.widthPx + Theme.dp(320), preview.viewW / 0.9), Math.max(preview.screenW, sketch.widthPx + Theme.dp(40)))
    readonly property real fit: preview.viewW / preview.span
    readonly property var apps: pins.apps

    title: I18n.tr("Your dock")
    summary: (Prefs.dockSplit ? I18n.tr("Split") : (Prefs.dockNotch ? I18n.tr("Notch") : I18n.tr("Island"))) + (Prefs.dockAutoHide ? (Prefs.dockDynamicHide ? I18n.tr(" · dynamic hiding") : I18n.tr(" · auto-hide")) : "")
    // the dock, its margin, a hovered app's lift and its tooltip, and some sky
    viewHeight: Math.ceil((sketch.tallPx + Theme.dp(Prefs.dockBottomMargin) + Theme.dp(96)) * preview.fit / 8) * 8

    // the wallpaper at the dock's scale, or wider still to cover the frame
    DesktopBackdrop {
        readonly property real s: Math.max(preview.fit, preview.viewW / preview.screenW, preview.viewHeight / preview.screenH)

        x: (preview.viewW - width) / 2
        y: preview.viewHeight - height
        width: preview.screenW * s
        height: preview.screenH * s
    }

    DockSketch {
        id: sketch

        width: preview.viewW
        height: preview.viewHeight
        fit: preview.fit
        apps: preview.apps
        opacity: Prefs.dockOn ? 1 : 0.35
    }

    // a hover setting changed: the middle app shows it for a moment
    Timer {
        id: demoEnd

        interval: 1600
        onTriggered: sketch.demoHover = -1
    }

    // switched on, auto-hide shows itself: down off the edge, and back
    SequentialAnimation {
        id: hideDemo

        NumberAnimation {
            target: sketch
            property: "away"
            to: 1
            duration: Theme.ms(320)
            easing.type: Easing.InCubic
        }

        PauseAnimation {
            duration: 900
        }

        NumberAnimation {
            target: sketch
            property: "away"
            to: 0
            duration: Theme.ms(420)
            easing.type: Easing.OutCubic
        }

    }

    Connections {
        function demo() {
            if (!preview.visible || sketch.cells.length < 2)
                return ;

            sketch.demoHover = Math.min(sketch.cells.length - 1, 1 + Math.floor((sketch.cells.length - 1) / 2));
            demoEnd.restart();
        }

        function onDockMagnifyChanged() {
            demo();
        }

        function onDockHoverEffectChanged() {
            demo();
        }

        function onDockShowTooltipsChanged() {
            demo();
        }

        function onDockAutoHideChanged() {
            hideDemo.stop();
            sketch.away = 0;
            if (Prefs.dockAutoHide && preview.visible)
                hideDemo.start();

        }

        target: Prefs
    }

    PinnedApps {
        id: pins
    }

}
