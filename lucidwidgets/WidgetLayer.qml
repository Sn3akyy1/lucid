import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs

Variants {
    id: variants

    model: Quickshell.screens

    Scope {
        id: unit

        required property var modelData

        PanelWindow {
            id: layer

            PaletteFade {
                active: layer.visible
            }

            PointerPoke {
            }

            readonly property bool suppressed: Prefs.widgetHideFullscreen && layer.fullscreenUp
            // the keys are the board's only after a click on it, and go back the moment
            // a window is focused, as the desktop's do. on-demand at rest, it took them
            // from your window whenever it mapped again (a fullscreen window leaving,
            // with widgets hidden over it) or hyprland refocused under the pointer (#145)
            property bool armed: false
            // a moment's exclusive grab as a click arms it: hyprland only focuses an
            // on-demand layer as it maps or when clicked, and at the click it was not one
            property bool regrab: false

            function arm() {
                layer.armed = true;
                layer.regrab = true;
                regrabTimer.restart();
            }

            // what can cover a pointer drawn here (HeldPointer): windows, unless lifted
            readonly property int pointerSurface: deck.panelLive ? WlrLayer.Overlay : WlrLayer.Bottom
            readonly property bool fullscreenUp: {
                var t = Hyprland.activeToplevel;
                if (!t || !t.lastIpcObject)
                    return false;

                return (t.lastIpcObject.fullscreen || 0) > 0;
            }

            screen: unit.modelData
            visible: Prefs.loaded && Widgets.loaded && (deck.panelLive || ((Prefs.widgetsEnabled || deck.stowing) && Widgets.count > 0 && !layer.suppressed))
            color: "transparent"
            // reserves nothing and refuses to be shrunk into the bar and dock's strips,
            // so a card can be dragged to a true screen edge and sit under the dock.
            // setting exclusiveZone at all would silently undo this
            exclusionMode: ExclusionMode.Ignore
            // the widget panel lifts the whole board over the windows until it has slid away
            WlrLayershell.layer: deck.panelLive ? WlrLayer.Overlay : (Prefs.widgetOnTop ? WlrLayer.Top : WlrLayer.Bottom)
            WlrLayershell.keyboardFocus: deck.panelUp || layer.regrab ? WlrKeyboardFocus.Exclusive : (layer.armed || deck.editing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            // lastIpcObject only moves when something asks it to, so nudge it on the
            // events that can change whether a window is fullscreen
            Connections {
                function onRawEvent(event) {
                    if (event.name === "fullscreen" || event.name === "activewindowv2" || event.name === "closewindow")
                        fullscreenPoll.restart();

                }

                enabled: Prefs.widgetHideFullscreen
                target: Hyprland
            }

            Timer {
                id: stowEnd

                onTriggered: deck.stowing = false
            }

            Timer {
                id: regrabTimer

                interval: 60
                onTriggered: layer.regrab = false
            }

            Connections {
                function onActiveToplevelChanged() {
                    if (ToplevelManager.activeToplevel)
                        layer.armed = false;

                }

                target: ToplevelManager
            }

            Timer {
                id: fullscreenPoll

                interval: 120
                onTriggered: Hyprland.refreshToplevels()
            }

            Item {
                id: deck

                // bumped whenever the repeater's children change, so frameAt() bindings re-run
                property int rev: 0
                property Item dragFrame: null

                readonly property string screenName: layer.screen ? layer.screen.name : ""
                readonly property bool isPrimary: layer.screen !== null && layer.screen === Monitors.mainScreen
                // the widget panel is open on this screen, and still on its way out
                readonly property bool panelUp: Widgets.panelScreen !== "" && Widgets.panelScreen === deck.screenName
                readonly property bool panelLive: deck.panelUp || panel.shown
                // the sheet while it's out, for the blur region (whose own panel property
                // would shadow the id)
                readonly property Item sheetFrost: panel.shown ? panel.sheetBox : null
                // the cards are out: on, or the panel is up to place them
                readonly property bool widgetsOn: Prefs.widgetsEnabled || deck.panelLive
                // put away a moment ago: the board stays up while the cards go
                property bool stowing: false
                readonly property int stowStep: Math.round(30 * Theme.motionScale)
                readonly property int wakeStep: Math.round(55 * Theme.motionScale)
                // a workspace switch is frequent, so its cards trade places quicker than a wake
                readonly property int swapStep: Math.round(18 * Theme.motionScale)
                readonly property var hyprMonitor: Hyprland.monitorFor(layer.screen)
                readonly property string openWorkspace: deck.hyprMonitor && deck.hyprMonitor.activeWorkspace ? deck.hyprMonitor.activeWorkspace.name : ""
                // the regular workspace under any special one, so opening the
                // scratchpad leaves the cards behind it as they were
                property string workspaceName: ""

                function readWorkspace() {
                    if (deck.openWorkspace !== "" && !deck.openWorkspace.startsWith("special:"))
                        deck.workspaceName = deck.openWorkspace;

                }

                onOpenWorkspaceChanged: deck.readWorkspace()

                // the order the cards go and come back in: down the screen, then across
                function orderOf(f) {
                    var n = 0;
                    for (var i = 0; i < rep.count; i++) {
                        var o = rep.itemAt(i);
                        if (o && o !== f && o.onThisScreen && (o.y < f.y - 1 || (Math.abs(o.y - f.y) <= 1 && o.x < f.x)))
                            n++;

                    }
                    return n;
                }

                onWidgetsOnChanged: {
                    if (deck.widgetsOn) {
                        stowEnd.stop();
                        deck.stowing = false;
                    } else {
                        stowEnd.interval = rep.count * deck.stowStep + Theme.durMedium + 80;
                        deck.stowing = true;
                        stowEnd.restart();
                    }
                }
                readonly property int frameCount: rep.count
                readonly property bool editing: Widgets.editUid !== "" && deck.editFrame !== null
                // a click only arms the keys once something you can type into is placed
                readonly property bool wantsKeyboard: {
                    for (var i = 0; i < Widgets.model.count; i++) {
                        var e = Widgets.model.get(i);
                        if (!e.closing && (e.wtype === "notes" || e.wtype === "todo" || e.wtype === "github"))
                            return true;

                    }
                    return false;
                }
                readonly property bool grabbing: Widgets.dragUid !== "" || Widgets.menuUid !== "" || deck.editing
                readonly property Item menuFrame: {
                    var _ = deck.rev;
                    for (var i = 0; i < rep.count; i++) {
                        var f = rep.itemAt(i);
                        if (f && f.uid === Widgets.menuUid && f.visible)
                            return f;

                    }
                    return null;
                }
                readonly property Item editFrame: {
                    var _ = deck.rev;
                    for (var i = 0; i < rep.count; i++) {
                        var f = rep.itemAt(i);
                        if (f && f.uid === Widgets.editUid && f.visible)
                            return f;

                    }
                    return null;
                }

                function frameAt(i) {
                    var _ = deck.rev;
                    return (i >= 0 && i < rep.count) ? rep.itemAt(i) : null;
                }

                function frameFor(uid) {
                    for (var i = 0; i < rep.count; i++) {
                        var f = rep.itemAt(i);
                        if (f && f.uid === uid)
                            return f;

                    }
                    return null;
                }

                // the topmost card under a board point, for the menu overlay: it
                // covers the screen while it is up, so the cards never see the press
                function frameUnder(px, py) {
                    var best = null;
                    for (var i = 0; i < rep.count; i++) {
                        var f = rep.itemAt(i);
                        if (!f || !f.visible || f.closing)
                            continue;

                        if (px < f.x || px > f.x + f.width || py < f.y || py > f.y + f.height)
                            continue;

                        if (best === null || f.z >= best.z)
                            best = f;

                    }
                    return best;
                }

                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: {
                    var busy = Widgets.editUid !== "" || Widgets.menuUid !== "" || Object.keys(Widgets.selection).length > 0;
                    Widgets.editUid = "";
                    Widgets.menuUid = "";
                    Widgets.clearSelection();
                    if (!busy && deck.panelUp)
                        Widgets.closePanel();

                }
                onWidthChanged: deck.report()
                onHeightChanged: deck.report()
                Component.onCompleted: {
                    deck.report();
                    deck.readWorkspace();
                }

                function report() {
                    if (deck.isPrimary && deck.width > 0) {
                        Widgets.canvasW = deck.width;
                        Widgets.canvasH = deck.height;
                    }
                }

                // the dim behind the cards while the widget panel is open, and the way out of it
                Rectangle {
                    anchors.fill: parent
                    color: Theme.alpha(Theme.cScrim, Theme.blurAmount > 0 ? 0.3 : 0.5)
                    opacity: panel.reveal
                    visible: opacity > 0.01

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        enabled: deck.panelUp
                        onWheel: (event) => {
                            return event.accepted = true;
                        }
                    }

                }

                // click-through everywhere except the cards, so this only fires for the
                // open menu, a note being typed in, or the widget panel
                MouseArea {
                    anchors.fill: parent
                    enabled: deck.grabbing || deck.panelUp
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPressed: {
                        var busy = Widgets.menuUid !== "" || Widgets.editUid !== "";
                        Widgets.menuUid = "";
                        Widgets.editUid = "";
                        if (!busy && deck.panelUp) {
                            Widgets.clearSelection();
                            Widgets.closePanel();
                        }

                    }
                }

                // the cards stack among themselves, under the guides and the panel.
                // they share the sheet's surface, so the compositor can't frost them
                // behind it: under a see-through sheet they're cut away instead,
                // leaving the frosted desktop
                Item {
                    id: cards

                    anchors.fill: parent
                    layer.enabled: Theme.blurAmount > 0 && panel.shown

                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskInverted: true
                        maskSource: sheetCut
                        // past the defaults the cut's rounded corners come out aliased
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1
                    }

                    Repeater {
                        id: rep

                        model: Widgets.model
                        onItemAdded: deck.rev++
                        onItemRemoved: deck.rev++

                        WidgetFrame {
                            board: deck
                        }

                    }

                }

                Rectangle {
                    width: 1
                    height: deck.height
                    x: deck.dragFrame ? deck.dragFrame.guideX : -1
                    color: Theme.accent
                    opacity: (deck.dragFrame && deck.dragFrame.guideX >= 0) ? 0.65 : 0
                    visible: opacity > 0.01
                    z: 900

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.durQuick
                        }

                    }

                }

                Rectangle {
                    height: 1
                    width: deck.width
                    y: deck.dragFrame ? deck.dragFrame.guideY : -1
                    color: Theme.accent
                    opacity: (deck.dragFrame && deck.dragFrame.guideY >= 0) ? 0.65 : 0
                    visible: opacity > 0.01
                    z: 900

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.durQuick
                        }

                    }

                }

                // the sheet's shape, for the cards' mask
                Item {
                    id: sheetCut

                    anchors.fill: parent
                    visible: false
                    layer.enabled: cards.layer.enabled

                    Rectangle {
                        x: panel.sheetBox.x
                        y: panel.sheetBox.y
                        width: panel.sheetBox.width
                        height: panel.sheetBox.height
                        radius: panel.sheetBox.cornerRadius
                        color: "black"
                    }

                }

                // sees every click on the cards, on top of them, and lets it through:
                // armed once it is over, so the grab can never cut off a drag
                Item {
                    anchors.fill: parent
                    z: 950

                    PointHandler {
                        onActiveChanged: {
                            if (!active && deck.wantsKeyboard && !deck.panelUp)
                                layer.arm();

                        }
                    }

                }

                WidgetPanel {
                    id: panel

                    anchors.fill: parent
                    z: 1000
                    board: deck
                }

            }

            mask: Region {
                x: 0
                y: 0
                width: (deck.grabbing || deck.panelUp) ? layer.width : 0
                height: (deck.grabbing || deck.panelUp) ? layer.height : 0

            WidgetRegion {
                frame: deck.frameAt(0)
            }

            WidgetRegion {
                frame: deck.frameAt(1)
            }

            WidgetRegion {
                frame: deck.frameAt(2)
            }

            WidgetRegion {
                frame: deck.frameAt(3)
            }

            WidgetRegion {
                frame: deck.frameAt(4)
            }

            WidgetRegion {
                frame: deck.frameAt(5)
            }

            WidgetRegion {
                frame: deck.frameAt(6)
            }

            WidgetRegion {
                frame: deck.frameAt(7)
            }

            WidgetRegion {
                frame: deck.frameAt(8)
            }

            WidgetRegion {
                frame: deck.frameAt(9)
            }

            WidgetRegion {
                frame: deck.frameAt(10)
            }

            WidgetRegion {
                frame: deck.frameAt(11)
            }

            WidgetRegion {
                frame: deck.frameAt(12)
            }

            WidgetRegion {
                frame: deck.frameAt(13)
            }

            WidgetRegion {
                frame: deck.frameAt(14)
            }

            WidgetRegion {
                frame: deck.frameAt(15)
            }

            WidgetRegion {
                frame: deck.frameAt(16)
            }

            WidgetRegion {
                frame: deck.frameAt(17)
            }

            WidgetRegion {
                frame: deck.frameAt(18)
            }

            WidgetRegion {
                frame: deck.frameAt(19)
            }

            }

            // the cards, and the open panel's sheet; the desktop around it stays clear
            BackgroundEffect.blurRegion: Theme.blurAmount > 0 ? widgetBlur : null

            // clipped to the surface: hyprland frosts the whole layer for a region
            // wholly outside it, which is where the sheet slides to
            Region {
                id: widgetBlur

                intersection: Intersection.Intersect

            WidgetRegion {
                blur: true
                part: "sheet"
                panel: deck.sheetFrost
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(0)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(1)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(2)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(3)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(4)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(5)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(6)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(7)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(8)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(9)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(10)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(11)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(12)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(13)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(14)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(15)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(16)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(17)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(18)
            }

            WidgetRegion {
                blur: true
                frame: deck.frameAt(19)
            }

            }

        }

        // an options panel on the widget layer would sit under every window, so it
        // gets an overlay of its own that only exists while the panel is up
        PanelWindow {
            id: menuLayer

            // the frame the panel belongs to, held past the close so the fade-out
            // keeps its geometry and its contents
            property Item held: null

            readonly property Item target: deck.menuFrame

            screen: unit.modelData
            // up the moment the menu opens, so the fade-in plays inside a mapped
            // surface, and stays up until the fade-out finishes
            visible: menuLayer.target !== null || menu.visible
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: menuLayer.target !== null ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            onTargetChanged: if (menuLayer.target)
                menuLayer.held = menuLayer.target
            onVisibleChanged: if (!menuLayer.visible)
                menuLayer.held = null

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Item {
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: Widgets.menuUid = ""

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPressed: (mouse) => {
                        var f = mouse.button === Qt.RightButton ? deck.frameUnder(mouse.x, mouse.y) : null;
                        var was = Widgets.menuUid;
                        Widgets.menuUid = "";
                        // a right press on another card carries the panel over to it,
                        // the way it did when the panel still sat on the widget layer
                        if (f && f.uid !== was)
                            f.toggleMenu(mouse.x - f.x, mouse.y - f.y);

                    }
                }

                WidgetMenu {
                    id: menu

                    frame: menuLayer.held
                    fieldW: menuLayer.width
                    fieldH: menuLayer.height
                }

            }

            // no input once the panel starts closing, so the fade-out is never a
            // dead region over the screen
            mask: Region {
                width: menuLayer.target ? menuLayer.width : 0
                height: menuLayer.target ? menuLayer.height : 0
            }

            BackgroundEffect.blurRegion: Theme.blurAmount > 0 && menu.blurReady ? menuBlur : null

            Region {
                id: menuBlur

                WidgetRegion {
                    blur: true
                    part: "menu"
                    panel: menu
                }

            }

        }

    }

}
