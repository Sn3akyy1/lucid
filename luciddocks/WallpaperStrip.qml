import QtQuick
import Quickshell.Widgets
import qs
import qs.lucidui

Item {
    id: strip

    property var model: null
    property int heroW: Theme.dp(340)
    property int heroH: Theme.dp(211)
    property int midW: Theme.dp(238)
    property int midH: Theme.dp(148)
    property int smallW: Theme.dp(150)
    property int smallH: Theme.dp(93)
    property int tinyW: Theme.dp(100)
    property int tinyH: Theme.dp(62)
    property int itemGap: Theme.dp(10)
    property int hoveredIndex: -1
    readonly property int hoverGrow: Theme.dp(6)
    property alias currentIndex: view.currentIndex
    // the wallpaper actually in use
    property string appliedPath: ""
    // the Live tab: the same picker over the videos
    property bool live: false
    // the Wallhaven tab: remote rows, so the empty state is a search state
    property bool online: false
    property real stableHeight: height
    readonly property real rowHeight: strip.heroH + Theme.dp(62)
    // the hero card at the screen's own density: every tier is drawn from it
    readonly property size decodeSize: Qt.size(Math.ceil(strip.heroW * Math.max(1, Screen.devicePixelRatio)), Math.ceil(strip.heroH * Math.max(1, Screen.devicePixelRatio)))
    // Settings -> Theme -> Strip: neighbours shown on each side
    readonly property int sides: Prefs.wallpaperStripSides === 3 ? 3 : 2

    property int previewInterval: 300
    property string pendingPreviewPath: ""
    property bool syncing: false
    property int pendingCenterIndex: -1
    // the index a programmatic seat asked for; enforcement can bump
    // currentIndex by a card while the tier widths animate, so the settle
    // pass puts it back once the row has stopped moving
    property int seatedIndex: -1
    // how many times the seat was re-asserted against the view's own
    // reset/enforcement during the current settle; capped so a stubborn
    // view cannot loop forever
    property int seatReasserts: 0
    // a repaired index restarts the tier widths, so the settle pass runs
    // again once they stop; capped so a stubborn view cannot loop forever
    property int settleRepairs: 0
    // the row the next model should open on, as a path rather than an index:
    // an index cannot survive the swap — out-of-range ones reset, and a
    // rescan can renumber the rows before the new cards are built — so the
    // path is looked up in whatever model lands instead
    property var pendingSeatPath: null
    // programmatic index moves (centering, clamps, model swaps) can drift the
    // index by a card or two while the row settles; a drift must never read
    // as the user browsing, or its preview would apply a neighbour wallpaper
    property double previewHoldUntil: 0

    // where the card the user picked sits, as fractions of the window (-1 when
    // it is not known); the "from the chosen card" transition grows from there
    property real originX: -1
    property real originY: -1

    signal chosen(string path)
    signal previewed(string path)

    function noteOrigin(card) {
        if (!card || strip.Window.width <= 0 || strip.Window.height <= 0) {
            strip.originX = -1;
            strip.originY = -1;
            return;
        }
        var p = card.mapToItem(null, card.width / 2, card.height / 2);
        strip.originX = p.x / strip.Window.width;
        strip.originY = p.y / strip.Window.height;
    }

    // arrow keys: one card along, and (for the styles laid out in rows) one row over
    function step(d) {
        if (strip.model) {
            strip.previewHoldUntil = 0;
            strip.seatedIndex = -1;
            view.currentIndex = Math.max(0, Math.min(strip.model.count - 1, view.currentIndex + d));
        }
    }

    function stepVertical(d) {
    }

    function activateCurrent() {
        if (view.currentIndex < 0 || !strip.model)
            return;

        var item = strip.model.get(view.currentIndex);
        if (item) {
            strip.noteOrigin(view.currentItem);
            strip.chosen(item.path);
        }
    }

    function setIndexImmediate(i) {
        strip.syncing = true;
        strip.previewHoldUntil = Date.now() + 700;
        strip.seatReasserts = 0;
        previewThrottle.stop();
        strip.pendingPreviewPath = "";
        view.highlightMoveDuration = 0;
        strip.seatedIndex = i;
        view.currentIndex = i;
        strip.pendingCenterIndex = i;
        Qt.callLater(strip.centerPending);
        restoreAnim.restart();
    }

    // deferred — straight from a delegate handler this crashes mid-incubation
    function relayout() {
        view.forceLayout();
    }

    function centerPending() {
        if (strip.pendingCenterIndex < 0)
            return;

        view.positionViewAtIndex(strip.pendingCenterIndex, ListView.Center);
        strip.pendingCenterIndex = -1;
        strip.settleRepairs = 0;
        // the tier widths animate for ~300ms after an index change, so the
        // first position is computed on cards still resizing; one more once
        // they settle keeps the card dead centre instead of randomly near it
        settleCenter.restart();
    }

    Timer {
        id: settleCenter

        interval: Theme.ms(340)
        onTriggered: {
            strip.previewHoldUntil = Date.now() + 500;
            if (strip.seatedIndex >= 0 && strip.seatedIndex < view.count && view.currentIndex !== strip.seatedIndex && strip.settleRepairs < 2) {
                strip.settleRepairs++;
                view.currentIndex = strip.seatedIndex;
                settleCenter.restart();
                return;
            }
            if (view.currentIndex >= 0)
                view.positionViewAtIndex(view.currentIndex, ListView.Center);
        }
    }

    // the rows trade models under the fade; the seat has to be in place
    // before the new delegates are built, which is this moment
    onModelChanged: {
        if (strip.pendingSeatPath === null || !strip.model)
            return;

        var want = strip.pendingSeatPath;
        strip.pendingSeatPath = null;
        var at = 0;
        for (var i = 0; i < strip.model.count; i++) {
            if (strip.model.get(i).path === want) {
                at = i;
                break;
            }
        }
        strip.previewHoldUntil = Date.now() + 700;
        strip.seatReasserts = 0;
        strip.seatedIndex = at;
        view.currentIndex = at;
    }

    function emitPreview() {
        if (strip.pendingPreviewPath === "")
            return;

        // the transition can grow from the card being previewed
        strip.noteOrigin(view.currentItem);
        strip.previewed(strip.pendingPreviewPath);
        strip.pendingPreviewPath = "";
    }

    Timer {
        id: restoreAnim

        interval: 120
        onTriggered: {
            view.highlightMoveDuration = Theme.ms(260);
            strip.syncing = false;
        }
    }

    Timer {
        id: previewThrottle

        interval: strip.previewInterval
        onTriggered: strip.emitPreview()
    }

    ListView {
        id: view


        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: Math.max(0, (strip.stableHeight - strip.rowHeight) / 2)
        height: strip.heroH + Theme.dp(24)
        orientation: ListView.Horizontal
        spacing: strip.itemGap
        clip: true
        interactive: true
        boundsBehavior: Flickable.StopAtBounds
        model: strip.model
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (view.width - strip.heroW) / 2
        preferredHighlightEnd: (view.width + strip.heroW) / 2
        highlightMoveDuration: Theme.ms(260)
        flickDeceleration: 3000
        visible: count > 0
        cacheBuffer: strip.heroW * 6

        // the model can shrink or swap under the view (a tab switch, a fresh
        // search): an index past the end leaves every card stacked wrong
        onCountChanged: {
            if (count > 0 && (currentIndex < 0 || currentIndex >= count)) {
                strip.previewHoldUntil = Date.now() + 500;
                var seat = strip.seatedIndex >= 0 && strip.seatedIndex < count ? strip.seatedIndex : 0;
                strip.seatedIndex = seat;
                currentIndex = seat;
            }
        }

        onCurrentIndexChanged: {
            // a move outside the hold window is the user browsing: the seat
            // no longer applies, so the settle pass must not pull it back
            if (Date.now() >= strip.previewHoldUntil) {
                strip.seatedIndex = -1;
            } else if (strip.seatedIndex >= 0 && strip.seatedIndex < count
                       && currentIndex !== strip.seatedIndex && strip.seatReasserts < 12) {
                // inside the hold window the view's own model-swap reset and
                // range enforcement can still move the index after the seat
                // landed (to 0, or walking toward the highlight); snap it
                // straight back instead of letting it wander for ~1s
                strip.seatReasserts++;
                view.currentIndex = strip.seatedIndex;
            }

            Qt.callLater(strip.relayout);
            if (strip.syncing || view.currentIndex < 0 || !strip.model)
                return;

            // inside the hold window an index move is the view settling, not
            // the user browsing: no preview, so no stray wallpaper apply
            if (Date.now() < strip.previewHoldUntil) {
                strip.pendingPreviewPath = "";
                previewThrottle.stop();
                return;
            }

            var item = strip.model.get(view.currentIndex);
            if (!item)
                return;

            strip.pendingPreviewPath = item.path;
            previewThrottle.restart();
        }

        add: Transition {
            NumberAnimation {
                properties: "scale"
                from: 0.6
                duration: Theme.durEnter
                easing.type: Easing.OutBack
                easing.overshoot: 1.4
            }

            NumberAnimation {
                properties: "opacity"
                from: 0
                duration: Theme.ms(200)
            }

        }

        delegate: Item {
            id: slot

            required property string path
            required property string name
            required property string thumb
            required property bool temp
            required property bool remote
            required property int index

            readonly property bool isCurrent: view.currentIndex === slot.index
            readonly property bool isApplied: strip.appliedPath !== "" && strip.appliedPath === slot.path
            readonly property bool hovered: cardHover.hovered && stripHover.hovered
            readonly property bool pressed: cardTap.pressed && slot.hovered

            onHoveredChanged: {
                if (slot.hovered)
                    strip.hoveredIndex = slot.index;
                else if (strip.hoveredIndex === slot.index)
                    strip.hoveredIndex = -1;

            }
            readonly property int tier: Math.min(strip.sides, Math.abs(slot.index - view.currentIndex))
            readonly property int targetW: slot.tier === 0 ? strip.heroW : (slot.tier === 1 ? strip.midW : (slot.tier === 2 ? strip.smallW : strip.tinyW))
            readonly property int targetH: slot.tier === 0 ? strip.heroH : (slot.tier === 1 ? strip.midH : (slot.tier === 2 ? strip.smallH : strip.tinyH))

            width: slot.targetW
            height: view.height

            onWidthChanged: Qt.callLater(strip.relayout)

            Behavior on width {
                NumberAnimation {
                    duration: Theme.ms(300)
                    easing.type: Easing.Bezier
                    easing.bezierCurve: Theme.easeEmphasizedDecel
                }

            }

            ClippingRectangle {
                id: card

                anchors.centerIn: parent
                anchors.verticalCenterOffset: slot.hovered ? -Theme.dp(4) : 0
                scale: slot.pressed ? 1 - 4 / card.width : (slot.hovered ? 1 + strip.hoverGrow / card.width : 1)
                width: parent.width
                height: slot.targetH

                Behavior on anchors.verticalCenterOffset {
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
                radius: slot.tier === 0 ? Theme.shapeXlInc : (slot.tier === 1 ? Theme.shapeLgInc : (slot.tier === 2 ? Theme.shapeMd : Theme.shapeSm))
                color: Theme.bgTile
                opacity: (slot.tier === 0 || slot.hovered) ? 1 : (slot.tier === 1 ? 0.78 : (slot.tier === 2 ? 0.5 : 0.36))

                Behavior on height {
                    NumberAnimation {
                        duration: Theme.ms(300)
                        easing.type: Easing.Bezier
                        easing.bezierCurve: Theme.easeEmphasizedDecel
                    }

                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.ms(300)
                    }

                }


                // the small copy decodes in a millisecond, so it is read in step and
                // is up on the card's first frame; an original still waiting for
                // one stays off the gui thread
                Image {
                    anchors.fill: parent
                    // a video has no picture of its own until its thumbnail is cut; asked of
                    // the file, since the model can change tab a moment before strip.live does
                    source: slot.thumb !== "" ? "file://" + slot.thumb : slot.remote || /\.(mp4|webm|mkv|mov|m4v)$/i.test(slot.path) ? "" : "file://" + slot.path
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: slot.thumb === ""
                    cache: true
                    sourceSize: strip.decodeSize
                }

                Rectangle {
                    anchors.fill: parent
                    color: Theme.text
                    opacity: slot.pressed ? Theme.statePressed : (slot.hovered ? Theme.stateHover : 0)

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.durShort
                        }

                    }

                }

            }

            Rectangle {
                anchors.right: card.right
                anchors.top: card.top
                anchors.margins: Theme.dp(10)
                width: Theme.dp(26)
                height: Theme.dp(26)
                radius: width / 2
                color: Theme.accent
                scale: slot.isApplied ? 1 : 0.4

                Behavior on scale {
                    NumberAnimation {
                        duration: Theme.durFastSpatial
                        easing.type: Easing.Bezier
                        easing.bezierCurve: Theme.curveDefaultSpatial
                    }

                }
                opacity: slot.isApplied ? 1 : 0
                visible: opacity > 0.01

                DockGlyph {
                    anchors.centerIn: parent
                    width: Theme.dp(15)
                    height: Theme.dp(15)
                    pathData: DockIcons.check
                    glyphColor: Theme.fgAccent
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.durShort
                    }

                }

            }

            // set from outside the folder, from lumen say: in the strip only while
            // it is the wallpaper, and this says so
            Rectangle {
                anchors.left: card.left
                anchors.top: card.top
                anchors.margins: Theme.dp(10)
                width: Theme.dp(26)
                height: Theme.dp(26)
                radius: width / 2
                color: Theme.secondaryContainer
                visible: slot.temp

                Icon {
                    anchors.centerIn: parent
                    name: "hourglass_top"
                    size: Theme.dp(16)
                    fill: 1
                    color: Theme.fgSecondaryContainer
                }

            }

            HoverHandler {
                id: cardHover

                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                id: cardTap

                onTapped: {
                    if (slot.isCurrent) {
                        strip.noteOrigin(slot);
                        strip.chosen(slot.path);
                    } else {
                        strip.previewHoldUntil = 0;
                        strip.seatedIndex = -1;
                        view.currentIndex = slot.index;
                    }
                }
            }

        }

    }

    HoverHandler {
        id: stripHover
    }

    Item {
        id: caption

        anchors.top: view.bottom
        anchors.topMargin: Theme.dp(12)
        anchors.left: parent.left
        anchors.right: parent.right
        height: Theme.dp(26)
        visible: view.visible

        Row {
            id: capRow

            readonly property int at: strip.hoveredIndex >= 0 ? strip.hoveredIndex : view.currentIndex
            readonly property var entry: strip.model && capRow.at >= 0 && capRow.at < strip.model.count ? strip.model.get(capRow.at) : null

            anchors.centerIn: parent
            spacing: Theme.dp(10)

            LText {
                id: capName

                anchors.verticalCenter: parent.verticalCenter
                role: "titleSmall"
                text: capRow.entry ? capRow.entry.name : ""
                color: Theme.text
                elide: Text.ElideRight
                width: Math.min(capMetrics.width + Theme.dp(2), Math.max(0, strip.width - Theme.dp(220)))

                TextMetrics {
                    id: capMetrics

                    font: capName.font
                    text: capName.text
                }

            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: appliedLabel.implicitWidth + Theme.dp(16)
                height: Theme.dp(22)
                radius: Theme.shapeFull
                color: Theme.accent
                visible: capRow.entry !== null && strip.appliedPath !== "" && strip.appliedPath === capRow.entry.path

                LText {
                    id: appliedLabel

                    anchors.centerIn: parent
                    role: "labelSmall"
                    text: I18n.tr("On the desktop")
                    color: Theme.fgAccent
                }

            }

            LText {
                anchors.verticalCenter: parent.verticalCenter
                role: "labelMedium"
                tabular: true
                text: strip.model && strip.model.count > 0 ? (capRow.at + 1) + " / " + strip.model.count : ""
                color: Theme.subtextDim
            }

        }

    }

    Column {
        id: emptyState

        anchors.top: parent.top
        anchors.topMargin: Math.max(0, (strip.stableHeight - emptyState.implicitHeight) / 2)
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Theme.dp(12)
        visible: !strip.model || strip.model.count === 0

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Theme.dp(58)
            height: Theme.dp(58)
            radius: Theme.shapeXl
            color: Theme.withBlur(Theme.surfaceHigh)

            Icon {
                anchors.centerIn: parent
                name: strip.online ? "public" : strip.live ? "movie" : "wallpaper"
                size: Theme.dp(28)
                color: Theme.primary
            }

        }

        LText {
            anchors.horizontalCenter: parent.horizontalCenter
            role: "titleMedium"
            text: strip.online
                ? (Wallhaven.loading ? I18n.tr("Searching Wallhaven") : (Wallhaven.lastError !== "" ? I18n.tr("Wallhaven search failed") : I18n.tr("No results on Wallhaven")))
                : strip.live ? I18n.tr("No videos in this folder") : I18n.tr("No wallpapers in this folder")
            color: Theme.text
        }

        LText {
            anchors.horizontalCenter: parent.horizontalCenter
            role: "bodyMedium"
            text: strip.online
                ? (Wallhaven.loading ? I18n.tr("Fetching wallpapers from Wallhaven") : (Wallhaven.lastError !== "" ? I18n.tr("Check your connection and try again.") : I18n.tr("Try another search, or clear the field for random wallpapers.")))
                : strip.live ? I18n.tr("Drop mp4, webm or mkv files into the theme's wallpaper folder and they show up here.") : I18n.tr("Drop images into the theme's wallpaper folder and they show up here.")
            color: Theme.subtextDim
        }

    }

}
