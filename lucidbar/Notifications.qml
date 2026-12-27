import QtQuick
import QtQuick.Controls.Basic
import Quickshell
import Quickshell.Hyprland._FocusGrab
import qs
import "../lucidnotif"

// the bar's entry point into the notification centre. the state lives in the
// Notifs singleton; popups are their own surface now, so this is the shade.
BarPill {
    id: root

    readonly property bool silenced: Notifs.silenced
    readonly property int notifCount: Notifs.count
    readonly property string badgeDisplayText: root.notifCount > 9 ? "9+" : String(root.notifCount)
    readonly property bool anyCritical: Notifs.criticalCount > 0
    readonly property color badgeColor: root.anyCritical ? Theme.error : Theme.accent
    readonly property color badgeTextColor: root.anyCritical ? Theme.fgError : Theme.fgAccent
    // the look picked on the module's card: a count, or a dot
    lookPref: Prefs.notificationsStyle
    readonly property bool dotFace: root.look === "dot"
    readonly property int horizontalPadding: Theme.barDp(10)
    readonly property real screenW: root.hostWindow ? root.hostWindow.screen.width : 1600
    readonly property real screenH: root.hostWindow ? root.hostWindow.screen.height : 900
    readonly property int maxPanelHeight: Math.min(Theme.dp(560), Math.max(Theme.dp(220), root.screenH - Theme.dp(80)))
    // measured, not guessed, so the list always gets the rest
    readonly property int chromeHeight: headerRow.height + (footerRow.visible ? footerRow.height + mainColumn.spacing : 0) + mainColumn.spacing + Theme.dp(30)
    // the line under the title: what is going on right now
    readonly property string statusLine: {
        if (Notifs.dnd)
            return I18n.tr("Do Not Disturb · %1 waiting", root.notifCount);

        if (Notifs.quietNow)
            return I18n.tr("Quiet hours · %1 waiting", root.notifCount);

        if (root.notifCount === 0)
            return I18n.tr("Nothing waiting");

        const count = root.notifCount === 1 ? I18n.tr("1 notification") : I18n.tr("%1 notifications", root.notifCount);
        return root.appCount > 1 ? count + " · " + I18n.tr("%1 apps", root.appCount) : count;
    }
    readonly property var stackRows: Notifs.rows.filter((r) => {
        return r && r.kind === "group";
    })
    readonly property int appCount: root.stackRows.length
    readonly property bool anyStacks: Prefs.notifGrouping && root.stackRows.some((r) => {
        return r.count > 1;
    })
    readonly property bool anyCollapsed: root.stackRows.some((r) => {
        return r.count > 1 && !r.expanded;
    })

    readonly property var popups: Notifs.popups
    readonly property var topPopup: root.popups.length > 0 ? root.popups[0] : null
    readonly property var restPopups: root.popups.length > 1 ? root.popups.slice(1) : []
    readonly property int popupOverflow: Math.max(0, Notifs.count - root.popups.length)

    shown: Prefs.barHas("notifications")
    compactWidth: compactRow.implicitWidth + root.horizontalPadding * 2
    panelWidth: Math.min(Theme.dp(396), root.screenW - Theme.dp(34))
    panelHeight: Math.min(root.maxPanelHeight, mainColumn.implicitHeight + Theme.dp(30))
    expandedRadius: Theme.shapeXl
    // off on the other bars when there is one on every display
    property bool showsPopups: true

    // the module becomes the newest popup; the older ones stack under it
    altOpen: root.showsPopups && root.shown && root.topPopup !== null && !root.expanded
    altWidth: Math.min(Theme.dp(360), root.screenW - Theme.dp(34))
    altHeight: Math.min(root.maxPanelHeight, topCard.implicitHeight)
    overlayOpen: root.altOpen && (root.restPopups.length > 0 || root.popupOverflow > 0)
    overlayItem: stackSheet
    // the sheet is a card stack plus a narrow pill, not one slab. one region over
    // the lot frosts the gaps and the full width behind the pill, so hand the mask
    // each part instead
    readonly property bool overlayBlurReady: stackSheet.opacity > 0.95
    // the stack's cards, registered by the delegates, so the mask and the blur
    // can follow each card and leave the gaps between them clear
    property var stackSlots: []
    readonly property var overlayRects: {
        const out = [];
        if (!root.overlayOpen)
            return out;

        for (var i = 0; i < root.stackSlots.length; i++) {
            const s = root.stackSlots[i];
            if (!s || s.height <= 0)
                continue;

            out.push({
                "x": stackSheet.x + stackList.x + s.x,
                "y": stackSheet.y + stackList.y + s.y,
                "w": s.width,
                "h": s.height,
                "r": Theme.radiusLg
            });
        }

        if (overflowPill.width > 1 && overflowSlot.height > 1)
            out.push({
                "x": stackSheet.x + overflowSlot.x + overflowPill.x,
                "y": stackSheet.y + overflowSlot.y + overflowPill.y,
                "w": overflowPill.width,
                "h": overflowPill.height,
                "r": overflowPill.height / 2
            });

        return out;
    }

    property var shownPopup: null

    onTopPopupChanged: {
        if (!root.topPopup) {
            // keep the last one on screen while the pill collapses over it
            clearShownTimer.restart();
            return ;
        }
        clearShownTimer.stop();
        root.beginTransition();
        if (!root.shownPopup) {
            root.shownPopup = root.topPopup;
            return ;
        }
        if (root.shownPopup !== root.topPopup)
            popupSwap.restart();

    }
    onExpandedChanged: {
        Notifs.shadeOpen = root.expanded;
        if (root.expanded)
            shadeList.contentY = 0;

    }

    // the popup lives on a layer with no keyboard interactivity, so a reply
    // field in it needs its own grab the way the expanded panel gets one
    HyprlandFocusGrab {
        active: Notifs.replying && !root.expanded
        windows: root.hostWindow ? [root.hostWindow] : []
        onCleared: Notifs.replyingId = -1
    }

    Timer {
        id: clearShownTimer

        interval: Theme.barMs(420)
        onTriggered: root.shownPopup = null
    }

    // out, swap, in — so an expiring popup is seen to leave
    SequentialAnimation {
        id: popupSwap

        ParallelAnimation {
            NumberAnimation {
                target: topCard
                property: "opacity"
                to: 0
                duration: Theme.barMs(110)
                easing.type: Easing.InCubic
            }

            NumberAnimation {
                target: topCard
                property: "swapOffset"
                to: -16
                duration: Theme.barMs(110)
                easing.type: Easing.InCubic
            }

        }

        ScriptAction {
            script: {
                root.shownPopup = root.topPopup;
                topCard.swapOffset = 14;
                root.beginTransition();
            }
        }

        ParallelAnimation {
            NumberAnimation {
                target: topCard
                property: "opacity"
                to: 1
                duration: Theme.barMs(210)
                easing.type: Easing.OutCubic
            }

            NumberAnimation {
                target: topCard
                property: "swapOffset"
                to: 0
                duration: Theme.barMs(210)
                easing.type: Easing.OutCubic
            }

        }

    }

    Connections {
        function onShadeRequested() {
            root.expanded = true;
        }

        function onShadeCloseRequested() {
            root.expanded = false;
        }

        function onShadeToggleRequested() {
            root.expanded = !root.expanded;
        }

        target: Notifs
    }

    compactContent: [

        Row {
            id: compactRow

            anchors.centerIn: parent
            spacing: Theme.barDp(5)

            Item {
                width: Theme.barDp(17)
                height: Theme.barDp(17)
                anchors.verticalCenter: parent.verticalCenter

                NotifIcon {
                    anchors.centerIn: parent
                    size: Theme.barDp(17)
                    path: Notifs.icons.notifications
                    color: Theme.text
                    fill: root.notifCount > 0 ? 1 : 0
                    opacity: root.silenced ? 0 : 1
                    scale: root.silenced ? 0.55 : 1
                    rotation: root.silenced ? -30 : 0
                    visible: opacity > 0.01

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.barMs(220)
                            easing.type: Easing.OutCubic
                        }

                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: Theme.barMs(260)
                            easing.type: Easing.OutBack
                        }

                    }

                    Behavior on rotation {
                        NumberAnimation {
                            duration: Theme.barMs(220)
                            easing.type: Easing.OutCubic
                        }

                    }

                }

                NotifIcon {
                    anchors.centerIn: parent
                    size: Theme.barDp(17)
                    path: Notifs.icons.bedtime
                    color: Theme.accent
                    opacity: root.silenced ? 1 : 0
                    scale: root.silenced ? 1 : 0.55
                    rotation: root.silenced ? 0 : 30
                    visible: opacity > 0.01

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.barMs(220)
                            easing.type: Easing.OutCubic
                        }

                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: Theme.barMs(260)
                            easing.type: Easing.OutBack
                        }

                    }

                    Behavior on rotation {
                        NumberAnimation {
                            duration: Theme.barMs(220)
                            easing.type: Easing.OutCubic
                        }

                    }

                }

                // the dot look: the bell's corner lights while any wait
                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.rightMargin: -Theme.barDp(1)
                    width: Theme.barDp(7)
                    height: Theme.barDp(7)
                    radius: height / 2
                    antialiasing: true
                    color: root.badgeColor
                    opacity: root.dotFace && root.notifCount > 0 ? 1 : 0
                    scale: root.dotFace && root.notifCount > 0 ? 1 : 0.4
                    visible: opacity > 0.01

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.barMs(180)
                            easing.type: Easing.OutCubic
                        }

                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: Theme.barMs(260)
                            easing.type: Easing.OutBack
                        }

                    }

                }

            }

            Rectangle {
                id: badge

                readonly property bool on: root.notifCount > 0 && !root.dotFace

                anchors.verticalCenter: parent.verticalCenter
                height: Theme.barDp(16)
                width: badge.on ? Math.max(Theme.barDp(16), badgeText.implicitWidth + Theme.barDp(8)) : 0
                radius: Theme.barDp(999)
                antialiasing: true
                color: root.badgeColor
                opacity: badge.on ? 1 : 0
                scale: badge.on ? 1 : 0.4
                clip: true

                TextMetrics {
                    id: badgeCap

                    font: badgeText.font
                    text: "7"
                }

                FontMetrics {
                    id: badgeFm

                    font: badgeText.font
                }

                Text {
                    id: badgeText

                    property string displayedText: ""
                    property real morphOffset: 0

                    anchors.horizontalCenter: parent.horizontalCenter
                    // the cap-height box is what should centre, not the line box:
                    // digits sit on the baseline and otherwise ride high
                    y: (badge.height - badgeCap.tightBoundingRect.height) / 2 - badgeCap.tightBoundingRect.y - badgeFm.ascent + badgeText.morphOffset
                    text: badgeText.displayedText
                    color: root.badgeTextColor
                    font.family: Theme.fontFamily
                    font.bold: true
                    font.pixelSize: Theme.barFs(11)
                    font.variableAxes: Theme.axes(Theme.barFs(11), 640, 0)
                    Component.onCompleted: badgeText.displayedText = root.badgeDisplayText
                }

                Connections {
                    function onBadgeDisplayTextChanged() {
                        badgeMorph.restart();
                    }

                    target: root
                }

                // the count rolls over rather than snapping
                SequentialAnimation {
                    id: badgeMorph

                    ParallelAnimation {
                        NumberAnimation {
                            target: badgeText
                            property: "opacity"
                            to: 0
                            duration: Theme.barMs(90)
                            easing.type: Easing.InCubic
                        }

                        NumberAnimation {
                            target: badgeText
                            property: "morphOffset"
                            to: -6
                            duration: Theme.barMs(90)
                            easing.type: Easing.InCubic
                        }

                    }

                    ScriptAction {
                        script: {
                            badgeText.displayedText = root.badgeDisplayText;
                            badgeText.morphOffset = 6;
                        }
                    }

                    ParallelAnimation {
                        NumberAnimation {
                            target: badgeText
                            property: "opacity"
                            to: 1
                            duration: Theme.barMs(140)
                            easing.type: Easing.OutCubic
                        }

                        NumberAnimation {
                            target: badgeText
                            property: "morphOffset"
                            to: 0
                            duration: Theme.barMs(140)
                            easing.type: Easing.OutCubic
                        }

                    }

                }

                // no bounce here, it fights the pop below
                Behavior on width {
                    NumberAnimation {
                        duration: Theme.barMs(160)
                        easing.type: Easing.OutCubic
                    }

                }

                Behavior on color {
                    enabled: !Theme.paletteSwap

                    ColorAnimation {
                        duration: Theme.barMs(220)
                    }

                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.barMs(180)
                    }

                }

                Behavior on scale {
                    NumberAnimation {
                        duration: Theme.barMs(220)
                        easing.type: Easing.OutBack
                    }

                }

            }

        },
        // left click opens the shade through BarPill; this only wants the right
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.RightButton
            onClicked: Notifs.toggleDnd()
        }
    ]

    altContent: [
        NotifPopupCard {
            id: topCard

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            notification: root.shownPopup
        }
    ]

    overlayContent: [
        Item {
            id: stackSheet

            // parked directly off whichever surface the pill is wearing
            readonly property real liveY: root.popupItem ? root.overlayY(root.popupItem.y + root.popupItem.height, 8, stackSheet.height) : 0
            property real heldY: 0

            onLiveYChanged: {
                if (root.overlayOpen)
                    stackSheet.heldY = stackSheet.liveY;

            }
            // the pill's outer edge (the one on the side its group sits against)
            // is its fixed point: anchoring there keeps the sheet still while
            // the pill collapses and slides underneath it
            x: root.popupAlign === "left" ? 0 : (root.popupAlign === "center" ? (root.width - stackSheet.width) / 2 : root.width - stackSheet.width)
            // frozen while fading, or it flies up after the shrinking pill
            y: root.overlayOpen ? stackSheet.liveY : stackSheet.heldY
            width: root.altWidth
            height: stackColumn.implicitHeight
            opacity: root.overlayOpen ? 1 : 0
            visible: opacity > 0.01

            HoverHandler {
                onHoveredChanged: Notifs.popupsPaused = hovered
            }

            // the cards, then what did not fit, going away from the bar: on the
            // bottom edge that is upwards, so the order turns over
            Item {
                id: stackColumn

                readonly property int spacing: Theme.dp(8)
                readonly property real tail: overflowSlot.visible ? stackColumn.spacing + overflowSlot.height : 0

                width: parent.width
                implicitHeight: stackList.height + stackColumn.tail

                ListView {
                    id: stackList

                    y: Prefs.barBottom ? stackColumn.tail : 0
                    width: parent.width
                    height: contentHeight
                    interactive: false
                    spacing: Theme.dp(8)
                    verticalLayoutDirection: Prefs.barBottom ? ListView.BottomToTop : ListView.TopToBottom
                    model: stackModel

                    Behavior on height {
                        NumberAnimation {
                            duration: Theme.barMs(260)
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Theme.easeEmphasizedDecel
                        }

                    }

                    // the view's add and displaced transitions are gone: a card
                    // that grows while one runs is never laid out again, and the
                    // next card lands on top of it. each card fades itself in and
                    // glides to wherever the view puts it instead
                    delegate: Item {
                        id: slot

                        required property var modelData
                        property real lastY: NaN
                        property real glide: 0
                        property real enter: 0

                        width: stackList.width
                        height: stackCard.implicitHeight
                        onYChanged: {
                            if (!isNaN(slot.lastY) && slot.enter > 0) {
                                slot.glide += slot.lastY - slot.y;
                                glideAnim.restart();
                            }
                            slot.lastY = slot.y;
                        }
                        Component.onCompleted: {
                            root.stackSlots = root.stackSlots.concat([slot]);
                            slot.lastY = slot.y;
                            enterAnim.start();
                        }
                        Component.onDestruction: {
                            if (root.stackSlots.indexOf(slot) >= 0) {
                                const me = slot;
                                root.stackSlots = root.stackSlots.filter((s) => {
                                    return s !== me;
                                });
                            }
                        }

                        NotifPopupCard {
                            id: stackCard

                            width: parent.width
                            y: slot.glide + (1 - slot.enter) * (Prefs.barBottom ? Theme.dp(10) : -Theme.dp(10))
                            opacity: slot.enter
                            notification: slot.modelData
                            surfaceColor: Theme.withBlur(Theme.bg)
                        }

                        NumberAnimation {
                            id: enterAnim

                            target: slot
                            property: "enter"
                            from: 0
                            to: 1
                            duration: Theme.barMs(300)
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Theme.easeEmphasizedDecel
                        }

                        NumberAnimation {
                            id: glideAnim

                            target: slot
                            property: "glide"
                            to: 0
                            duration: Theme.barMs(300)
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Theme.easeEmphasizedDecel
                        }

                    }

                    remove: Transition {
                        NumberAnimation {
                            property: "opacity"
                            to: 0
                            duration: Theme.barMs(170)
                            easing.type: Easing.InCubic
                        }

                        NumberAnimation {
                            property: "scale"
                            to: 0.92
                            duration: Theme.barMs(170)
                            easing.type: Easing.InCubic
                        }

                    }

                }

                // whatever the stack could not hold is still in the shade
                Item {
                    id: overflowSlot

                    y: Prefs.barBottom ? 0 : stackList.height + stackColumn.spacing
                    width: parent.width
                    height: root.popupOverflow > 0 ? Theme.dp(26) : 0
                    opacity: root.popupOverflow > 0 ? 1 : 0
                    visible: opacity > 0.01

                    Rectangle {
                        id: overflowPill

                        anchors.centerIn: parent
                        width: overflowRow.implicitWidth + Theme.dp(22)
                        height: Theme.dp(26)
                        radius: height / 2
                        color: overflowArea.containsMouse ? Theme.withBlur(Theme.bgActive) : Theme.withBlur(Theme.bg)

                        Row {
                            id: overflowRow

                            anchors.centerIn: parent
                            spacing: Theme.dp(4)

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: I18n.tr("%1 more", root.popupOverflow)
                                color: Theme.subtext
                                font.family: Theme.fontFamily
                                font.bold: true
                                font.pixelSize: Theme.fs(10)
                                font.variableAxes: Theme.axes(Theme.fs(10), 640, 0)
                            }

                            NotifIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                size: Theme.dp(13)
                                path: Notifs.icons.expand_more
                                color: Theme.subtext
                            }

                        }

                        MouseArea {
                            id: overflowArea

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Notifs.popupClear();
                                root.expanded = true;
                            }
                        }

                        Behavior on color {
                            enabled: !Theme.paletteSwap

                            ColorAnimation {
                                duration: Theme.barMs(120)
                            }

                        }

                    }

                    Behavior on height {
                        NumberAnimation {
                            duration: Theme.barMs(220)
                            easing.type: Easing.OutCubic
                        }

                    }

                }

            }

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.barMs(200)
                }

            }

        }
    ]

    panelContent: [
        Column {
            id: mainColumn

            anchors.fill: parent
            anchors.leftMargin: Theme.dp(14)
            anchors.rightMargin: Theme.dp(14)
            anchors.topMargin: Theme.dp(16)
            anchors.bottomMargin: Theme.dp(14)
            spacing: Theme.dp(12)

            // a proper title, what is going on right now beneath it, and the
            // two switches you reach for most
            Item {
                id: headerRow

                width: parent.width
                height: Theme.dp(46)

                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.dp(4)
                    anchors.right: headButtons.left
                    anchors.rightMargin: Theme.dp(8)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.dp(1)

                    Text {
                        width: parent.width
                        text: I18n.tr("Notifications")
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fs(20)
                        font.variableAxes: Theme.axes(Theme.fs(20), 560, 0)
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: root.statusLine
                        color: (Notifs.dnd || Notifs.quietNow) ? Theme.accent : Theme.subtext
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fs(11)
                        font.variableAxes: Theme.axes(Theme.fs(11), (Notifs.dnd || Notifs.quietNow) ? 560 : 440, 0)
                        elide: Text.ElideRight

                        Behavior on color {
                            enabled: !Theme.paletteSwap

                            ColorAnimation {
                                duration: Theme.barMs(220)
                            }

                        }

                    }

                }

                Row {
                    id: headButtons

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.dp(6)

                    NotifGhostButton {
                        size: Theme.dp(38)
                        iconSize: Theme.dp(19)
                        iconPath: Notifs.icons.bedtime
                        container: Theme.bgHover
                        tint: Theme.text
                        active: Notifs.dnd
                        onClicked: Notifs.toggleDnd()
                    }

                    NotifGhostButton {
                        size: Theme.dp(38)
                        iconSize: Theme.dp(19)
                        iconPath: Notifs.icons.settings
                        container: Theme.bgHover
                        tint: Theme.text
                        onClicked: {
                            root.expanded = false;
                            Notifs.settingsRequested();
                        }
                    }

                }

            }

            // nothing to show: say so properly rather than with a bare line
            Item {
                id: emptyState

                width: parent.width
                height: root.notifCount === 0 ? Theme.dp(196) : 0
                opacity: root.notifCount === 0 ? 1 : 0
                visible: opacity > 0.01
                clip: true

                Column {
                    anchors.centerIn: parent
                    spacing: Theme.dp(14)

                    // a bell on a plain circle, the header buttons' colour
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Theme.dp(72)
                        height: Theme.dp(72)
                        radius: width / 2
                        color: Theme.bgHover

                        NotifIcon {
                            id: emptyGlyph

                            anchors.centerIn: parent
                            size: Theme.dp(32)
                            path: Notifs.dnd ? Notifs.icons.bedtime : Notifs.icons.notifications
                            color: Theme.accent
                            // a bell swings from its top
                            transformOrigin: Item.Top
                        }

                    }

                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: Theme.dp(4)

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: I18n.tr("You're all caught up")
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.weight: Font.DemiBold
                            font.pixelSize: Theme.fs(14)
                            font.variableAxes: Theme.axes(Theme.fs(14), 600, 0)
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Notifs.dnd ? I18n.tr("Notifications are being held back") : I18n.tr("New notifications will show up here")
                            color: Theme.subtext
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fs(11)
                            font.variableAxes: Theme.axes(Theme.fs(11), 420, 0)
                        }

                    }

                }

                // the bell rings once each time the empty shade opens
                SequentialAnimation {
                    id: emptySettle

                    PropertyAction {
                        target: emptyGlyph
                        property: "rotation"
                        value: -24
                    }

                    NumberAnimation {
                        target: emptyGlyph
                        property: "rotation"
                        to: 0
                        duration: Theme.barMs(900)
                        easing.type: Easing.OutElastic
                        easing.amplitude: 1
                        easing.period: 0.32
                    }

                }

                Connections {
                    function onExpandedChanged() {
                        if (root.expanded && root.notifCount === 0)
                            emptySettle.restart();

                    }

                    target: root
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.barMs(200)
                    }

                }

            }

            // a Flickable rather than a ListView: one row here is a whole app
            // group, and an expanded one is far taller than the viewport.
            // ListView virtualises from delegate bounds, so a single huge
            // delegate whose height is also animated leaves its bookkeeping
            // stale and shows empty space. there are only ever a few rows.
            Flickable {
                id: shadeList

                // the gutter the scrollbar lives in, taken out of the panel's
                // right margin so the cards keep even margins either side
                readonly property int gutter: Theme.dp(10)
                readonly property bool scrollable: shadeList.contentHeight > shadeList.height + 1
                readonly property real maxScroll: Math.max(0, shadeList.contentHeight - shadeList.height)

                function clampScroll() {
                    const v = Math.max(0, Math.min(shadeList.maxScroll, shadeList.contentY));
                    // guarded, or the assignment re-enters through onContentYChanged
                    if (Math.abs(v - shadeList.contentY) > 0.01)
                        shadeList.contentY = v;

                }

                // interactive is false, so nothing rebounds contentY on its own
                onContentHeightChanged: Qt.callLater(shadeList.clampScroll)
                onHeightChanged: Qt.callLater(shadeList.clampScroll)
                onContentYChanged: Qt.callLater(shadeList.clampScroll)

                width: parent.width + shadeList.gutter
                visible: root.notifCount > 0
                clip: true
                // the cards swipe sideways, so the list must not fight them
                interactive: false
                contentWidth: shadeList.width
                contentHeight: rowColumn.implicitHeight
                height: Math.max(0, Math.min(contentHeight, root.maxPanelHeight - root.chromeHeight))

                Column {
                    id: rowColumn

                    width: shadeList.width - shadeList.gutter
                    spacing: Theme.dp(8)

                    move: Transition {
                        NumberAnimation {
                            properties: "x,y"
                            duration: Theme.barMs(300)
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Theme.easeEmphasizedDecel
                        }

                        // a move that lands mid-add strands the add's fade
                        NumberAnimation {
                            property: "opacity"
                            to: 1
                            duration: Theme.barMs(200)
                        }

                    }

                    add: Transition {
                        NumberAnimation {
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: Theme.barMs(240)
                            easing.type: Easing.OutCubic
                        }

                    }

                    Repeater {
                        model: shadeModel

                        Item {
                            id: shadeRow

                            required property var modelData
                            required property int index

                            readonly property bool isHeader: shadeRow.modelData && shadeRow.modelData.kind === "header"

                            width: rowColumn.width
                            implicitHeight: shadeRow.isHeader ? (shadeRow.index === 0 ? Theme.dp(20) : Theme.dp(30)) : groupItem.implicitHeight
                            height: shadeRow.implicitHeight

                            // m3 list subheader: the section's name in the accent
                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: Theme.dp(6)
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: Theme.dp(2)
                                visible: shadeRow.isHeader
                                text: shadeRow.isHeader ? shadeRow.modelData.label : ""
                                color: Theme.accent
                                font.family: Theme.fontFamily
                                font.weight: Font.DemiBold
                                font.pixelSize: Theme.fs(12)
                                font.variableAxes: Theme.axes(Theme.fs(12), 620, 0)
                                font.letterSpacing: 0.2
                            }

                            NotifGroup {
                                id: groupItem

                                width: parent.width
                                visible: !shadeRow.isHeader
                                row: shadeRow.isHeader ? null : shadeRow.modelData
                                freshTint: true
                            }

                        }

                    }

                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: (wheel) => {
                        shadeList.contentY = Math.max(0, Math.min(shadeList.maxScroll, shadeList.contentY - (wheel.angleDelta.y / 120) * 90));
                        wheel.accepted = true;
                    }
                }

                ScrollBar.vertical: ScrollBar {
                    policy: shadeList.scrollable ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff

                    contentItem: Rectangle {
                        implicitWidth: Theme.dp(4)
                        radius: width / 2
                        color: Theme.accent
                        opacity: shadeList.scrollable ? 1 : 0

                        Behavior on opacity {
                            NumberAnimation {
                                duration: Theme.barMs(180)
                            }

                        }

                    }

                    background: Item {
                    }

                }

            }

            // the shade's verbs, as pills along the bottom
            Item {
                id: footerRow

                width: parent.width
                height: Theme.dp(38)
                visible: root.notifCount > 0

                NotifPillButton {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.anyStacks
                    label: root.anyCollapsed ? I18n.tr("Expand all") : I18n.tr("Collapse all")
                    iconPath: root.anyCollapsed ? Notifs.icons.expand_more : Notifs.icons.expand_less
                    container: Theme.bgHover
                    ink: Theme.text
                    onClicked: Notifs.expandAll()
                }

                NotifPillButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    label: I18n.tr("Clear all")
                    iconPath: Notifs.icons.clear_all
                    container: Theme.accentContainer
                    ink: Theme.fgAccentContainer
                    enabled: root.notifCount > 0
                    onClicked: Notifs.clearAll()
                }

            }

        }
    ]

    ScriptModel {
        id: shadeModel

        values: Notifs.rows
    }

    ScriptModel {
        id: stackModel

        values: root.restPopups
    }

}
