import QtQuick
import qs
import qs.lucidui

// the desk's drawer on the right edge. shut, a card peeks out with a note
// tucked behind it, so it reads as something you can pull; open, it holds what
// can go on the desk: notes to stick, and the marker
Item {
    id: drawer

    required property string screenName
    required property real fieldW
    required property real fieldH
    required property real topGap
    required property real bottomGap
    property bool open: false
    // a swatch is being dragged out: the layer draws the note under the pointer
    signal dragStarted(string tone, real x, real y)
    signal dragMoved(real x, real y)
    signal dragEnded(real x, real y)

    readonly property int panelW: Theme.dp(320)
    readonly property int edge: Theme.dp(12)
    readonly property int peek: cardHover.hovered ? Theme.dp(62) : Theme.dp(52)
    readonly property int notes: Desk.notesOn(drawer.screenName).length
    readonly property bool deskFull: Desk.full(drawer.screenName)
    property real reveal: drawer.open ? 1 : 0
    // the box the layer's mask needs, in the layer's coordinates
    readonly property rect hitBox: drawer.reveal > 0.01 ? Qt.rect(panel.x, panel.y, panel.width, panel.height) : Qt.rect(card.x, card.y, card.width, card.height)

    anchors.fill: parent

    // shut: the card that peeks out
    Item {
        id: card

        width: Theme.dp(80)
        height: Theme.dp(104)
        x: drawer.fieldW - drawer.peek * (1 - drawer.reveal) - drawer.reveal * Theme.dp(-20)
        y: Math.round(drawer.fieldH * 0.42 - height / 2)
        opacity: 1 - drawer.reveal
        visible: opacity > 0.01

        // a note tucked behind the card, its corner showing
        Rectangle {
            x: Theme.dp(4)
            y: -Theme.dp(18)
            width: Theme.dp(42)
            height: Theme.dp(40)
            radius: Theme.rad(4)
            rotation: -12
            color: Desk.paper("yellow")
        }

        Rectangle {
            anchors.fill: parent
            radius: Theme.rad(18)
            color: Theme.surfaceContainer
            border.width: 1
            border.color: Theme.outline
        }

        Column {
            x: Math.round((drawer.peek - width) / 2)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.dp(6)

            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: "sticky_note_2"
                size: Theme.dp(22)
                color: Theme.primary
            }

            LText {
                anchors.horizontalCenter: parent.horizontalCenter
                role: "labelMedium"
                text: I18n.tr("Desk")
                color: Theme.text
            }

        }

        HoverHandler {
            id: cardHover

            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            onTapped: drawer.open = true
        }

        Behavior on x {
            enabled: drawer.reveal === 0 || drawer.reveal === 1

            NumberAnimation {
                duration: Theme.durQuick
                easing.type: Theme.easeStandard
            }

        }

    }

    // open: the drawer itself
    Rectangle {
        id: panel

        width: drawer.panelW
        height: Math.min(content.implicitHeight + Theme.dp(40), drawer.fieldH - drawer.topGap - drawer.bottomGap - drawer.edge * 2)
        x: drawer.fieldW - (drawer.panelW + drawer.edge) * drawer.reveal
        y: Math.max(drawer.topGap + drawer.edge, Math.min(drawer.fieldH - drawer.bottomGap - drawer.edge - height, Math.round(drawer.fieldH * 0.42 - height / 2)))
        radius: Theme.rad(28)
        color: Theme.surfaceContainer
        border.width: 1
        border.color: Theme.outline
        visible: drawer.reveal > 0.01
        clip: true

        Flickable {
            anchors.fill: parent
            anchors.margins: Theme.dp(20)
            contentHeight: content.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            Column {
                id: content

                width: parent.width
                spacing: Theme.dp(20)

                Item {
                    width: parent.width
                    height: Math.max(head.implicitHeight, shut.height)

                    Column {
                        id: head

                        anchors.left: parent.left
                        anchors.right: shut.left
                        anchors.rightMargin: Theme.dp(8)
                        spacing: Theme.dp(2)

                        LText {
                            role: "titleLarge"
                            text: I18n.tr("Desk")
                        }

                        LText {
                            width: parent.width
                            role: "bodySmall"
                            color: Theme.subtext
                            wrapMode: Text.Wrap
                            text: I18n.tr("This screen's own (%1)", drawer.screenName)
                        }

                    }

                    IconButton {
                        id: shut

                        anchors.right: parent.right
                        anchors.top: parent.top
                        icon: "chevron_right"
                        tooltip: I18n.tr("Put the drawer away")
                        onClicked: drawer.open = false
                    }

                }

                Section {
                    title: I18n.tr("Notes")

                    Row {
                        spacing: Theme.dp(12)

                        Repeater {
                            model: Desk.tones

                            Item {
                                id: swatch

                                required property string modelData
                                required property int index

                                width: Theme.dp(56)
                                height: Theme.dp(52)
                                opacity: drawer.deskFull ? 0.4 : 1

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.rad(5)
                                    rotation: [-4, 3, -2, 4][swatch.index]
                                    scale: grab.pressed ? 0.95 : (swatchHover.hovered ? 1.06 : 1)
                                    color: Desk.paper(swatch.modelData)
                                    border.width: 1
                                    border.color: Theme.alpha(Desk.ink(swatch.modelData), 0.15)

                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: Theme.durQuick
                                            easing.type: Theme.easeStandard
                                        }

                                    }

                                }

                                HoverHandler {
                                    id: swatchHover

                                    cursorShape: drawer.deskFull ? Qt.ArrowCursor : Qt.OpenHandCursor
                                }

                                // a click sticks one where there is room, a drag where you let go
                                MouseArea {
                                    id: grab

                                    property bool dragging: false
                                    property real sx: 0
                                    property real sy: 0

                                    anchors.fill: parent
                                    enabled: !drawer.deskFull
                                    preventStealing: true
                                    onPressed: (mouse) => {
                                        grab.dragging = false;
                                        grab.sx = mouse.x;
                                        grab.sy = mouse.y;
                                    }
                                    onPositionChanged: (mouse) => {
                                        const p = grab.mapToItem(drawer, mouse.x, mouse.y);
                                        if (!grab.dragging && Math.hypot(mouse.x - grab.sx, mouse.y - grab.sy) > Theme.dp(6)) {
                                            grab.dragging = true;
                                            drawer.dragStarted(swatch.modelData, p.x, p.y);
                                        } else if (grab.dragging) {
                                            drawer.dragMoved(p.x, p.y);
                                        }
                                    }
                                    onReleased: (mouse) => {
                                        const p = grab.mapToItem(drawer, mouse.x, mouse.y);
                                        if (grab.dragging) {
                                            grab.dragging = false;
                                            drawer.dragEnded(p.x, p.y);
                                        } else {
                                            drawer.addAtFreeSpot(swatch.modelData);
                                        }
                                    }
                                }

                            }

                        }

                    }

                    LText {
                        width: parent.width
                        role: "bodySmall"
                        color: Theme.subtext
                        wrapMode: Text.Wrap
                        text: drawer.deskFull ? I18n.tr("The desk is full at %1 notes. Remove one to stick another.", Desk.capacity) : I18n.tr("Click a colour to stick a note, or drag it where you want it.")
                    }

                }

                Section {
                    title: I18n.tr("Marker")

                    Button {
                        width: parent.width
                        icon: "draw"
                        text: I18n.tr("Draw on the desk")
                        onClicked: {
                            drawer.open = false;
                            Desk.drawingOn = drawer.screenName;
                        }
                    }

                    Button {
                        visible: Desk.strokesOn(drawer.screenName).length > 0
                        width: parent.width
                        variant: "tonal"
                        icon: "delete_sweep"
                        text: I18n.tr("Clear the drawing")
                        onClicked: Desk.clearStrokes(drawer.screenName)
                    }

                }

                LText {
                    width: parent.width
                    role: "bodySmall"
                    color: Theme.subtext
                    wrapMode: Text.Wrap
                    text: I18n.tr("Esc puts the drawer away, then the scratchpad. Ctrl+Z brings back what you just removed.")
                }

            }

        }

    }

    // free room nearest the middle-left, clear of other notes and the drawer
    function addAtFreeSpot(tone) {
        const w = Theme.dp(220);
        const h = Theme.dp(200);
        const gap = Theme.dp(18);
        const notes = Desk.notesOn(drawer.screenName);
        const maxX = drawer.fieldW - drawer.panelW - drawer.edge * 2 - w;
        const top = drawer.topGap + Theme.dp(56);
        const maxY = drawer.fieldH - drawer.bottomGap - h - Theme.dp(24);
        const step = Theme.dp(24);
        for (let y = top; y <= maxY; y += step) {
            for (let x = Theme.dp(64); x <= maxX; x += step) {
                let clear = true;
                for (const n of notes) {
                    if (x < n.x + n.w + gap && x + w + gap > n.x && y < n.y + n.h + gap && y + h + gap > n.y) {
                        clear = false;
                        break;
                    }
                }
                if (clear) {
                    Desk.addNote(drawer.screenName, x, y, tone);
                    return ;
                }
            }
        }
        const k = notes.length % 8;
        Desk.addNote(drawer.screenName, Theme.dp(48) + k * Theme.dp(28), top + k * Theme.dp(28), tone);
    }

    component Section: Column {
        id: sec

        property string title: ""

        width: parent ? parent.width : 0
        spacing: Theme.dp(10)

        LText {
            role: "labelMedium"
            weight: 620
            color: Theme.primary
            text: sec.title
        }

    }

    Behavior on reveal {
        NumberAnimation {
            duration: drawer.open ? Theme.durMedium : Theme.durShort
            easing.type: Easing.Bezier
            // the iOS drawer curve: quick to answer, long to settle
            easing.bezierCurve: [0.32, 0.72, 0, 1, 1, 1]
        }

    }

}
