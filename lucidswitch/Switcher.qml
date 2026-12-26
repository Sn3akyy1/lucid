import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs
import qs.lucidui

// Every workspace, most recent first. Alt+Tab commits on Alt release;
// Ctrl+Alt+Tab and the explicit open/toggle commands stay up for Enter or a click.
PanelWindow {
    id: sw

    property var dockMod: null
    property bool open: false
    property var onScreen: null
    property int index: 0
    property bool openedBack: false
    property string originAddress: ""
    property bool releaseToSwitch: false
    readonly property bool altNext: sw.usesAltRelease("switcher")
    readonly property bool altPrev: sw.usesAltRelease("switcher-back")
    // set once the selection is moved by hand, so a late reorder keeps it
    property bool moved: false
    // hover only picks once the pointer has travelled, not where it rested at open
    property point pointerAt: Qt.point(-1, -1)
    property bool pointerLive: false
    property bool glide: false
    property real reveal: sw.open ? 1 : 0
    // address -> the tick it last had the focus at
    property var stamps: ({})
    property int tick: 0
    readonly property int count: rows.count
    readonly property int pad: Theme.dp(16)
    readonly property int gap: Theme.dp(18)
    readonly property int footH: Theme.dp(40)
    readonly property var fit: {
        const n = Math.max(1, sw.count);
        const availW = Math.max(Theme.dp(360), sw.width - Theme.dp(160)) - sw.pad * 2 - Theme.dp(12);
        const availH = Math.max(Theme.dp(260), sw.height * 0.8) - sw.pad * 2 - sw.footH - Theme.dp(12);
        let out = null;
        for (let w = Theme.dp(264); w >= Theme.dp(168); w -= Theme.dp(8)) {
            const h = sw.tileHeight(w);
            const cols = Math.max(1, Math.min(n, Math.floor((availW + sw.gap) / (w + sw.gap))));
            const lines = Math.ceil(n / cols);
            out = {
                "w": w,
                "h": h,
                "cols": cols,
                "lines": lines,
                "availH": availH
            };
            if (lines * h + (lines - 1) * sw.gap <= availH)
                break;

        }
        out.fullW = out.cols * out.w + (out.cols - 1) * sw.gap;
        out.fullH = out.lines * out.h + (out.lines - 1) * sw.gap;
        out.viewH = Math.min(out.fullH, out.availH);
        return out;
    }

    // thumbnails take the screen's shape, which most windows are close to
    function thumbHeight(w) {
        const aspect = sw.width > 0 && sw.height > 0 ? Math.max(1.3, Math.min(2.4, sw.width / sw.height)) : 1.78;
        return Math.round(w / aspect);
    }

    function tileHeight(w) {
        return sw.thumbHeight(w) + Theme.dp(8) + Theme.dp(20);
    }

    // Off-screen tiles need no capture; only the selected tile streams frames.
    function previewMode(y, height, selected) {
        if (!sw.open || !sw.visible || y + height <= view.contentY || y >= view.contentY + view.height)
            return 0;
        return sw.open && selected ? 2 : 1;
    }

    // the last line sits centred under the full ones
    function cellX(i) {
        const f = sw.fit;
        const line = Math.floor(i / f.cols);
        const inLine = Math.min(f.cols, sw.count - line * f.cols);
        return (f.cols - inLine) * (f.w + sw.gap) / 2 + (i % f.cols) * (f.w + sw.gap);
    }

    function cellY(i) {
        return Math.floor(i / sw.fit.cols) * (sw.fit.h + sw.gap);
    }

    function norm(a) {
        const s = String(a || "").trim().toLowerCase();
        if (s === "")
            return "";

        return s.indexOf("0x") === 0 ? s : "0x" + s;
    }

    function addr(t) {
        return t ? sw.norm(t.address) : "";
    }

    function toplevelOf(a) {
        if (PreviewSources.isClosed(a))
            return null;
        return Monitors.windows.find((t) => {
            return sw.addr(t) === a;
        }) || null;
    }

    function history(t) {
        const o = t.lastIpcObject;
        return o && typeof o.focusHistoryID === "number" && o.focusHistoryID >= 0 ? o.focusHistoryID : 1e+06;
    }

    // focus seen since the shell started goes first, hyprland's own history after.
    // quickshell can keep a toplevel hyprland has forgotten; it has no workspace
    function ranked() {
        const list = Monitors.windows.filter((t) => {
            return t && t.workspace && sw.addr(t) !== "" && !PreviewSources.isClosed(sw.addr(t)) && !(t.lastIpcObject && t.lastIpcObject.mapped === false);
        });
        list.sort((x, y) => {
            const sx = sw.stamps[sw.addr(x)] || 0;
            const sy = sw.stamps[sw.addr(y)] || 0;
            if (sx !== sy)
                return sy - sx;

            return sw.history(x) - sw.history(y);
        });
        return list.map(sw.addr);
    }

    function rowOf(a) {
        for (let i = 0; i < rows.count; i++) {
            if (rows.get(i).address === a)
                return i;

        }
        return -1;
    }

    function selected() {
        return sw.index >= 0 && sw.index < rows.count ? rows.get(sw.index).address : "";
    }

    // The overlay can clear activeToplevel when it takes the keyboard. Use the
    // window captured before opening, including during the delayed IPC refresh.
    function startIndex() {
        if (sw.count < 2)
            return 0;

        const origin = sw.rowOf(sw.originAddress);
        if (origin < 0)
            return sw.openedBack ? sw.count - 1 : 0;

        return (origin + (sw.openedBack ? -1 : 1) + sw.count) % sw.count;
    }

    function usesAltRelease(id) {
        const bind = Keybinds.find(id);
        if (!bind || bind.enabled === false)
            return false;

        const keys = Keybinds.normCombo(bind.keys).split("+");
        return keys.indexOf("ALT") !== -1 && keys.indexOf("TAB") !== -1
            && keys.indexOf("CTRL") === -1 && keys.indexOf("SUPER") === -1;
    }

    function show(back, release) {
        // A second quick Alt+Tab can arrive before the previous focus dispatch.
        // Continue from its destination rather than the still-focused old window.
        const pending = focusLater.address;
        focusLater.stop();
        focusLater.address = "";
        sw.originAddress = pending !== "" && sw.toplevelOf(pending) ? pending : sw.addr(Hyprland.activeToplevel);
        if (sw.originAddress === "") {
            const active = Monitors.windows.find(t => t.activated);
            sw.originAddress = sw.addr(active);
        }
        sw.releaseToSwitch = release === true;
        sw.onScreen = Monitors.focusedScreen || Monitors.mainScreen;
        Hyprland.refreshToplevels();
        rows.clear();
        const list = sw.ranked();
        const origin = list.indexOf(sw.originAddress);
        if (origin > 0) {
            list.splice(origin, 1);
            list.unshift(sw.originAddress);
        }
        for (let i = 0; i < list.length; i++) rows.append({
            "address": list[i]
        });
        sw.openedBack = back === true;
        sw.moved = false;
        sw.pointerAt = Qt.point(-1, -1);
        sw.pointerLive = false;
        sw.glide = false;
        sw.index = sw.startIndex();
        view.contentY = 0;
        sw.open = true;
        settle.restart();
        cardJelly.kickAfter(Math.min(0.06, Theme.dp(14) / Math.max(1, card.height)), Math.round(Theme.durFastEffects * 0.4));
    }

    function hide() {
        focusLater.stop();
        focusLater.address = "";
        sw.open = false;
        sw.releaseToSwitch = false;
        sw.glide = false;
    }

    function step(d) {
        if (!sw.open)
            sw.show(d < 0, d < 0 ? sw.altPrev : sw.altNext);
        else
            sw.move(d);
    }

    function move(d) {
        if (sw.count === 0)
            return ;

        sw.moved = true;
        sw.index = (sw.index + d + sw.count) % sw.count;
    }

    function moveLine(d) {
        const c = sw.fit.cols;
        const to = sw.index + d * c;
        sw.moved = true;
        if (to >= 0 && to < sw.count)
            sw.index = to;
        else if (d > 0 && Math.floor(sw.index / c) < sw.fit.lines - 1)
            sw.index = sw.count - 1;
    }

    function jump(i) {
        if (sw.count === 0)
            return ;

        sw.moved = true;
        sw.index = Math.max(0, Math.min(sw.count - 1, i));
    }

    function commit(i) {
        if (i < 0 || i >= sw.count) {
            sw.hide();
            return ;
        }
        const address = rows.get(i).address;
        sw.hide();
        focusLater.address = address;
        focusLater.restart();
    }

    function releaseKey(event) {
        if (!sw.open || !sw.releaseToSwitch || event.isAutoRepeat || event.key !== Qt.Key_Alt)
            return;
        if (event.modifiers & (Qt.ControlModifier | Qt.MetaModifier))
            return;

        sw.commit(sw.index);
        event.accepted = true;
    }

    function focusSelected() {
        if (!sw.open && sw.visible && focusLater.address !== "") {
            focusLater.restart();
            return;
        }
        const address = focusLater.address;
        focusLater.address = "";
        const target = sw.toplevelOf(address);
        if (sw.open || !target || !target.workspace || (target.lastIpcObject && target.lastIpcObject.mapped === false))
            return;

        Hyprland.dispatch("hl.dsp.focus({ window = \"address:" + address + "\" })");
    }

    function closeAt(i) {
        if (i < 0 || i >= sw.count)
            return ;

        Hyprland.dispatch("hl.dsp.window.close({ window = \"address:" + rows.get(i).address + "\" })");
    }

    function windowClosed(address) {
        const closed = sw.norm(address);
        PreviewSources.close(closed);
        delete sw.stamps[closed];
        if (focusLater.address === closed) {
            focusLater.stop();
            focusLater.address = "";
        }
        // Detach capture bindings now; prune delegates after this event returns.
        Qt.callLater(sw.prune);
    }

    // the order the refresh brings back, moved into place without rebuilding
    function reorder() {
        const have = [];
        for (let i = 0; i < rows.count; i++) have.push(rows.get(i).address)
        const order = sw.ranked().filter((a) => {
            return have.indexOf(a) !== -1;
        });
        if (order.join() === have.join())
            return ;

        const keep = sw.selected();
        for (let i = 0; i < order.length; i++) {
            const j = sw.rowOf(order[i]);
            if (j > i)
                rows.move(j, i, 1);

        }
        // A refresh may change focus-history ranks, but never the chosen window.
        const selected = sw.rowOf(keep);
        sw.index = selected >= 0 ? selected : sw.startIndex();
    }

    // a window closed while the switcher is up leaves it; new ones wait for next time
    function prune() {
        const live = {};
        const all = Monitors.windows;
        for (let i = 0; i < all.length; i++) {
            const address = sw.addr(all[i]);
            if (!PreviewSources.isClosed(address))
                live[address] = true;
        }
        const keep = sw.selected();
        let gone = false;
        for (let i = rows.count - 1; i >= 0; i--) {
            if (!live[rows.get(i).address]) {
                rows.remove(i, 1);
                gone = true;
            }
        }
        if (!gone)
            return ;

        const at = sw.rowOf(keep);
        sw.index = at >= 0 ? at : Math.min(sw.index, Math.max(0, rows.count - 1));
    }

    function pointerMoved(item, mx, my) {
        if (sw.pointerLive)
            return true;

        const p = item.mapToItem(null, mx, my);
        if (sw.pointerAt.x < 0) {
            sw.pointerAt = Qt.point(p.x, p.y);
            return false;
        }
        if (Math.abs(p.x - sw.pointerAt.x) + Math.abs(p.y - sw.pointerAt.y) > 6)
            sw.pointerLive = true;

        return sw.pointerLive;
    }

    function appClass(t) {
        if (!t)
            return "";

        const o = t.lastIpcObject || {};
        return String((t.wayland && t.wayland.appId) || o.class || "");
    }

    function appName(cls) {
        const e = cls !== "" ? DesktopEntries.heuristicLookup(cls) : null;
        return e && e.name ? e.name : cls;
    }

    function iconFor(cls) {
        if (cls === "")
            return "";

        return sw.dockMod ? sw.dockMod.iconForClass(cls) : Quickshell.iconPath(cls, true);
    }

    function ensureVisible() {
        if (!view.interactive)
            return ;

        const top = sw.cellY(sw.index);
        if (top < view.contentY)
            view.contentY = top;
        else if (top + sw.fit.h + Theme.dp(12) > view.contentY + view.height)
            view.contentY = top + sw.fit.h + Theme.dp(12) - view.height;
    }

    onIndexChanged: sw.ensureVisible()
    onVisibleChanged: {
        if (!sw.visible && !sw.open)
            rows.clear();
    }
    screen: sw.onScreen
    visible: (sw.open || sw.reveal > 0.01) && Monitors.surfacesUp
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: sw.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "lucid-switcher"
    BackgroundEffect.blurRegion: Theme.blurAmount > 0 && sw.open ? cardRegion : null

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    ListModel {
        id: rows
    }

    Region {
        id: cardRegion

        readonly property real px: card.x + cardJelly.shiftX
        readonly property real py: card.y + cardJelly.shiftY
        readonly property real pw: card.width * cardJelly.xScale
        readonly property real ph: card.height * cardJelly.yScale

        x: Math.ceil(cardRegion.px - 0.002)
        y: Math.ceil(cardRegion.py - 0.002)
        width: Math.max(0, Math.floor(cardRegion.px + cardRegion.pw + 0.002) - Math.ceil(cardRegion.px - 0.002))
        height: Math.max(0, Math.floor(cardRegion.py + cardRegion.ph + 0.002) - Math.ceil(cardRegion.py - 0.002))
        radius: Theme.shapeXl
    }

    Behavior on reveal {
        NumberAnimation {
            duration: sw.open ? Theme.durFastEffects : Theme.ms(90)
            easing.type: sw.open ? Easing.OutCubic : Easing.InCubic
        }

    }

    Connections {
        function onRawEvent(event) {
            if (event.name === "activewindowv2") {
                const a = sw.norm(event.data);
                if (a !== "" && a !== "0x,") {
                    sw.tick += 1;
                    sw.stamps[a] = sw.tick;
                }
            } else if (event.name === "closewindow") {
                sw.windowClosed(event.data);
            }
        }

        target: Hyprland
    }

    Connections {
        function onValuesChanged() {
            sw.prune();

        }

        target: Hyprland.toplevels
    }

    // the refresh asked for on open has landed by now
    Timer {
        id: settle

        interval: 60
        onTriggered: {
            if (!sw.open)
                return ;

            sw.reorder();
            sw.glide = true;
        }
    }

    // the switcher lets go of the keyboard first, or the focus comes back to it
    Timer {
        id: focusLater

        property string address: ""

        // Check the actual surface state instead of assuming the fade finished.
        interval: 16
        onTriggered: sw.focusSelected()
    }

    IpcHandler {
        // qs ipc call switcher next
        function next(): void {
            sw.step(1);
        }

        function prev(): void {
            sw.step(-1);
        }

        function toggle(): void {
            if (sw.open)
                sw.hide();
            else
                sw.show(false);
        }

        function open(): void {
            if (!sw.open)
                sw.show(false);

        }

        function close(): void {
            sw.hide();
        }

        function status(): string {
            const out = [];
            for (let i = 0; i < rows.count; i++) {
                const a = rows.get(i).address;
                const t = sw.toplevelOf(a);
                out.push({
                    "address": a,
                    "class": sw.appClass(t),
                    "title": t ? String(t.title || "") : "",
                    "workspace": t && t.workspace ? String(t.workspace.name) : ""
                });
            }
            return JSON.stringify({
                "open": sw.open,
                "releaseToSwitch": sw.releaseToSwitch,
                "origin": sw.originAddress,
                "selected": sw.selected(),
                "index": sw.index,
                "windows": out
            });
        }

        target: "switcher"
    }

    Item {
        id: stage

        anchors.fill: parent
        focus: sw.open
        Keys.onReleased: e => sw.releaseKey(e)
        Keys.onPressed: (e) => {
            const shift = (e.modifiers & Qt.ShiftModifier) !== 0;
            switch (e.key) {
            case Qt.Key_Escape:
                sw.hide();
                break;
            case Qt.Key_Backtab:
                sw.move(-1);
                break;
            case Qt.Key_Tab:
                sw.move(shift ? -1 : 1);
                break;
            case Qt.Key_Right:
                sw.move(1);
                break;
            case Qt.Key_Left:
                sw.move(-1);
                break;
            case Qt.Key_Down:
                sw.moveLine(1);
                break;
            case Qt.Key_Up:
                sw.moveLine(-1);
                break;
            case Qt.Key_Home:
                sw.jump(0);
                break;
            case Qt.Key_End:
                sw.jump(sw.count - 1);
                break;
            case Qt.Key_Return:
            case Qt.Key_Enter:
            case Qt.Key_Space:
                sw.commit(sw.index);
                break;
            case Qt.Key_Delete:
                sw.closeAt(sw.index);
                break;
            default:
                return ;
            }
            e.accepted = true;
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.alpha(Theme.cShadow, Theme.blurAmount > 0 ? 0.28 : 0.45)
            opacity: sw.reveal

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onClicked: sw.hide()
            }

        }

        Rectangle {
            id: card

            readonly property real innerW: Math.max(sw.fit.fullW + Theme.dp(12), Theme.dp(520))

            anchors.centerIn: parent
            width: Math.round(card.innerW + sw.pad * 2)
            height: Math.round((sw.count > 0 ? sw.fit.viewH + Theme.dp(12) : Theme.dp(132)) + sw.pad * 2 + sw.footH)
            radius: Theme.shapeXl
            color: Theme.bg
            opacity: sw.reveal
            readonly property bool jellyWobbling: cardJelly.wobbling
            transform: Jelly {
                id: cardJelly

                target: card
                frequency: 3.8
            }

            // clicks between the tiles must not reach the dimmer
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            Flickable {
                id: view

                visible: sw.count > 0
                x: sw.pad + Math.round((card.innerW - sw.fit.fullW - Theme.dp(12)) / 2)
                y: sw.pad
                width: sw.fit.fullW + Theme.dp(12)
                height: sw.fit.viewH + Theme.dp(12)
                contentWidth: view.width
                contentHeight: sw.fit.fullH + Theme.dp(12)
                interactive: view.contentHeight > view.height + 1
                clip: view.interactive
                boundsBehavior: Flickable.StopAtBounds

                Item {
                    id: grid

                    x: Theme.dp(6)
                    y: Theme.dp(6)
                    width: sw.fit.fullW
                    height: sw.fit.fullH
                    transform: Translate {
                        y: (1 - sw.reveal) * 10
                    }

                    Repeater {
                        model: rows

                        delegate: Item {
                            id: tile

                            required property string address
                            required property int index
                            readonly property var toplevel: sw.toplevelOf(tile.address)
                            readonly property var info: tile.toplevel && tile.toplevel.lastIpcObject ? tile.toplevel.lastIpcObject : ({})
                            readonly property string cls: sw.appClass(tile.toplevel)
                            readonly property string label: {
                                const s = tile.toplevel ? String(tile.toplevel.title || tile.info.title || "") : "";
                                return s !== "" ? s : sw.appName(tile.cls);
                            }
                            readonly property string iconSource: sw.iconFor(tile.cls)
                            readonly property var ws: tile.toplevel ? tile.toplevel.workspace : null
                            readonly property string wsName: tile.ws ? String(tile.ws.name || "") : ""
                            readonly property bool special: tile.wsName.indexOf("special:") === 0
                            readonly property bool here: tile.ws !== null && tile.ws === Hyprland.focusedWorkspace
                            readonly property bool isSelected: sw.index === tile.index
                            readonly property int captureMode: sw.previewMode(tile.y, tile.height, tile.isSelected)
                            readonly property real aspect: {
                                const s = tile.info.size;
                                return s && s.length === 2 && s[0] > 0 && s[1] > 0 ? s[0] / s[1] : 1.6;
                            }

                            x: sw.cellX(tile.index)
                            y: sw.cellY(tile.index)
                            width: sw.fit.w
                            height: sw.fit.h
                            // the pick wobbles as it lands on each card
                            onIsSelectedChanged: {
                                if (tile.isSelected && sw.open)
                                    thumbJelly.kick(0.07);

                            }

                            MouseArea {
                                id: tap

                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onPositionChanged: (mouse) => {
                                    if (sw.pointerMoved(tap, mouse.x, mouse.y) && sw.index !== tile.index) {
                                        sw.moved = true;
                                        sw.index = tile.index;
                                    }
                                }
                                onClicked: (mouse) => {
                                    if (mouse.button === Qt.MiddleButton)
                                        sw.closeAt(tile.index);
                                    else
                                        sw.commit(tile.index);
                                }
                            }

                            // the workspace overview's card: the window sits inset, bordered
                            Rectangle {
                                id: thumbCard

                                width: tile.width
                                height: sw.thumbHeight(tile.width)
                                radius: tile.isSelected ? Theme.rad(18) : Theme.rad(12)
                                color: Theme.withBlur(tile.isSelected ? Theme.surfaceHighest : Theme.surfaceHigh)
                                border.color: tile.isSelected ? Theme.primary : "transparent"
                                border.width: tile.isSelected ? 3 : 0
                                scale: tap.pressed ? 0.985 : (tile.isSelected ? 1.03 : 1)
                                readonly property bool jellyWobbling: thumbJelly.wobbling
                                transform: Jelly {
                                    id: thumbJelly

                                    target: thumbCard
                                    frequency: 5
                                }

                                // the window fills it, cropped at the sides or the bottom
                                ClippingRectangle {
                                    id: shot

                                    readonly property bool wide: tile.aspect >= shot.width / shot.height

                                    anchors.fill: parent
                                    anchors.margins: Theme.dp(5)
                                    // concentric with the card, which it sits 5 inside
                                    radius: Math.max(Theme.dp(6), thumbCard.radius - Theme.dp(5))
                                    color: Theme.withBlur(Theme.bgSunken)
                                    border.width: tile.isSelected ? 2 : 1
                                    border.color: tile.isSelected ? Theme.accent : Theme.alpha(Theme.text, 0.25)

                                    WindowPreview {
                                        id: preview

                                        x: Math.round((shot.width - preview.width) / 2)
                                        width: Math.ceil(shot.wide ? shot.height * tile.aspect : shot.width)
                                        height: Math.ceil(shot.wide ? shot.height : shot.width / tile.aspect)
                                        toplevel: tile.toplevel
                                        capturing: tile.captureMode !== 0
                                        live: tile.captureMode === 2
                                        visible: preview.hasContent
                                    }

                                    IconImage {
                                        anchors.centerIn: parent
                                        implicitSize: Math.round(Math.min(Theme.dp(56), shot.height * 0.42))
                                        source: tile.iconSource
                                        visible: !preview.visible && tile.iconSource !== ""
                                    }

                                    Behavior on border.color {
                                        enabled: !Theme.paletteSwap

                                        ColorAnimation {
                                            duration: Theme.barMs(150)
                                        }

                                    }

                                }

                                Rectangle {
                                    id: chip

                                    x: shot.width >= chip.width + Theme.dp(12) ? shot.x + Theme.dp(6) : Math.round(shot.x + (shot.width - chip.width) / 2)
                                    y: shot.y + shot.height - chip.height - Theme.dp(6)
                                    visible: tile.ws !== null
                                    height: Theme.dp(22)
                                    radius: Theme.dp(11)
                                    width: chipRow.implicitWidth + Theme.dp(14)
                                    color: tile.here ? Theme.primary : Theme.alpha(Theme.surfaceHighest, 0.92)

                                    Row {
                                        id: chipRow

                                        anchors.centerIn: parent
                                        spacing: Theme.dp(4)

                                        Icon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: tile.special
                                            name: tile.special ? Specials.glyph(tile.wsName) : ""
                                            size: Theme.dp(14)
                                            fill: 1
                                            color: tile.here ? Theme.fgPrimary : Theme.subtext
                                        }

                                        LText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            role: "labelSmall"
                                            tabular: true
                                            color: tile.here ? Theme.fgPrimary : Theme.text
                                            text: tile.special ? Specials.label(tile.wsName) : (tile.ws ? I18n.tr("Workspace %1", tile.ws.id) : "")
                                        }

                                    }

                                }

                                IconButton {
                                    anchors.top: shot.top
                                    anchors.right: shot.right
                                    anchors.margins: Theme.dp(6)
                                    visible: tile.isSelected
                                    variant: "tonal"
                                    size: "xs"
                                    icon: "close"
                                    onClicked: sw.closeAt(tile.index)
                                }

                                Behavior on radius {
                                    NumberAnimation {
                                        duration: Theme.durDefaultSpatial
                                        easing.type: Easing.Bezier
                                        easing.bezierCurve: Theme.curveDefaultSpatial
                                    }

                                }

                                Behavior on color {
                                    enabled: !Theme.paletteSwap

                                    ColorAnimation {
                                        duration: Theme.barMs(150)
                                    }

                                }

                                Behavior on border.color {
                                    enabled: !Theme.paletteSwap

                                    ColorAnimation {
                                        duration: Theme.barMs(150)
                                    }

                                }

                                Behavior on scale {
                                    NumberAnimation {
                                        duration: Theme.barMs(150)
                                        easing.type: Easing.OutCubic
                                    }

                                }

                            }

                            TextMetrics {
                                id: captionMetrics

                                font: captionText.font
                                text: tile.label
                            }

                            Row {
                                anchors.top: thumbCard.bottom
                                anchors.topMargin: Theme.dp(8)
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: Theme.dp(6)

                                Item {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Theme.dp(16)
                                    height: Theme.dp(16)

                                    IconImage {
                                        anchors.fill: parent
                                        source: tile.iconSource
                                        visible: tile.iconSource !== ""
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        visible: tile.iconSource === ""
                                        name: "select_window"
                                        size: Theme.dp(16)
                                        color: tile.isSelected ? Theme.primary : Theme.subtext
                                    }

                                }

                                LText {
                                    id: captionText

                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(Math.ceil(captionMetrics.advanceWidth) + 1, tile.width - Theme.dp(22))
                                    size: Theme.dp(13)
                                    weight: tile.isSelected ? 620 : 480
                                    color: tile.isSelected ? Theme.primary : Theme.subtext
                                    elide: Text.ElideRight
                                    text: tile.label

                                    Behavior on color {
                                        enabled: !Theme.paletteSwap

                                        ColorAnimation {
                                            duration: Theme.barMs(150)
                                        }

                                    }

                                }

                            }

                            Behavior on x {
                                enabled: sw.glide

                                NumberAnimation {
                                    duration: Theme.durFastSpatial
                                    easing.type: Easing.Bezier
                                    easing.bezierCurve: Theme.curveDefaultSpatial
                                }

                            }

                            Behavior on y {
                                enabled: sw.glide

                                NumberAnimation {
                                    duration: Theme.durFastSpatial
                                    easing.type: Easing.Bezier
                                    easing.bezierCurve: Theme.curveDefaultSpatial
                                }

                            }

                        }

                    }

                }

            }

            Column {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -sw.footH / 2
                visible: sw.count === 0
                spacing: Theme.dp(8)

                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: "select_window"
                    size: Theme.dp(36)
                    color: Theme.subtext
                }

                LText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    role: "titleMedium"
                    color: Theme.subtext
                    text: I18n.tr("No windows open")
                }

            }

            Item {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: sw.pad + Theme.dp(8)
                anchors.rightMargin: sw.pad + Theme.dp(8)
                height: sw.footH + sw.pad / 2

                Row {
                    id: countRow

                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -sw.pad / 4
                    spacing: Theme.dp(6)

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "select_window"
                        size: Theme.dp(16)
                        color: Theme.subtext
                    }

                    LText {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "labelMedium"
                        color: Theme.subtext
                        text: sw.count === 1 ? I18n.tr("1 window") : I18n.tr("%1 windows", sw.count)
                    }

                }

                LText {
                    anchors.right: parent.right
                    anchors.left: countRow.right
                    anchors.leftMargin: Theme.dp(16)
                    anchors.verticalCenter: countRow.verticalCenter
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideLeft
                    role: "labelMedium"
                    color: Theme.subtextDim
                    text: sw.count > 0 ? (sw.releaseToSwitch ? I18n.tr("Tab to move  ·  Release Alt to switch  ·  Del to close  ·  Esc to cancel") : I18n.tr("Tab to move  ·  Enter to switch  ·  Del to close  ·  Esc to cancel")) : I18n.tr("Esc to close")
                }

            }

        }

    }

}
