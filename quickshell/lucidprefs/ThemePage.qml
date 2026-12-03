import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs
import qs.lucidui

Column {
    id: page

    // shown in edit mode's wallpaper sheet: only the wallpaper's cards, two tiles to a
    // row, and no deleting, since the dialog that asks lives in Settings
    property bool inSheet: false
    readonly property string home: Quickshell.env("HOME")
    readonly property string currentTheme: Prefs.currentTheme
    readonly property var modeOptions: [{
        "key": "dark",
        "label": I18n.tr("Dark")
    }, {
        "key": "light",
        "label": I18n.tr("Light")
    }]
    // the two wallpaper-derived themes re-extract; everything else is authored
    // dark and gets a light variant built from its own colours
    readonly property string modeHint: page.currentTheme === "matugen" || page.currentTheme === "pywal" ? I18n.tr("Re-derives the palette from your wallpaper in the mode you pick. Applications are asked to match.") : (page.currentTheme === "colour" ? I18n.tr("Builds the palette from your colour again in the mode you pick. Applications are asked to match.") : I18n.tr("Builds a light palette from this theme's own colours. Applications are asked to match."))
    property string appliedWallpaper: ""
    property string selectedOutput: ""
    property var outputWallpapers: ({})
    readonly property bool hasPerDisplayOverrides: Object.keys(page.outputWallpapers).length > 0
    // same folder the dock's wallpaper strip browses
    readonly property string wallpaperDir: Prefs.wallpaperDir
    function applyTheme(id) {
        if (id === page.currentTheme)
            return ;

        Prefs.themeChangeRequested(id);
    }

    function applyWallpaper(path) {
        if (path === "")
            return;

        var script = page.home + "/.config/hypr/scripts/wallpaper/set-wallpaper.sh";
        if (page.hasPerDisplayOverrides) {
            page.outputWallpapers = ({});
            Quickshell.execDetached(["sh", "-c", "printf '' > \"$0/.config/lucid/wallpaper-outputs.conf\" && exec \"$1\" \"$2\"", page.home, script, path]);
        } else {
            Quickshell.execDetached([script, path]);
        }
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
        page.outputWallpapers = map;
    }

    function setOutputWallpaper(output, path) {
        if (output === "")
            return;
        if (path === "" && (page.outputWallpapers[output] || "") === "")
            return;
        if (path !== "" && page.outputWallpapers[output] === path)
            return;

        var next = Object.assign({}, page.outputWallpapers);
        if (path === "")
            delete next[output];
        else
            next[output] = path;
        page.outputWallpapers = next;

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
        var confPath = page.home + "/.config/lucid/wallpaper-outputs.conf";
        var b64 = Qt.btoa(content);
        var cmd = "mkdir -p \"" + page.home + "/.config/lucid\" && printf '%s' '" + b64 + "' | base64 -d > \"" + confPath + "\"";
        if (page.appliedWallpaper !== "")
            cmd += " && \"" + page.home + "/.config/hypr/scripts/wallpaper/set-wallpaper.sh\" \"" + page.appliedWallpaper + "\"";
        Quickshell.execDetached(["sh", "-c", cmd]);
    }

    // a tile in a row of them: fixed in Settings, half the row in edit mode's sheet
    function tileWidth(rowWidth) {
        return page.inSheet ? Math.max(Theme.dp(150), Math.floor((rowWidth - Theme.dp(10)) / 2)) : Theme.dp(150);
    }

    function tileHeight(tileWidth) {
        return page.inSheet ? Math.round(tileWidth * 88 / 150) : Theme.dp(88);
    }

    spacing: Theme.dp(26)

    onWallpaperDirChanged: wallpaperScan.restart()

    Process {
        id: themeDelete

        stdout: StdioCollector {
            onStreamFinished: Prefs.rescanThemes()
        }

    }

    Connections {
        enabled: !page.inSheet

        function onThemeDeleteRequested(id) {
            themeDelete.running = false;
            themeDelete.command = ["sh", "-c", "rm -rf \"" + page.home + "/.config/lucid/themes/" + id + "\"; echo done"];
            themeDelete.running = true;
        }

        target: Prefs
    }

    // the dock's own listing: its small copies, and the videos with live wallpapers on
    Process {
        id: wallpaperScan

        readonly property string script: Qt.resolvedUrl("../luciddocks/wallpaper-thumbs.sh").toString().replace("file://", "")
        // a scan asked for while one runs waits for it
        property bool again: false

        function restart() {
            if (wallpaperScan.running) {
                wallpaperScan.again = true;
                return;
            }
            wallpaperScan.command = [wallpaperScan.script, page.wallpaperDir].concat(Prefs.liveWallpapers ? ["live"] : []);
            wallpaperScan.running = true;
        }

        // the same files keep their tiles; a rescan only hands on new thumbnails
        function fill(model, rows) {
            var same = rows.length === model.count;
            for (var j = 0; same && j < rows.length; j++)
                same = model.get(j).path === rows[j].path;
            if (same) {
                for (var m = 0; m < rows.length; m++) {
                    if (model.get(m).thumb !== rows[m].thumb)
                        model.setProperty(m, "thumb", rows[m].thumb);

                }
                return;
            }
            model.clear();
            for (var r = 0; r < rows.length; r++) {
                var base = rows[r].path.substring(rows[r].path.lastIndexOf("/") + 1);
                var dot = base.lastIndexOf(".");
                model.append({
                    "path": rows[r].path,
                    "name": dot > 0 ? base.substring(0, dot) : base,
                    "thumb": rows[r].thumb
                });
            }
        }

        onExited: {
            if (!wallpaperScan.again)
                return;

            wallpaperScan.again = false;
            wallpaperScan.restart();
        }

        stdout: StdioCollector {
            onStreamFinished: {
                // path, its small copy ("" until cut), and "video" for a live wallpaper
                var pictures = [];
                var videos = [];
                var lines = text.split("\n");
                for (var i = 0; i < lines.length; i++) {
                    var cols = lines[i].split("\t");
                    var p = cols[0].trim();
                    if (p !== "")
                        (cols.length > 2 && cols[2].trim() === "video" ? videos : pictures).push({
                        "path": p,
                        "thumb": cols.length > 1 ? cols[1].trim() : ""
                    });

                }
                wallpaperScan.fill(wallpapers, pictures);
                wallpaperScan.fill(liveWalls, videos);
                // a video shows nothing until its frame is cut: look again meanwhile
                if (videos.some((v) => {
                    return v.thumb === "";
                }) && thumbRetry.tries < 10) {
                    thumbRetry.tries++;
                    thumbRetry.restart();
                } else {
                    thumbRetry.tries = 0;
                }
            }
        }

    }

    Timer {
        id: thumbRetry

        property int tries: 0

        interval: 1500
        onTriggered: wallpaperScan.restart()
    }

    FileView {
        id: outputRulesFile
        path: page.home + "/.config/lucid/wallpaper-outputs.conf"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: page.parseOutputRules(outputRulesFile.text())
    }

    Process {
        id: wallpaperPicker

        stdout: StdioCollector {
            onStreamFinished: {
                var chosen = text.split("\n").filter(function(line) {
                    return line !== "";
                });
                if (chosen.length === 0)
                    return;

                // the paths go in as arguments, never into the script: a quote in a name can't break it
                wallpaperImport.command = ["sh", "-c", "dir=$1; shift; mkdir -p \"$dir\" || exit 1; for f; do t=\"$dir/$(basename -- \"$f\")\"; [ -e \"$t\" ] || cp -- \"$f\" \"$t\" || continue; printf '%s\\n' \"$t\"; done", "sh", page.wallpaperDir].concat(chosen);
                wallpaperImport.running = true;
            }
        }

    }

    Process {
        id: wallpaperImport

        stdout: StdioCollector {
            onStreamFinished: {
                var added = text.split("\n").filter(function(line) {
                    return line !== "";
                });
                Prefs.wallpapersChanged();
                // one picked is put on; several are only added, to choose from
                if (added.length === 1)
                    page.applyWallpaper(added[0]);

            }
        }

    }

    FileView {
        path: page.home + "/.cache/current_wallpaper"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: page.appliedWallpaper = text().trim()
    }

    Process {
        id: wallpaperDelete

        stdout: StdioCollector {
            onStreamFinished: Prefs.wallpapersChanged()
        }

    }

    Connections {
        // Settings' copy deletes; the sheet's only looks again once it has
        function onWallpaperDeleteRequested(path) {
            if (page.inSheet)
                return;

            wallpaperDelete.running = false;
            wallpaperDelete.command = ["sh", "-c", "gio trash \"" + path + "\" 2>/dev/null || rm -f \"" + path + "\"; echo done"];
            wallpaperDelete.running = true;
        }

        function onLiveWallpapersChanged() {
            wallpaperScan.restart();
        }

        function onWallpapersChanged() {
            wallpaperScan.restart();
        }

        target: Prefs
    }

    ListModel {
        id: wallpapers
    }

    // the videos in the same folder, with live wallpapers on
    ListModel {
        id: liveWalls
    }

    // the grid reorders this in place, so it cannot just bind to the catalogue
    ListModel {
        id: themeTiles
    }

    function syncThemeTiles() {
        // never yank the tiles out from under a drag in progress
        if (themeGrid.dragging)
            return;

        themeTiles.clear();
        var c = Prefs.themeCatalogue;
        for (var i = 0; i < c.length; i++) {
            themeTiles.append({
                "themeId": c[i].id,
                "themeName": c[i].name,
                "tileBg": c[i].swatchBg,
                "tileAccent": c[i].swatchAccent,
                "isUser": c[i].user === true,
                "removable": c[i].user === true || c[i].removable === true
            });
        }
    }

    Connections {
        function onThemeCatalogueChanged() {
            page.syncThemeTiles();
        }

        target: Prefs
    }

    Component.onCompleted: {
        wallpaperScan.restart();
        page.syncThemeTiles();
    }

    SettingCard {
        title: I18n.tr("THEME")
        visible: !page.inSheet

        SettingRow {
            title: I18n.tr("Light or dark")
            description: page.modeHint

            M3Segmented {
                width: Theme.dp(200)
                current: Prefs.colorMode
                options: page.modeOptions
                onChosen: (key) => {
                    return Prefs.setColorMode(key);
                }
            }

        }

        SettingRow {
            title: I18n.tr("Follow the wallpaper")
            description: I18n.tr("Picks light for a bright wallpaper and dark for a dark one, every time the wallpaper changes. A hand-picked mode holds until the wallpaper changes next.")

            M3Switch {
                checked: Prefs.autoColorMode
                onToggled: (v) => {
                    return Prefs.setAutoColorMode(v);
                }
            }

        }

        SettingRow {
            title: I18n.tr("Colour scheme")
            description: I18n.tr("Switching also swaps the wallpaper folder below to that theme's own.")
            showDivider: false
            stacked: true

            Item {
                id: themeGrid

                readonly property int tileW: Theme.dp(150)
                readonly property int tileH: Theme.dp(60)
                readonly property int gap: Theme.dp(10)
                readonly property int perRow: Math.max(1, Math.floor((themeGrid.width + themeGrid.gap) / (themeGrid.tileW + themeGrid.gap)))
                property bool dragging: false

                width: parent.width
                height: Math.max(0, Math.ceil(themeTiles.count / themeGrid.perRow) * (themeGrid.tileH + themeGrid.gap) - themeGrid.gap)

                function commitOrder() {
                    var ids = [];
                    for (var i = 0; i < themeTiles.count; i++) ids.push(themeTiles.get(i).themeId);
                    Prefs.setThemeOrder(ids);
                }

                Repeater {
                    model: themeTiles

                    Rectangle {
                        id: swatch

                        required property string themeId
                        required property string themeName
                        required property string tileBg
                        required property string tileAccent
                        required property bool isUser
                        required property bool removable
                        required property int index

                        readonly property bool selected: page.currentTheme === swatch.themeId
                        readonly property real targetX: (swatch.index % themeGrid.perRow) * (themeGrid.tileW + themeGrid.gap)
                        readonly property real targetY: Math.floor(swatch.index / themeGrid.perRow) * (themeGrid.tileH + themeGrid.gap)

                        // the tile owns x/y while dragging; the Binding takes them back after
                        function reindex() {
                            if (!themeDrag.active)
                                return;

                            var col = Math.round(swatch.x / (themeGrid.tileW + themeGrid.gap));
                            var rowIdx = Math.round(swatch.y / (themeGrid.tileH + themeGrid.gap));
                            col = Math.max(0, Math.min(themeGrid.perRow - 1, col));
                            var candidate = Math.max(0, Math.min(themeTiles.count - 1, rowIdx * themeGrid.perRow + col));
                            if (candidate !== swatch.index)
                                themeTiles.move(swatch.index, candidate, 1);

                        }

                        width: themeGrid.tileW
                        height: themeGrid.tileH
                        radius: Theme.radiusMd
                        z: themeDrag.active ? 10 : 1
                        scale: themeDrag.active ? 1.05 : 1
                        color: swatch.selected ? Theme.accentContainer : (swatchHover.hovered ? Theme.bgHover : Theme.bgSunken)
                        onXChanged: swatch.reindex()
                        onYChanged: swatch.reindex()

                        Binding {
                            target: swatch
                            property: "x"
                            value: swatch.targetX
                            when: !themeDrag.active
                        }

                        Binding {
                            target: swatch
                            property: "y"
                            value: swatch.targetY
                            when: !themeDrag.active
                        }

                        Behavior on x {
                            enabled: !themeDrag.active

                            NumberAnimation {
                                duration: Theme.ms(220)
                                easing.type: Easing.OutCubic
                            }

                        }

                        Behavior on y {
                            enabled: !themeDrag.active

                            NumberAnimation {
                                duration: Theme.ms(220)
                                easing.type: Easing.OutCubic
                            }

                        }

                        Behavior on scale {
                            NumberAnimation {
                                duration: Theme.durShort
                                easing.type: Easing.OutCubic
                            }

                        }

                        Behavior on color {
                            enabled: !Theme.paletteSwap

                            ColorAnimation {
                                duration: Theme.durShort
                            }

                        }

                        Row {
                            anchors.left: parent.left
                            anchors.leftMargin: Theme.dp(12)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.dp(10)

                            Rectangle {
                                width: Theme.dp(28)
                                height: Theme.dp(28)
                                radius: Theme.dp(14)
                                anchors.verticalCenter: parent.verticalCenter
                                color: swatch.tileBg

                                Rectangle {
                                    width: Theme.dp(12)
                                    height: Theme.dp(12)
                                    radius: Theme.dp(6)
                                    anchors.centerIn: parent
                                    color: swatch.tileAccent
                                }

                            }

                            Text {
                                width: Theme.dp(90)
                                anchors.verticalCenter: parent.verticalCenter
                                text: swatch.themeName
                                color: swatch.selected ? Theme.text : Theme.subtext
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontLabel
                                font.variableAxes: Theme.axes(Theme.fontLabel, (swatch.selected) ? 640 : 420, 0)
                                font.bold: swatch.selected
                                wrapMode: Text.WordWrap
                            }

                        }

                        HoverHandler {
                            id: swatchHover

                            cursorShape: themeDrag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                        }

                        HeldPointer {
                            held: themeDrag.active
                            cursor: Qt.ClosedHandCursor
                        }

                        DragHandler {
                            id: themeDrag

                            target: swatch
                            xAxis.minimum: 0
                            xAxis.maximum: Math.max(0, themeGrid.width - themeGrid.tileW)
                            yAxis.minimum: 0
                            yAxis.maximum: Math.max(0, themeGrid.height - themeGrid.tileH)
                            onActiveChanged: {
                                themeGrid.dragging = themeDrag.active;
                                if (!themeDrag.active)
                                    themeGrid.commitOrder();

                            }
                        }

                        TapHandler {
                            onTapped: page.applyTheme(swatch.themeId)
                        }

                        Rectangle {
                            id: themeDel

                            readonly property bool shown: swatch.removable && swatchHover.hovered && !themeDrag.active

                            width: Theme.dp(22)
                            height: Theme.dp(22)
                            radius: Theme.dp(11)
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: Theme.dp(6)
                            color: delHover.hovered ? Theme.error : Theme.alpha(Theme.cShadow, 0.65)
                            opacity: themeDel.shown ? 1 : 0
                            visible: themeDel.opacity > 0.01
                            scale: themeDel.shown ? 1 : 0.7

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.durQuick
                                }

                            }

                            Behavior on scale {
                                NumberAnimation {
                                    duration: Theme.durShort
                                    easing.type: Theme.easeEmphasized
                                    easing.overshoot: Theme.emphasizedOvershoot
                                }

                            }

                            Behavior on color {
                                enabled: !Theme.paletteSwap

                                ColorAnimation {
                                    duration: Theme.durQuick
                                }

                            }

                            Icon {
                                anchors.centerIn: parent
                                name: "close"
                                size: Theme.dp(16)
                                color: delHover.hovered ? Theme.fgError : "white"
                            }

                            HoverHandler {
                                id: delHover

                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                gesturePolicy: TapHandler.ReleaseWithinBounds
                                onTapped: {
                                    // a built-in theme has nothing on disk to delete, it only leaves the list
                                    if (!swatch.isUser)
                                        Prefs.askConfirm(I18n.tr("Remove this theme?"), I18n.tr("\"%1\" leaves the theme list and the launcher.", swatch.themeName) + (swatch.selected ? I18n.tr(" The palette switches to Matugen.") : "") + I18n.tr(" Use it again from Colours to bring it back."), I18n.tr("Remove"), "theme-hide:" + swatch.themeId);
                                    else
                                        Prefs.askConfirm(I18n.tr("Remove this theme?"), I18n.tr("\"%1\" and its generated palette are deleted. The wallpaper folder is left alone.", swatch.themeName), I18n.tr("Remove"), "theme:" + swatch.themeId);
                                }
                            }

                        }

                    }

                }

            }

        }

    }

    SettingCard {
        title: I18n.tr("MORE ON COLOUR")
        visible: !page.inSheet

        SettingRow {
            title: I18n.tr("Palettes and applications")
            description: I18n.tr("How Matugen and Your colour build a palette, which applications follow it, and templates of your own.")

            M3Button {
                text: I18n.tr("Colours")
                variant: "tonal"
                onClicked: Prefs.settingsRequested("colours")
            }

        }

        SettingRow {
            title: I18n.tr("More themes")
            description: I18n.tr("A gallery of hundreds of schemes, and importing one from a repo or a file.")
            showDivider: false

            M3Button {
                text: I18n.tr("Palettes")
                variant: "tonal"
                onClicked: Prefs.settingsRequested("palettes")
            }

        }

    }

    SettingCard {
        title: I18n.tr("WALLPAPER")

        SettingRow {
            title: I18n.tr("Target display")
            description: page.selectedOutput === "" ? I18n.tr("Picking a wallpaper below sets the main wallpaper for all displays.") : I18n.tr("Picking a wallpaper below sets a custom wallpaper only for %1.", page.selectedOutput)

            Row {
                spacing: Theme.dp(8)

                M3Segmented {
                    options: {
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
                    current: page.selectedOutput
                    onChosen: (key) => page.selectedOutput = key
                }

                M3Button {
                    text: I18n.tr("Reset")
                    variant: "text"
                    visible: page.selectedOutput !== "" && (page.outputWallpapers[page.selectedOutput] || "") !== ""
                    onClicked: page.setOutputWallpaper(page.selectedOutput, "")
                }
            }
        }

        SettingRow {
            title: I18n.tr("Wallpaper strip")
            description: I18n.tr("%1 in %2", wallpapers.count, page.wallpaperDir.replace(page.home, "~"))
            stacked: true

            Column {
                width: parent.width
                spacing: Theme.dp(14)

                Flow {
                    id: pictureFlow

                    width: parent.width
                    spacing: Theme.dp(10)

                    Repeater {
                        model: wallpapers

                        WallpaperTile {
                            id: pictureTile

                            width: page.tileWidth(pictureFlow.width)
                            height: page.tileHeight(pictureTile.width)
                            removable: !page.inSheet
                            selected: (page.selectedOutput === "" ? (page.hasPerDisplayOverrides ? "" : page.appliedWallpaper) : (page.outputWallpapers[page.selectedOutput] || page.appliedWallpaper)) === pictureTile.path
                            onPicked: {
                                if (page.selectedOutput === "")
                                    page.applyWallpaper(pictureTile.path);
                                else
                                    page.setOutputWallpaper(page.selectedOutput, pictureTile.path);
                            }
                        }

                    }

                }

                Text {
                    text: I18n.tr("No images in this folder yet - add one below.")
                    color: Theme.subtext
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontBody
                    font.variableAxes: Theme.axes(Theme.fontBody, 420, 0)
                    visible: wallpapers.count === 0
                }

                Row {
                    spacing: Theme.dp(10)

                    M3Button {
                        text: I18n.tr("Add wallpaper...")
                        variant: "filled"
                        iconPath: "add"
                        onClicked: {
                            wallpaperPicker.command = ["python3", Qt.resolvedUrl("pickfile.py").toString().replace("file://", ""), "--multiple", "--title", "Add wallpaper", "--filter", "Images=image/jpeg,image/png,image/webp"];
                            wallpaperPicker.running = true;
                        }
                    }

                    M3Button {
                        text: I18n.tr("Open folder")
                        onClicked: Quickshell.execDetached(["sh", "-c", "xdg-open '" + page.wallpaperDir + "'"])
                    }

                    M3Button {
                        text: I18n.tr("Rescan")
                        variant: "text"
                        onClicked: wallpaperScan.restart()
                    }

                }

            }

        }

        SettingRow {
            title: I18n.tr("Live wallpapers")
            description: liveWalls.count + (liveWalls.count === 1 ? I18n.tr(" video") : I18n.tr(" videos")) + I18n.tr(" in the same folder, played behind the desktop")
            visible: Prefs.liveWallpapers
            stacked: true

            Column {
                width: parent.width
                spacing: Theme.dp(14)

                Flow {
                    id: liveFlow

                    width: parent.width
                    spacing: Theme.dp(10)

                    Repeater {
                        model: liveWalls

                        WallpaperTile {
                            id: liveTile

                            width: page.tileWidth(liveFlow.width)
                            height: page.tileHeight(liveTile.width)
                            removable: !page.inSheet
                            live: true
                            selected: LiveWall.video === liveTile.path
                            onPicked: page.applyWallpaper(liveTile.path)
                        }

                    }

                }

                Text {
                    text: I18n.tr("No videos in this folder yet - add an mp4, webm or mkv below.")
                    color: Theme.subtext
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontBody
                    font.variableAxes: Theme.axes(Theme.fontBody, 420, 0)
                    visible: liveWalls.count === 0
                }

                M3Button {
                    text: I18n.tr("Add live wallpaper...")
                    variant: "filled"
                    iconPath: "add"
                    onClicked: {
                        wallpaperPicker.command = ["python3", Qt.resolvedUrl("pickfile.py").toString().replace("file://", ""), "--multiple", "--title", "Add wallpaper", "--filter", "Videos=video/mp4,video/webm,video/x-matroska,video/quicktime,video/x-m4v"];
                        wallpaperPicker.running = true;
                    }
                }

            }

        }

        SettingRow {
            title: I18n.tr("Custom folder")
            description: I18n.tr("Leave empty to follow the current theme's own wallpaper folder.")
            showDivider: false

            M3TextField {
                width: Theme.dp(260)
                text: Prefs.wallpaperFolder
                placeholder: I18n.tr("~/Pictures/wallpapers/%1", page.currentTheme)
                onAccepted: (v) => {
                    return Prefs.wallpaperFolder = v.trim().replace("~", page.home);
                }
            }

        }

    }

    SettingCard {
        title: I18n.tr("LIVE WALLPAPERS")

        SettingRow {
            title: I18n.tr("Live wallpapers")
            description: I18n.tr("Videos in the wallpaper folder (mp4, webm, mkv) get a Live tab in the launcher and play behind the desktop. The colours come from the first frame.")
            showDivider: Prefs.liveWallpapers

            M3Switch {
                checked: Prefs.liveWallpapers
                onToggled: (v) => {
                    return Prefs.liveWallpapers = v;
                }
            }

        }

        SettingRow {
            title: I18n.tr("Decoder")
            description: I18n.tr("What decodes the video. Automatic tries the integrated GPU first, so a laptop does not wake its graphics card for a wallpaper, then NVIDIA. The CPU always works, and costs the most.")
            visible: Prefs.liveWallpapers
            stacked: true

            M3Segmented {
                width: Math.min(parent.width, Theme.dp(560))
                current: Prefs.liveDecoder
                options: [{
                    "key": "auto",
                    "label": I18n.tr("Automatic")
                }, {
                    "key": "vaapi",
                    "label": I18n.tr("VA-API")
                }, {
                    "key": "cuda",
                    "label": I18n.tr("NVIDIA")
                }, {
                    "key": "cpu",
                    "label": I18n.tr("CPU")
                }]
                onChosen: (key) => Prefs.liveDecoder = key
            }

        }

        SettingRow {
            title: I18n.tr("Pause under windows")
            description: I18n.tr("Hold the video still on a screen whose workspace has windows, or only behind a fullscreen one.")
            visible: Prefs.liveWallpapers
            stacked: true

            M3Segmented {
                width: Math.min(parent.width, Theme.dp(480))
                current: Prefs.livePauseUnder
                options: [{
                    "key": "any",
                    "label": I18n.tr("Any window")
                }, {
                    "key": "fullscreen",
                    "label": I18n.tr("Fullscreen")
                }, {
                    "key": "never",
                    "label": I18n.tr("Never")
                }]
                onChosen: (key) => Prefs.livePauseUnder = key
            }

        }

        SettingRow {
            title: I18n.tr("In game mode")
            description: I18n.tr("Keep playing, pause, or stop the player and leave the first frame, which frees what the video was using.")
            visible: Prefs.liveWallpapers
            showDivider: false
            stacked: true

            M3Segmented {
                width: Math.min(parent.width, Theme.dp(480))
                current: Prefs.liveGameMode
                options: [{
                    "key": "play",
                    "label": I18n.tr("Keep playing")
                }, {
                    "key": "pause",
                    "label": I18n.tr("Pause")
                }, {
                    "key": "still",
                    "label": I18n.tr("Still frame")
                }]
                onChosen: (key) => Prefs.liveGameMode = key
            }

        }

    }

    SettingCard {
        title: I18n.tr("WALLPAPER PICKER")

        SettingRow {
            title: I18n.tr("Picker style")
            description: I18n.tr("How the wallpapers are laid out when you open the picker from the launcher.")
            stacked: true

            Flow {
                width: parent.width
                spacing: Theme.dp(10)

                WallpaperStyleThumb {
                    styleId: "strip"
                    label: I18n.tr("Strip")
                }

                WallpaperStyleThumb {
                    styleId: "pills"
                    label: I18n.tr("Pills")
                }

                WallpaperStyleThumb {
                    styleId: "tiles"
                    label: I18n.tr("Tiles")
                }

                WallpaperStyleThumb {
                    styleId: "bento"
                    label: I18n.tr("Bento")
                }

            }

        }

        SettingRow {
            title: I18n.tr("Arrow keys")
            description: Prefs.wallpaperPickerStyle === "tiles" ? I18n.tr("Tiles is a grid, so it takes all four arrows. In the other styles, which pair changes the wallpaper; the other pair moves through the search field.") : I18n.tr("Which pair changes the wallpaper. The other pair moves through the search field, to edit what you typed.")
            stacked: true

            M3Segmented {
                width: Math.min(parent.width, Theme.dp(360))
                current: Prefs.wallpaperPickerKeys
                options: [{
                    "key": "sides",
                    "label": I18n.tr("Left and right")
                }, {
                    "key": "updown",
                    "label": I18n.tr("Up and down")
                }]
                onChosen: (key) => Prefs.wallpaperPickerKeys = key
            }

        }

        SettingRow {
            title: I18n.tr("Pill shape")
            description: I18n.tr("How tall the pills are around the open one: all alike, the full height of the panel, or rising to a peak.")
            visible: Prefs.wallpaperPickerStyle === "pills"
            showDivider: false
            stacked: true

            M3Segmented {
                width: Math.min(parent.width, Theme.dp(560))
                current: Prefs.wallpaperPillsShape
                options: [{
                    "key": "uniform",
                    "label": I18n.tr("Uniform")
                }, {
                    "key": "full",
                    "label": I18n.tr("Full height")
                }, {
                    "key": "wave",
                    "label": I18n.tr("Wave")
                }]
                onChosen: (key) => Prefs.wallpaperPillsShape = key
            }

        }

        SettingRow {
            title: I18n.tr("Step")
            description: I18n.tr("How quickly the cards shrink away from the middle one.")
            visible: Prefs.wallpaperPickerStyle === "strip"
            stacked: true

            M3Segmented {
                width: Math.min(parent.width, Theme.dp(420))
                current: Prefs.wallpaperStripSteps
                options: [{
                    "key": "soft",
                    "label": I18n.tr("Soft")
                }, {
                    "key": "normal",
                    "label": I18n.tr("Normal")
                }, {
                    "key": "steep",
                    "label": I18n.tr("Marked")
                }]
                onChosen: (key) => Prefs.wallpaperStripSteps = key
            }

        }

        SettingRow {
            title: I18n.tr("Neighbours")
            description: I18n.tr("How many cards show on each side of the middle one.")
            visible: Prefs.wallpaperPickerStyle === "strip"
            showDivider: false
            stacked: true

            M3Segmented {
                width: Math.min(parent.width, Theme.dp(240))
                current: Prefs.wallpaperStripSides
                options: [{
                    "key": 2,
                    "label": String(2)
                }, {
                    "key": 3,
                    "label": String(3)
                }]
                onChosen: (key) => Prefs.wallpaperStripSides = key
            }

        }

        SettingRow {
            title: I18n.tr("Rows")
            description: I18n.tr("How many rows of tiles the picker shows.")
            visible: Prefs.wallpaperPickerStyle === "tiles"
            stacked: true

            M3Segmented {
                width: Math.min(parent.width, Theme.dp(360))
                current: Math.max(2, Math.min(5, Math.round(Prefs.wallpaperTilesRows) || 2))
                options: [{
                    "key": 2,
                    "label": String(2)
                }, {
                    "key": 3,
                    "label": String(3)
                }, {
                    "key": 4,
                    "label": String(4)
                }, {
                    "key": 5,
                    "label": String(5)
                }]
                onChosen: (key) => Prefs.wallpaperTilesRows = key
            }

        }

        SettingRow {
            title: I18n.tr("Tile shape")
            description: I18n.tr("Square tiles, or wide ones that show more of each picture.")
            visible: Prefs.wallpaperPickerStyle === "tiles"
            showDivider: false
            stacked: true

            M3Segmented {
                width: Math.min(parent.width, Theme.dp(320))
                current: Prefs.wallpaperTilesAspect
                options: [{
                    "key": "square",
                    "label": I18n.tr("Square")
                }, {
                    "key": "wide",
                    "label": I18n.tr("Wide")
                }]
                onChosen: (key) => Prefs.wallpaperTilesAspect = key
            }

        }

        SettingRow {
            title: I18n.tr("Main wallpaper")
            description: I18n.tr("How much of the panel the selected wallpaper takes.")
            visible: Prefs.wallpaperPickerStyle === "bento"
            stacked: true

            M3Segmented {
                width: Math.min(parent.width, Theme.dp(420))
                current: Prefs.wallpaperBentoHero
                options: [{
                    "key": "small",
                    "label": I18n.tr("Small")
                }, {
                    "key": "medium",
                    "label": I18n.tr("Medium")
                }, {
                    "key": "large",
                    "label": I18n.tr("Large")
                }]
                onChosen: (key) => Prefs.wallpaperBentoHero = key
            }

        }

        SettingRow {
            title: I18n.tr("Show previous")
            description: I18n.tr("Keep the two wallpapers before the selected one at the edge, or give their room to the rest.")
            visible: Prefs.wallpaperPickerStyle === "bento"
            showDivider: false

            M3Switch {
                checked: Prefs.wallpaperBentoPrev
                onToggled: (v) => {
                    return Prefs.wallpaperBentoPrev = v;
                }
            }

        }

    }

    SettingCard {
        id: transCard

        readonly property string type: Prefs.wallTransType
        readonly property bool fades: transCard.type === "none" || transCard.type === "simple"

        title: I18n.tr("WALLPAPER TRANSITION")

        SettingRow {
            title: I18n.tr("Presets")
            description: I18n.tr("A starting point; changing anything below makes it your own.")
            stacked: true

            Flow {
                width: parent.width
                spacing: Theme.dp(10)

                Repeater {
                    model: WallTransitions.all

                    WallTransitionTile {
                        required property var modelData

                        preset: modelData
                    }

                }

            }

        }

        SettingRow {
            title: I18n.tr("Effect")
            description: I18n.tr("Fade and Simple blend the two pictures; the others reveal the new one from a side, a line or a circle.")
            stacked: true

            M3Chips {
                width: parent.width
                current: Prefs.wallTransType
                options: [{
                    "key": "fade",
                    "label": I18n.tr("Fade")
                }, {
                    "key": "simple",
                    "label": I18n.tr("Simple")
                }, {
                    "key": "none",
                    "label": I18n.tr("None")
                }, {
                    "key": "left",
                    "label": I18n.tr("From left")
                }, {
                    "key": "right",
                    "label": I18n.tr("From right")
                }, {
                    "key": "top",
                    "label": I18n.tr("From top")
                }, {
                    "key": "bottom",
                    "label": I18n.tr("From bottom")
                }, {
                    "key": "wipe",
                    "label": I18n.tr("Wipe")
                }, {
                    "key": "wave",
                    "label": I18n.tr("Wave")
                }, {
                    "key": "grow",
                    "label": I18n.tr("Grow")
                }, {
                    "key": "outer",
                    "label": I18n.tr("Shrink")
                }, {
                    "key": "random",
                    "label": I18n.tr("Random")
                }]
                onChosen: (key) => WallTransitions.set("type", key)
            }

        }

        SettingRow {
            title: I18n.tr("Duration")
            visible: !transCard.fades
            stacked: true

            M3Slider {
                width: parent.width
                from: 0.2
                to: 5
                stepSize: 0.1
                decimals: 1
                suffix: " s"
                value: Prefs.wallTransDuration
                onMoved: (v) => WallTransitions.set("duration", Math.round(v * 10) / 10)
            }

        }

        SettingRow {
            title: I18n.tr("Angle")
            description: I18n.tr("0° sweeps right to left, 90° top to bottom.")
            visible: transCard.type === "wipe" || transCard.type === "wave"
            stacked: true

            M3Slider {
                width: parent.width
                from: 0
                to: 355
                stepSize: Theme.dp(5)
                suffix: "°"
                value: Prefs.wallTransAngle
                onMoved: (v) => WallTransitions.set("angle", Math.round(v))
            }

        }

        SettingRow {
            title: I18n.tr("Wave size")
            visible: transCard.type === "wave"
            stacked: true

            M3Slider {
                width: parent.width
                from: 8
                to: 80
                stepSize: Theme.dp(2)
                suffix: " px"
                value: parseInt(Prefs.wallTransWave.split(",")[0]) || 20
                onMoved: (v) => WallTransitions.set("wave", Math.round(v) + "," + Math.round(v))
            }

        }

        SettingRow {
            title: I18n.tr("Starts from")
            description: I18n.tr("Where the circle opens. \"Chosen card\" grows it from the wallpaper you are previewing in the picker.")
            visible: transCard.type === "grow" || transCard.type === "outer"
            stacked: true

            M3Segmented {
                width: Math.min(parent.width, Theme.dp(560))
                current: Prefs.wallTransOrigin
                options: [{
                    "key": "center",
                    "label": I18n.tr("Centre")
                }, {
                    "key": "card",
                    "label": I18n.tr("Chosen card")
                }, {
                    "key": "cursor",
                    "label": I18n.tr("Pointer")
                }]
                onChosen: (key) => WallTransitions.set("origin", key)
            }

        }

        SettingRow {
            title: I18n.tr("Curve")
            description: I18n.tr("How the change speeds up and slows down.")
            visible: !transCard.fades
            stacked: true

            M3Segmented {
                width: Math.min(parent.width, Theme.dp(560))
                current: Prefs.wallTransBezier
                options: [{
                    "key": ".54,0,.34,.99",
                    "label": I18n.tr("Smooth")
                }, {
                    "key": ".05,.7,.1,1",
                    "label": I18n.tr("Snappy")
                }, {
                    "key": ".4,0,.2,1",
                    "label": I18n.tr("Gentle")
                }, {
                    "key": "0,0,1,1",
                    "label": I18n.tr("Linear")
                }]
                onChosen: (key) => WallTransitions.set("bezier", key)
            }

        }

        SettingRow {
            title: I18n.tr("Save as preset")
            description: I18n.tr("Keep the settings above under a name of your own.")

            Row {
                spacing: Theme.dp(10)

                M3TextField {
                    id: presetName

                    width: Theme.dp(200)
                    placeholder: I18n.tr("Preset name")
                    onAccepted: (v) => {
                        WallTransitions.saveCurrent(v);
                        presetName.text = "";
                    }
                }

                M3Button {
                    text: I18n.tr("Save")
                    variant: "tonal"
                    onClicked: {
                        WallTransitions.saveCurrent(presetName.text);
                        presetName.text = "";
                    }
                }

            }

        }

        SettingRow {
            title: I18n.tr("Try it")
            description: I18n.tr("Plays the transition from a flat colour taken from your wallpaper into it.")
            showDivider: false

            M3Button {
                text: I18n.tr("Try transition")
                variant: "tonal"
                onClicked: {
                    if (page.appliedWallpaper !== "")
                        Quickshell.execDetached(["env", "WALL_DEMO=1", page.home + "/.config/hypr/scripts/wallpaper/set-wallpaper.sh", page.appliedWallpaper]);
                }
            }

        }

    }

}
