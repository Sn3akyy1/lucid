import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs

// the popups while the bar is switched off, since its notifications pill is what
// shows them otherwise: the same cards, stacked in the corner the way a
// screenshot's card is. the newest sits by the corner and the older ones above it;
// each slides in from the screen's edge, and a swipe throws it back out
PanelWindow {
    id: corner

    // the screenshot cards, which hold the corner first: these stand above them
    property var shotCards: null

    readonly property bool active: Prefs.loaded && !Prefs.barEnabled && Prefs.barNotifications
    readonly property bool wanted: corner.active && Notifs.popups.length > 0
    // the screenshot card's metrics: 16dp from the edges, 352dp wide
    readonly property int margin: Theme.dp(16)
    readonly property int cardW: Theme.dp(352)
    readonly property int cardRadius: Theme.rad(24)
    // the cards on screen, leaving ones too, for the input and blur regions
    property var slots: []
    readonly property real listY: list.y
    readonly property real listContentY: list.contentY
    // plain flags, set only by the handlers below: mapped a beat before the cards
    // come in, so their slide isn't spent before there is a surface, and a beat
    // after the last has gone, so it can slide away
    property bool up: false
    property bool ready: false
    readonly property real lift: corner.shotCards && corner.shotCards.onScreen && corner.shotCards.screen === corner.screen ? corner.shotCards.implicitHeight - corner.margin : 0
    property real liftShown: corner.lift

    function arrive() {
        linger.stop();
        if (corner.up) {
            corner.ready = true;
            return ;
        }
        corner.up = true;
        settle.restart();
    }

    onWantedChanged: {
        if (corner.wanted)
            corner.arrive();
        else
            linger.restart();
    }
    Component.onCompleted: {
        if (corner.wanted)
            corner.arrive();

    }
    // a pointer resting on a card that goes away would hold every popup forever
    onVisibleChanged: {
        if (!corner.visible)
            Notifs.popupsPaused = false;

    }

    color: "transparent"
    visible: corner.up && Monitors.surfacesUp
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "lucid-notif-card"
    // no keys at rest: on-demand, the cards took them from your window as they
    // popped up. a reply field takes them with its own grab, as the bar's popup does
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // the full height and never resized: a window sized by its cards would be
    // resized on every frame they move
    implicitWidth: corner.cardW + corner.margin * 2
    mask: cardArea
    BackgroundEffect.blurRegion: Theme.blurAmount > 0 ? cardBlur : null

    Behavior on liftShown {
        NumberAnimation {
            duration: Theme.durMedium
            easing.type: Easing.Bezier
            easing.bezierCurve: Theme.easeEmphasizedDecel
        }

    }

    // the reply field's keys: while one is open the cards hold the keyboard, and a
    // click anywhere else lets it go and closes the reply
    HyprlandFocusGrab {
        active: Notifs.replying && corner.visible
        windows: [corner]
        onCleared: Notifs.replyingId = -1
    }

    // unset must leave the choice to hyprland, which null would not
    Binding {
        target: corner
        property: "screen"
        value: Monitors.popupScreen
        when: Monitors.popupScreen !== null
    }

    Timer {
        id: settle

        interval: 60
        onTriggered: corner.ready = corner.wanted
    }

    Timer {
        id: linger

        interval: Theme.durExit + Theme.ms(120)
        onTriggered: {
            if (corner.wanted)
                return ;

            corner.ready = false;
            corner.up = false;
        }
    }

    anchors {
        top: true
        bottom: true
        right: true
    }

    Region {
        id: cardArea

        NotifCornerRegion {
            corner: corner
            at: 0
        }

        NotifCornerRegion {
            corner: corner
            at: 1
        }

        NotifCornerRegion {
            corner: corner
            at: 2
        }

        NotifCornerRegion {
            corner: corner
            at: 3
        }

        NotifCornerRegion {
            corner: corner
            at: 4
        }

        NotifCornerRegion {
            corner: corner
            at: 5
        }

        NotifCornerRegion {
            corner: corner
            at: 6
        }

        NotifCornerRegion {
            corner: corner
            at: 7
        }

    }

    // clipped to the surface: hyprland frosts the whole layer for a region wholly
    // outside it, and a card arrives from past the edge
    Region {
        id: cardBlur

        intersection: Intersection.Intersect

        NotifCornerRegion {
            corner: corner
            at: 0
        }

        NotifCornerRegion {
            corner: corner
            at: 1
        }

        NotifCornerRegion {
            corner: corner
            at: 2
        }

        NotifCornerRegion {
            corner: corner
            at: 3
        }

        NotifCornerRegion {
            corner: corner
            at: 4
        }

        NotifCornerRegion {
            corner: corner
            at: 5
        }

        NotifCornerRegion {
            corner: corner
            at: 6
        }

        NotifCornerRegion {
            corner: corner
            at: 7
        }

    }

    ScriptModel {
        id: cardModel

        values: corner.ready && corner.active ? Notifs.popups : []
    }

    ListView {
        id: list

        x: corner.margin
        width: corner.cardW
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: corner.margin
        anchors.bottomMargin: corner.margin + corner.liftShown
        interactive: false
        spacing: Theme.dp(8)
        verticalLayoutDirection: ListView.BottomToTop
        model: cardModel

        HoverHandler {
            id: stackHover

            onHoveredChanged: Notifs.popupsPaused = stackHover.hovered && corner.visible
        }

        delegate: Item {
            id: slot

            required property var modelData
            required property int index
            // 0 past the screen's edge, 1 in place; the card's own animations and the
            // view's remove drive these, not x and opacity, whose bindings they'd break
            property real enter: 1
            property real fade: 1
            // a move to another place glides from where the card was. the view's own
            // transitions are left out: a card that grows mid-transition (its text
            // laying out) is never put back, and hangs off the screen
            property real glide: 0
            property real lastY: NaN
            property int lastIndex: -1

            function arrive() {
                slot.enter = 0;
                arriveAnim.restart();
            }

            width: list.width
            height: face.height
            // a resize snaps; a new place, or a change while gliding, glides on
            onYChanged: {
                if (!isNaN(slot.lastY) && (slot.index !== slot.lastIndex || glideAnim.running)) {
                    slot.glide = slot.glide + slot.lastY - slot.y;
                    glideAnim.restart();
                }
                slot.lastY = slot.y;
                slot.lastIndex = slot.index;
            }
            Component.onCompleted: corner.slots = corner.slots.concat([face])
            Component.onDestruction: {
                const me = face;
                corner.slots = corner.slots.filter((s) => {
                    return s !== me;
                });
            }

            NumberAnimation {
                id: arriveAnim

                target: slot
                property: "enter"
                to: 1
                duration: Theme.durEnter
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.easeEmphasizedDecel
            }

            NumberAnimation {
                id: glideAnim

                target: slot
                property: "glide"
                to: 0
                duration: Theme.durMedium
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.easeEmphasizedDecel
            }

            NotifPopupCard {
                id: face

                x: Math.round((1 - slot.enter) * (corner.cardW + corner.margin))
                y: Math.round(slot.glide)
                width: parent.width
                opacity: slot.fade
                notification: slot.modelData
                surfaceColor: Theme.bg
                borderColor: Theme.alpha(Theme.text, 0.06)
                radius: corner.cardRadius
                throwSide: "right"
            }

        }

        // in from the edge as a screenshot's card comes, run by the card itself
        add: Transition {
            id: arriving

            ScriptAction {
                script: arriving.ViewTransition.item.arrive()
            }

        }

        // out the same way; a leaving card is never laid out again, so this one
        // can belong to the view
        remove: Transition {
            NumberAnimation {
                property: "enter"
                to: 0
                duration: Theme.durExit
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.easeEmphasizedAccel
            }

            NumberAnimation {
                property: "fade"
                to: 0
                duration: Theme.durExit
                easing.type: Easing.InCubic
            }

        }

    }

}
