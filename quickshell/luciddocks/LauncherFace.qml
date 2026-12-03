import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.lucidui

// the launcher's face, on the m3 search anatomy: a head that carries the mark
// and the modes, the results under it, and a 56dp search bar at whichever end
// the settings put it
Item {
    id: face

    // "apps" | "commands" | "web" | "run" | "emoji" | "theme" | "wallpaper" | "live" | "clipboard"
    property string mode: "apps"
    property var model: null
    property var wallpaperModel: null
    // Settings -> Theme picks the style; unknown names fall back to the strip
    readonly property var pickerFiles: ({
        "strip": "WallpaperStrip.qml",
        "pills": "WallpaperPills.qml",
        "tiles": "WallpaperTiles.qml",
        "bento": "WallpaperBento.qml"
    })
    property int pickerIndex: -1
    readonly property bool pickerGrid: face.pickerStyle === "tiles"
    readonly property bool pickerUpDown: Prefs.wallpaperPickerKeys === "updown"
    property bool pickerSettling: false
    // set by hand, never bound: see the Connections on Prefs below for why
    property string pickerStyle: "strip"
    readonly property var wallStrip: pickerLoader.item
    property string appliedWallpaper: ""
    property string selectedOutput: ""
    property var outputWallpapers: ({})
    readonly property bool hasPerDisplayOverrides: Object.keys(face.outputWallpapers).length > 0
    readonly property string activeDisplayWallpaper: face.selectedOutput === "" ? (face.hasPerDisplayOverrides ? "" : face.appliedWallpaper) : (face.outputWallpapers[face.selectedOutput] || face.appliedWallpaper)

    function centerOnActiveDisplay() {
        if (!face.wallpaperModel || !pickerLoader.item)
            return;
        var want = face.selectedOutput === "" ? face.appliedWallpaper : (face.outputWallpapers[face.selectedOutput] || face.appliedWallpaper);
        for (var i = 0; i < face.wallpaperModel.count; i++) {
            if (face.wallpaperModel.get(i).path === want) {
                face.pickerSettling = true;
                face.setWallpaperIndex(i);
                pickerSettle.restart();
                break;
            }
        }
    }

    onSelectedOutputChanged: Qt.callLater(face.centerOnActiveDisplay)
    onPickerModeChanged: {
        if (face.pickerMode)
            Qt.callLater(face.centerOnActiveDisplay);
    }

    function parseOutputRules(text) {
        var map = {};
        var lines = (text || "").split("\n");
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim();
            if (line === "" || line.startsWith("#"))
                continue;
            var m = line.match(/^(\S+)\s+(.+)$/);
            if (m)
                map[m[1]] = m[2].trim();
        }
        face.outputWallpapers = map;
    }

    function applyAllDisplays(path, isChosen) {
        if (path === "")
            return;
        if (Object.keys(face.outputWallpapers).length > 0) {
            face.outputWallpapers = ({});
            var home = Quickshell.env("HOME");
            var confPath = home + "/.config/lucid/wallpaper-outputs.conf";
            var header = "# Per-output wallpaper rules, read by set-wallpaper.sh every time the wallpaper\n# changes. One rule a line:\n#   <output>  <extra arguments for `awww img` / `swww img`>\n\n";
            var b64 = Qt.btoa(header);
            var cmd = "mkdir -p \"" + home + "/.config/lucid\" && printf '%s' '" + b64 + "' | base64 -d > \"" + confPath + "\" && \"" + home + "/.config/hypr/scripts/wallpaper/set-wallpaper.sh\" \"" + path + "\"";
            Quickshell.execDetached(["sh", "-c", cmd]);
            return;
        }
        if (isChosen)
            face.wallpaperChosen(path);
        else
            face.wallpaperPreviewed(path);
    }

    function setOutputWallpaper(output, path) {
        if (output === "")
            return;
        if (path === "" && (face.outputWallpapers[output] || "") === "")
            return;
        if (path !== "" && face.outputWallpapers[output] === path)
            return;

        var next = Object.assign({}, face.outputWallpapers);
        if (path === "")
            delete next[output];
        else
            next[output] = path;
        face.outputWallpapers = next;

        var lines = [
            "# Per-output wallpaper rules, read by set-wallpaper.sh every time the wallpaper",
            "# changes. One rule a line:",
            "#   <output>  <extra arguments for `awww img` / `swww img`>",
            ""
        ];
        var keys = Object.keys(next).sort();
        for (var i = 0; i < keys.length; i++) {
            lines.push(keys[i] + "  " + next[keys[i]]);
        }
        var content = lines.join("\n") + "\n";
        var home = Quickshell.env("HOME");
        var confPath = home + "/.config/lucid/wallpaper-outputs.conf";
        var b64 = Qt.btoa(content);
        var mainWall = face.appliedWallpaper !== "" ? face.appliedWallpaper : path;
        var cmd = "mkdir -p \"" + home + "/.config/lucid\" && printf '%s' '" + b64 + "' | base64 -d > \"" + confPath + "\"";
        if (mainWall !== "")
            cmd += " && \"" + home + "/.config/hypr/scripts/wallpaper/set-wallpaper.sh\" \"" + mainWall + "\"";
        Quickshell.execDetached(["sh", "-c", cmd]);
    }

    FileView {
        id: outputRulesFile
        path: Quickshell.env("HOME") + "/.config/lucid/wallpaper-outputs.conf"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: face.parseOutputRules(outputRulesFile.text())
    }
    property int wallHeroW: Theme.dp(340)
    property int wallHeroH: Theme.dp(211)
    property int wallMidW: Theme.dp(238)
    property int wallMidH: Theme.dp(148)
    property int wallSmallW: Theme.dp(150)
    property int wallSmallH: Theme.dp(93)
    property int wallTinyW: Theme.dp(100)
    property int wallTinyH: Theme.dp(62)
    property int wallCardGap: Theme.dp(10)
    property alias searchText: searchInput.text
    property string highlightQuery: ""
    // how many rows can actually be picked, set by the dock as it builds them
    property int resultCount: 0
    readonly property string placeholder: ({
        "clipboard": I18n.tr("Search clipboard history"),
        "web": I18n.tr("Search the web"),
        "run": I18n.tr("Type a command line"),
        "emoji": I18n.tr("Find an emoji"),
        "commands": I18n.tr("Search commands"),
        "theme": I18n.tr("Search themes"),
        "wallpaper": I18n.tr("Search wallpapers"),
        "live": I18n.tr("Search live wallpapers")
    })[face.displayMode] || I18n.tr("Search apps and settings")
    readonly property string modeIcon: ({
        "commands": "keyboard_command_key",
        "clipboard": "content_paste",
        "wallpaper": "wallpaper",
        "live": "movie",
        "theme": "palette",
        "web": "travel_explore",
        "run": "terminal_2",
        "emoji": "mood"
    })[face.displayMode] || "search"
    // the head's trailing readout: what the panel is holding right now
    readonly property string countLabel: {
        if (face.pickerMode || face.resultCount === 0)
            return "";

        if (face.displayMode === "apps" && face.highlightQuery === "")
            return face.resultCount + (face.resultCount === 1 ? I18n.tr(" app") : I18n.tr(" apps"));

        return face.resultCount + (face.resultCount === 1 ? I18n.tr(" result") : I18n.tr(" results"));
    }
    property real targetWidth: width
    property real targetHeight: height
    // m3 metrics, shared with the dock's geometry through Prefs
    readonly property real cs: Prefs.launcherScale
    readonly property int searchHeight: Prefs.launcherSearchH
    readonly property int headHeight: Prefs.launcherHeadH
    readonly property bool headOn: Prefs.launcherModeBar
    readonly property bool searchTop: Prefs.launcherSearchTop
    readonly property int chromeHeight: Prefs.launcherChromeH
    readonly property int headBlock: face.headOn ? face.headHeight + Prefs.launcherHeadGap : 0
    // the launcher's modes, reachable by prefix, by pill or by Ctrl and a digit
    readonly property var modes: [{
        "key": "apps",
        "label": I18n.tr("Apps"),
        "icon": "apps"
    }, {
        "key": "commands",
        "label": I18n.tr("Commands"),
        "icon": "keyboard_command_key"
    }, {
        "key": "clipboard",
        "label": I18n.tr("Clipboard"),
        "icon": "content_paste"
    }, {
        "key": "wallpaper",
        "label": I18n.tr("Wallpapers"),
        "icon": "wallpaper"
    }, {
        "key": "theme",
        "label": I18n.tr("Themes"),
        "icon": "palette"
    }, {
        "key": "power",
        "label": I18n.tr("Power"),
        "icon": "power_settings_new",
        "leaves": true
    }]
    readonly property real stableContentHeight: Math.max(0, face.targetHeight - face.chromeHeight)
    // what the empty state needs, so the dock never sizes the panel under it
    readonly property real emptyHeight: resultList.emptyExtent
    property string displayMode: "apps"
    // the Pictures / Live switch beside the picker, as wide as the dock makes room for
    property int kindRailWidth: 0
    // pictures and videos share the picker, a tab each
    readonly property bool pickerMode: face.displayMode === "wallpaper" || face.displayMode === "live"
    readonly property bool listVisible: !face.pickerMode
    // clipboard: the first Ctrl+Shift+Del arms clearing everything, a second within 3 s does it
    property bool clearArmed: false
    // bumped whenever the dock rewrites the results, so the preview re-reads the selected row
    property int resultsRevision: 0
    readonly property string clipEntryId: {
        face.resultsRevision;
        const r = face.displayMode === "clipboard" ? resultList.rowAt(resultList.currentIndex) : null;
        return r && r.selectable && r.kind === "clip" ? r.payload : "";
    }
    property bool justOpened: false
    // a new mode is on its way in: the old one's rows stay on show until they
    // have faded out, and the dock rebuilds for the new one on swapped()
    property bool holding: false
    // the power buttons at the end of the search field, while nothing is typed
    property bool showPowerChips: false
    property var powerButtons: []
    // the one waiting on a second press
    property string armedPower: ""

    signal powerChipTapped(string id)

    signal activated(int index)
    signal closeRequested()
    // "wallpaper" or "live", from the switch beside the picker
    signal pickerKindRequested(string kind)
    signal wallpaperChosen(string path)
    signal wallpaperPreviewed(string path)
    signal backRequested()
    signal modeRequested(string mode)
    signal deleteRequested(int index)
    signal hideRequested(int index)
    signal clearRequested()
    // the old mode is out of sight: the dock fills in the new one's rows now
    signal swapped()

    Component.onCompleted: face.pickerStyle = Prefs.wallpaperPickerStyle

    function setWallpaperIndex(i) {
        face.pickerIndex = i;
        if (wallStrip)
            wallStrip.setIndexImmediate(i);
    }

    // a picker that was just swapped in (the style changed) starts where the last one was
    function restorePickerIndex() {
        if (wallStrip && face.pickerIndex >= 0)
            wallStrip.setIndexImmediate(face.pickerIndex);
    }

    function resetSelection() {
        resultList.resetSelection();
    }

    function resultsChanged() {
        resultList.ensureSelectable();
        face.resultsRevision++;
    }

    function armOrClear() {
        if (face.clearArmed) {
            face.clearArmed = false;
            disarmTimer.stop();
            face.clearRequested();
        } else {
            face.clearArmed = true;
            disarmTimer.restart();
        }
    }

    function syncDisplayMode() {
        face.displayMode = face.mode;
        face.clearArmed = false;
        face.resetSelection();
    }

    // whether the rows for `next` wait for the fade. the dock asks as the query
    // changes and so does onModeChanged, in whichever order they run; the first
    // starts the fade, and a second asking while it fades out changes nothing
    function holdFor(next) {
        if (face.holding)
            return true;

        if (next === face.displayMode || !face.visible || face.justOpened)
            return false;

        face.holding = true;
        modeSettle.stop();
        modeIn.stop();
        modeFade.restart();
        return true;
    }

    // the swap itself, out of sight: the rows trade at once and the pill lands
    function swapNow() {
        face.holding = false;
        resultList.swapping = true;
        face.syncDisplayMode();
        face.swapped();
    }

    function requestModeTransition() {
        if (!face.holdFor(face.mode))
            face.syncDisplayMode();

    }

    // Tab walks the mode set, so every mode is one key away from the keyboard too.
    // the entries that leave the launcher for a panel of their own are skipped
    function cycleMode(delta) {
        var stops = face.modes.filter((m) => {
            return m.leaves !== true;
        });
        // the mode asked for, not the one on show: a second Tab inside the
        // fade walks on rather than asking for the same mode again
        var from = face.mode === "live" ? "wallpaper" : face.mode;
        var at = -1;
        for (var i = 0; i < stops.length; i++) {
            if (stops[i].key === from)
                at = i;

        }
        if (at === -1)
            at = 0;

        var next = stops[(at + delta + stops.length) % stops.length];
        face.modeRequested(next.key);
    }

    function submit() {
        if (face.pickerMode) {
            if (wallStrip)
                wallStrip.activateCurrent();

        } else
            resultList.activateCurrent();
    }

    onModeChanged: face.requestModeTransition()
    onVisibleChanged: {
        if (!face.visible) {
            // put away mid-fade: finish the swap, so the next open starts whole
            if (modeFade.running || modeSettle.running || modeIn.running || face.holding) {
                modeFade.stop();
                modeSettle.stop();
                modeIn.stop();
                if (face.holding)
                    face.swapNow();

                resultList.swapping = false;
                contentArea.opacity = 1;
                contentArea.scale = 1;
            }
            return ;
        }

        face.justOpened = true;
        face.syncDisplayMode();
        searchInput.forceActiveFocus();
        face.justOpened = false;
        headBand.playEntrance();
    }

    Timer {
        id: disarmTimer

        interval: 3000
        onTriggered: face.clearArmed = false
    }

    // m3 fade through: the old mode leaves on the accelerating curve, the new
    // one grows back in rather than cross-fading over it. the old rows stay
    // put while they leave (see holdFor); swapping them under the fade showed
    // the new ones, took them away and brought them back
    SequentialAnimation {
        id: modeFade

        NumberAnimation {
            target: contentArea
            property: "opacity"
            to: 0
            duration: Theme.ms(90)
            easing.type: Easing.Bezier
            easing.bezierCurve: Theme.easeEmphasizedAccel
        }

        ScriptAction {
            script: {
                contentArea.scale = 0.94;
                face.swapNow();
                modeSettle.restart();
            }
        }

    }

    // the new rows are built on the frame after the swap, and that frame runs
    // long (60-80 ms for a full list). started with the swap, the way in had
    // its first frame land halfway up; started a frame later, it starts at 0
    FrameAnimation {
        id: modeSettle

        onTriggered: {
            modeSettle.stop();
            modeIn.restart();
        }
    }

    // on the effects curve: the emphasized one put the rows at half strength
    // in the first frame, which read as a pop rather than a fade
    SequentialAnimation {
        id: modeIn

        ParallelAnimation {
            NumberAnimation {
                target: contentArea
                property: "opacity"
                to: 1
                duration: Theme.ms(210)
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.curveEffects
            }

            NumberAnimation {
                target: contentArea
                property: "scale"
                to: 1
                duration: Theme.ms(210)
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.curveEffects
            }

        }

        ScriptAction {
            script: resultList.swapping = false
        }

    }

    LauncherHead {
        id: headBand

        x: 0
        y: 0
        width: face.width
        height: face.headHeight
        visible: face.headOn
        modes: face.modes
        // the Live tab is the wallpaper picker too. it follows the mode asked
        // for, so it moves with the key or the tap while the rows fade through
        current: face.mode === "live" ? "wallpaper" : face.mode
        countLabel: face.countLabel
        onChosen: (key) => {
            face.modeRequested(key);
            searchInput.forceActiveFocus();
        }
        onHomeRequested: {
            face.modeRequested("apps");
            searchInput.forceActiveFocus();
        }
    }

    Rectangle {
        x: 0
        y: face.headHeight + Math.round(Prefs.launcherHeadGap / 2)
        width: face.width
        height: 1
        color: Theme.divider
        visible: face.headOn && !face.searchTop
        opacity: resultList.scrolled && resultList.visible ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durFastEffects
            }

        }

    }

    Item {
        id: contentArea

        // explicit y, not a conditional anchor: an anchor once set never lets go
        x: 0
        y: face.headBlock + (face.searchTop ? face.searchHeight + Prefs.launcherContentGap : 0)
        width: face.width
        height: face.stableContentHeight
        transformOrigin: Item.Center
        clip: true

        LauncherList {
            id: resultList

            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            // the clipboard shares the width with its preview
            width: face.displayMode === "clipboard" ? Math.round(parent.width * 0.54) : parent.width
            visible: face.listVisible
            model: face.model
            query: face.highlightQuery
            stableHeight: face.stableContentHeight
            emptyLabel: {
                if (face.displayMode === "commands")
                    return I18n.tr("No commands found");

                if (face.displayMode === "theme")
                    return I18n.tr("No themes found");

                if (face.displayMode === "emoji")
                    return I18n.tr("No emoji match");

                if (face.displayMode === "clipboard")
                    return Clip.available ? I18n.tr("Nothing copied yet") : I18n.tr("Clipboard history is off");

                return I18n.tr("Nothing matches that");
            }
            emptyHint: {
                if (face.displayMode === "clipboard")
                    return Clip.available ? I18n.tr("Anything you copy from here on shows up in this list.") : I18n.tr("Install cliphist and what you copy is kept for you.");

                if (face.displayMode === "apps")
                    return I18n.tr("Try a shorter word, or start with one of these:");

                return "";
            }
            // the prefixes, offered where an empty result is the moment they help
            showPrefixes: face.displayMode === "apps"
            onPrefixChosen: (p) => {
                searchInput.text = p;
                searchInput.forceActiveFocus();
            }
            onActivated: (index) => {
                return face.activated(index);
            }
            onDeleteRequested: (index) => {
                return face.deleteRequested(index);
            }
            onHideRequested: (index) => {
                return face.hideRequested(index);
            }
        }

        ClipPreview {
            anchors.left: resultList.right
            anchors.leftMargin: Theme.dp(12)
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            visible: face.displayMode === "clipboard"
            entryId: face.clipEntryId
            clearArmed: face.clearArmed
        }

        // Pictures and Live, tall enough to be seen as the two halves of the picker
        Column {
            id: kindRail

            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Math.max(0, face.kindRailWidth - Theme.dp(12))
            spacing: Theme.dp(8)
            visible: face.pickerMode && face.kindRailWidth > 0

            Repeater {
                model: [{
                    "key": "wallpaper",
                    "label": I18n.tr("Pictures"),
                    "icon": "wallpaper"
                }, {
                    "key": "live",
                    "label": I18n.tr("Live"),
                    "icon": "movie"
                }]

                Item {
                    id: kind

                    required property var modelData
                    // the tab asked for lights at once, as the head does; leaving the
                    // picker, the one on show stays lit while it fades out
                    readonly property string asked: face.mode === "wallpaper" || face.mode === "live" ? face.mode : face.displayMode
                    readonly property bool on: kind.asked === kind.modelData.key
                    readonly property color content: kind.on ? Theme.fgAccent : Theme.subtext

                    width: kindRail.width
                    height: (kindRail.height - kindRail.spacing) / 2

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.shapeXl
                        color: Theme.withBlur(Theme.surfaceHigh)

                        // the accent fades over the tile: a colour animation from it to
                        // the translucent tile passed through a muddy, darker middle
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.shapeXl
                            color: Theme.accent
                            opacity: kind.on ? 1 : 0

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.durDefaultEffects
                                }

                            }

                        }

                        StateLayer {
                            radius: Theme.shapeXl
                            tint: kind.content
                            onClicked: {
                                face.pickerKindRequested(kind.modelData.key);
                                searchInput.forceActiveFocus();
                            }
                        }

                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: Theme.dp(6)

                        Icon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: kind.modelData.icon
                            size: Theme.dp(26)
                            fill: kind.on ? 1 : 0
                            color: kind.content
                        }

                        LText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            role: "labelLarge"
                            text: kind.modelData.label
                            color: kind.content
                        }

                    }

                }

            }

        }

        Loader {
            id: pickerLoader

            anchors.fill: parent
            anchors.leftMargin: kindRail.visible ? face.kindRailWidth : 0
            visible: face.pickerMode
            source: face.pickerFiles[face.pickerStyle] || face.pickerFiles.strip
            onLoaded: pickerRestore.restart()
        }

        // A style change is taken in this order on purpose: the old picker reports
        // index 0 as it is torn down, and the new one does the same while its model
        // arrives, neither of which is the user moving. So the index is read first,
        // moves in the middle are ignored, and the new picker is put back where it was.
        Connections {
            function onWallpaperPickerStyleChanged() {
                if (wallStrip)
                    face.pickerIndex = wallStrip.currentIndex;

                face.pickerSettling = true;
                face.pickerStyle = Prefs.wallpaperPickerStyle;
                pickerRestore.restart();
            }

            target: Prefs
        }

        Timer {
            id: pickerRestore

            interval: 60
            onTriggered: {
                face.restorePickerIndex();
                pickerSettle.restart();
            }
        }

        Timer {
            id: pickerSettle

            interval: 300
            onTriggered: face.pickerSettling = false
        }

        // the picker styles share one interface; these hand it the panel's numbers
        Binding { target: pickerLoader.item; property: "model"; value: face.wallpaperModel; when: pickerLoader.item !== null }
        Binding { target: pickerLoader.item; property: "heroW"; value: face.wallHeroW; when: pickerLoader.item !== null }
        Binding { target: pickerLoader.item; property: "heroH"; value: face.wallHeroH; when: pickerLoader.item !== null }
        Binding { target: pickerLoader.item; property: "midW"; value: face.wallMidW; when: pickerLoader.item !== null }
        Binding { target: pickerLoader.item; property: "midH"; value: face.wallMidH; when: pickerLoader.item !== null }
        Binding { target: pickerLoader.item; property: "smallW"; value: face.wallSmallW; when: pickerLoader.item !== null }
        Binding { target: pickerLoader.item; property: "smallH"; value: face.wallSmallH; when: pickerLoader.item !== null }
        Binding { target: pickerLoader.item; property: "tinyW"; value: face.wallTinyW; when: pickerLoader.item !== null }
        Binding { target: pickerLoader.item; property: "tinyH"; value: face.wallTinyH; when: pickerLoader.item !== null }
        Binding { target: pickerLoader.item; property: "itemGap"; value: face.wallCardGap; when: pickerLoader.item !== null }
        Binding { target: pickerLoader.item; property: "appliedPath"; value: face.activeDisplayWallpaper; when: pickerLoader.item !== null }
        Binding { target: pickerLoader.item; property: "live"; value: face.displayMode === "live"; when: pickerLoader.item !== null }
        Binding { target: pickerLoader.item; property: "stableHeight"; value: face.stableContentHeight; when: pickerLoader.item !== null }

        Connections {
            function onChosen(path) {
                face.wallpaperChosen(path);
            }

            function onPreviewed(path) {
                face.wallpaperPreviewed(path);
            }

            function onCurrentIndexChanged() {
                if (pickerLoader.item && !face.pickerSettling)
                    face.pickerIndex = pickerLoader.item.currentIndex;
            }

            target: pickerLoader.item
            ignoreUnknownSignals: true
        }

    }

    // m3 search bar: 56dp tall, fully rounded, on surface container high
    Row {
        id: displayTargetBar
        visible: face.pickerMode && Quickshell.screens.length > 1
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: Theme.dp(8)
        anchors.rightMargin: Theme.dp(12)
        spacing: Theme.dp(6)
        z: 10

        Repeater {
            model: {
                var opts = [{
                    "key": "",
                    "label": I18n.tr("All")
                }];
                for (var i = 0; i < Quickshell.screens.length; i++) {
                    var name = Quickshell.screens[i].name;
                    opts.push({
                        "key": name,
                        "label": name
                    });
                }
                return opts;
            }

            Rectangle {
                required property var modelData
                readonly property bool active: face.selectedOutput === modelData.key

                height: Theme.dp(28)
                width: optLabel.implicitWidth + Theme.dp(20)
                radius: Theme.pill(height)
                color: active ? Theme.primary : Theme.surfaceHigh

                Text {
                    id: optLabel
                    anchors.centerIn: parent
                    text: modelData.label
                    color: active ? Theme.onPrimary : Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontCaption
                    font.variableAxes: Theme.axes(Theme.fontCaption, active ? 600 : 450, 0)
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: face.selectedOutput = modelData.key
                }
            }
        }

        Rectangle {
            visible: face.selectedOutput !== "" && (face.outputWallpapers[face.selectedOutput] || "") !== ""
            height: Theme.dp(28)
            width: resetLabel.implicitWidth + Theme.dp(18)
            radius: Theme.pill(height)
            color: Theme.surfaceHighest

            Text {
                id: resetLabel
                anchors.centerIn: parent
                text: I18n.tr("Reset")
                color: Theme.text
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontCaption
                font.variableAxes: Theme.axes(Theme.fontCaption, 500, 0)
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: face.setOutputWallpaper(face.selectedOutput, "")
            }
        }
    }

    Rectangle {
        id: searchBar

        readonly property bool typing: searchInput.text !== ""

        x: 0
        y: face.searchTop ? face.headBlock : face.height - face.searchHeight
        width: face.width
        height: face.searchHeight
        radius: Theme.pill(height)
        color: searchBar.typing ? Theme.withBlur(Theme.surfaceHighest) : Theme.withBlur(Theme.surfaceHigh)

        Behavior on color {
            enabled: !Theme.paletteSwap

            ColorAnimation {
                duration: Theme.durDefaultEffects
            }

        }

        Item {
            id: leadingButton

            readonly property bool isBack: face.mode !== "apps"

            width: Math.round(40 * face.cs)
            height: Math.round(40 * face.cs)
            x: Theme.dp(8)
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                anchors.fill: parent
                radius: Theme.pill(width)
                color: Theme.text
                opacity: leadingButton.isBack ? (leadTap.pressed ? Theme.statePressed : (leadHover.hovered ? Theme.stateHover : 0)) : 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.durQuick
                    }

                }

            }

            Icon {
                anchors.centerIn: parent
                name: leadingButton.isBack ? "arrow_back" : face.modeIcon
                size: Math.round(24 * face.cs)
                color: Theme.primary
            }

            HoverHandler {
                id: leadHover

                enabled: leadingButton.isBack
            }

            TapHandler {
                id: leadTap

                enabled: leadingButton.isBack
                onTapped: face.backRequested()
            }

        }

        TextInput {
            id: searchInput

            // m3 InputTextFont: body large, on surface
            readonly property int typeSize: Math.round(Theme.typeSize("bodyLarge") * face.cs)

            anchors.left: leadingButton.right
            anchors.leftMargin: Theme.dp(8)
            anchors.right: powerChips.visible ? powerChips.left : clearButton.left
            anchors.rightMargin: Theme.dp(8)
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.text
            font.family: Theme.fontFamily
            font.pixelSize: searchInput.typeSize
            font.variableAxes: Theme.axes(searchInput.typeSize, Theme.typeWeight("bodyLarge"), 0)
            clip: true
            focus: true
            selectByMouse: true
            selectionColor: Theme.alpha(Theme.accent, 0.35)
            selectedTextColor: Theme.text
            // the picker takes one pair of arrows (Settings -> Theme -> Arrow keys)
            // and the search field keeps the other; Tiles is a grid and takes all four
            Keys.onUpPressed: {
                if (face.listVisible)
                    resultList.step(-1);
                else if (face.pickerMode && wallStrip && face.pickerGrid)
                    wallStrip.stepVertical(-1);
                else if (face.pickerMode && wallStrip && face.pickerUpDown)
                    wallStrip.step(-1);

            }
            Keys.onDownPressed: {
                if (face.listVisible)
                    resultList.step(1);
                else if (face.pickerMode && wallStrip && face.pickerGrid)
                    wallStrip.stepVertical(1);
                else if (face.pickerMode && wallStrip && face.pickerUpDown)
                    wallStrip.step(1);

            }
            Keys.onLeftPressed: (event) => {
                if (face.pickerMode && (face.pickerGrid || !face.pickerUpDown)) {
                    if (wallStrip)
                        wallStrip.step(-1);
                    event.accepted = true;
                } else {
                    event.accepted = false;
                }
            }
            Keys.onRightPressed: (event) => {
                if (face.pickerMode && (face.pickerGrid || !face.pickerUpDown) && face.wallpaperModel) {
                    if (wallStrip)
                        wallStrip.step(1);
                    event.accepted = true;
                } else {
                    event.accepted = false;
                }
            }
            Keys.onDeletePressed: (event) => {
                if (face.displayMode === "clipboard" && (event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier)) {
                    face.armOrClear();
                    event.accepted = true;
                } else if (face.displayMode === "clipboard" && resultList.isSelectable(resultList.currentIndex)) {
                    face.deleteRequested(resultList.currentIndex);
                    event.accepted = true;
                } else {
                    event.accepted = false;
                }
            }
            Keys.onTabPressed: (event) => {
                face.cycleMode(event.modifiers & Qt.ShiftModifier ? -1 : 1);
                event.accepted = true;
            }
            // Ctrl and a digit jumps straight to a mode, in the order the head shows them
            Keys.onPressed: (event) => {
                if (!(event.modifiers & Qt.ControlModifier) || event.key < Qt.Key_1 || event.key > Qt.Key_9) {
                    event.accepted = false;
                    return ;
                }
                var at = event.key - Qt.Key_1;
                if (at < face.modes.length)
                    face.modeRequested(face.modes[at].key);

                event.accepted = true;
            }
            Keys.onEscapePressed: face.closeRequested()
            Keys.onReturnPressed: face.submit()
            Keys.onEnterPressed: face.submit()

            // the placeholder rolls over when the mode changes, rather than cutting
            LText {
                id: ghost

                anchors.verticalCenter: parent.verticalCenter
                x: Theme.dp(2)
                role: "bodyLarge"
                size: searchInput.typeSize
                text: face.placeholder
                color: Theme.subtext
                visible: searchInput.text === ""
                z: -1

                onTextChanged: rollIn.restart()

                SequentialAnimation {
                    id: rollIn

                    ParallelAnimation {
                        NumberAnimation {
                            target: ghost
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: Theme.durEnter
                        }

                        NumberAnimation {
                            target: ghost
                            property: "anchors.verticalCenterOffset"
                            from: 7
                            to: 0
                            duration: Theme.durEnter
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Theme.easeEmphasizedDecel
                        }

                    }

                }

            }

        }

        // in a fixed order whatever order they were picked in; restart, shut down
        // and log out turn to the error colour and want a second press
        Row {
            id: powerChips

            readonly property var shown: Power.actions.filter((a) => {
                return face.powerButtons.indexOf(a.id) !== -1;
            })

            visible: face.showPowerChips && !searchBar.typing && face.mode === "apps" && powerChips.shown.length > 0
            anchors.right: parent.right
            anchors.rightMargin: Theme.dp(8)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.dp(2)

            Repeater {
                model: powerChips.shown

                Item {
                    id: chip

                    required property var modelData
                    readonly property bool armed: face.armedPower === chip.modelData.id

                    width: Math.round(36 * face.cs)
                    height: Math.round(36 * face.cs)

                    Rectangle {
                        anchors.fill: parent
                        radius: chip.armed ? Math.round(10 * face.cs) : Theme.pill(width)
                        color: chip.armed ? Theme.error : Theme.text
                        opacity: chip.armed ? 1 : (chipTap.pressed ? Theme.statePressed : (chipHover.hovered ? Theme.stateHover : 0))

                        Behavior on radius {
                            NumberAnimation {
                                duration: Theme.durFastSpatial
                                easing.type: Easing.Bezier
                                easing.bezierCurve: Theme.curveFastSpatial
                            }

                        }

                    }

                    Icon {
                        anchors.centerIn: parent
                        name: chip.modelData.icon
                        size: Math.round(20 * face.cs)
                        color: chip.armed ? Theme.fgError : (chipHover.hovered ? Theme.text : Theme.subtext)
                    }

                    HoverHandler {
                        id: chipHover
                    }

                    TapHandler {
                        id: chipTap

                        onTapped: face.powerChipTapped(chip.modelData.id)
                    }

                }

            }

        }

        Item {
            id: clearButton

            width: searchBar.typing ? Math.round(40 * face.cs) : 0
            height: Math.round(40 * face.cs)
            anchors.right: parent.right
            anchors.rightMargin: searchBar.typing ? Theme.dp(8) : 0
            anchors.verticalCenter: parent.verticalCenter
            visible: searchBar.typing

            Rectangle {
                anchors.fill: parent
                radius: Theme.pill(width)
                color: Theme.text
                opacity: clearTap.pressed ? Theme.statePressed : (clearHover.hovered ? Theme.stateHover : 0)

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.durQuick
                    }

                }

            }

            Icon {
                anchors.centerIn: parent
                name: "close"
                size: Math.round(22 * face.cs)
                color: clearHover.hovered ? Theme.text : Theme.subtext
            }

            HoverHandler {
                id: clearHover
            }

            TapHandler {
                id: clearTap

                onTapped: {
                    searchInput.text = "";
                    searchInput.forceActiveFocus();
                }
            }

            Behavior on width {
                NumberAnimation {
                    duration: Theme.durShort
                    easing.type: Easing.OutCubic
                }

            }

        }

    }

}
