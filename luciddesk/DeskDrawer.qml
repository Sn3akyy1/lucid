import QtQuick
import Quickshell
import Quickshell.Io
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
                    title: I18n.tr("Documents")

                    Button {
                        width: parent.width
                        icon: "note_add"
                        text: I18n.tr("New document")
                        disabled: drawer.deskFull
                        onClicked: drawer.newDoc()
                    }

                    LText {
                        visible: drawer.recent.length === 0
                        width: parent.width
                        role: "bodySmall"
                        color: Theme.subtext
                        wrapMode: Text.Wrap
                        text: I18n.tr("No documents in this folder yet. New document starts the first one.")
                    }

                    Column {
                        width: parent.width
                        spacing: Theme.dp(2)

                        Repeater {
                            model: drawer.recent

                            Rectangle {
                                id: docRow

                                required property string modelData
                                readonly property bool onDesk: drawer.isOpen(docRow.modelData)

                                width: parent.width
                                height: Theme.dp(40)
                                radius: Theme.rad(10)
                                color: rowHover.hovered ? Theme.surfaceHigh : "transparent"

                                Icon {
                                    id: rowIcon

                                    x: Theme.dp(8)
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "description"
                                    size: Theme.dp(18)
                                    color: Theme.subtext
                                }

                                LText {
                                    anchors.left: rowIcon.right
                                    anchors.leftMargin: Theme.dp(10)
                                    anchors.right: rowState.left
                                    anchors.rightMargin: Theme.dp(8)
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "bodyMedium"
                                    elide: Text.ElideRight
                                    text: docRow.modelData.substring(docRow.modelData.lastIndexOf("/") + 1).replace(/\.md$/i, "")
                                }

                                LText {
                                    id: rowState

                                    anchors.right: parent.right
                                    anchors.rightMargin: Theme.dp(10)
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "labelSmall"
                                    color: Theme.primary
                                    text: docRow.onDesk ? I18n.tr("On the desk") : I18n.tr("Open")
                                }

                                HoverHandler {
                                    id: rowHover

                                    cursorShape: Qt.PointingHandCursor
                                }

                                TapHandler {
                                    onTapped: drawer.openDoc(docRow.modelData)
                                }

                            }

                        }

                    }

                    Row {
                        width: parent.width
                        spacing: Theme.dp(8)

                        Icon {
                            id: folderIcon

                            anchors.verticalCenter: parent.verticalCenter
                            name: "folder"
                            size: Theme.dp(18)
                            color: Theme.subtext
                        }

                        LText {
                            width: parent.width - folderIcon.width - change.width - Theme.dp(16)
                            anchors.verticalCenter: parent.verticalCenter
                            role: "bodySmall"
                            color: Theme.subtext
                            elide: Text.ElideMiddle
                            text: Desk.notesDir.replace(Quickshell.env("HOME"), "~")
                        }

                        Button {
                            id: change

                            anchors.verticalCenter: parent.verticalCenter
                            variant: "text"
                            size: "xs"
                            text: folderPick.running ? I18n.tr("Choosing…") : I18n.tr("Change…")
                            disabled: folderPick.running
                            onClicked: {
                                folderPick.command = ["python3", Quickshell.shellPath("lucidprefs/pickfile.py"), "--directory", "--title", I18n.tr("Keep documents in"), "--file", Desk.notesDir];
                                folderPick.running = true;
                            }
                        }

                    }

                }

                Section {
                    title: I18n.tr("Tools")

                    Button {
                        width: parent.width
                        variant: "tonal"
                        icon: "screenshot_region"
                        text: Desk.busy === "capture" ? I18n.tr("Pick an area…") : I18n.tr("Capture an area")
                        disabled: Desk.busy !== "" || drawer.deskFull
                        onClicked: {
                            const p = drawer.freeSpot(Theme.dp(420), Theme.dp(260));
                            drawer.open = false;
                            Desk.capture(drawer.screenName, p.x, p.y);
                        }
                    }

                    Button {
                        width: parent.width
                        variant: "tonal"
                        icon: "content_paste"
                        text: I18n.tr("Paste what you copied")
                        disabled: Desk.busy !== "" || drawer.deskFull
                        onClicked: {
                            const p = drawer.freeSpot(Theme.dp(320), Theme.dp(220));
                            Desk.paste(drawer.screenName, p.x, p.y);
                        }
                    }

                    LText {
                        width: parent.width
                        role: "bodySmall"
                        color: Theme.subtext
                        wrapMode: Text.Wrap
                        text: I18n.tr("A picture on the desk can give you its text. In a note, type a sum like 12*3 = and press Enter for the answer; the QR button turns a note into a code for your phone.")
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

                Section {
                    title: I18n.tr("Behind the desk")

                    Slider {
                        width: parent.width
                        height: Theme.dp(36)
                        icon: "visibility"
                        showValue: false
                        value: Desk.seeThrough
                        onMoved: (v) => {
                            return Desk.seeThrough = v;
                        }
                        onReleased: (v) => {
                            Desk.seeThrough = v;
                            Desk.relatchFocused();
                        }
                    }

                    LText {
                        width: parent.width
                        role: "bodySmall"
                        color: Theme.subtext
                        wrapMode: Text.Wrap
                        text: I18n.tr("Slide right to lift the dim and blur and see what is underneath, to trace over it.")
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

    // free room nearest the middle-left, clear of what is on the desk and the drawer
    function freeSpot(w, h) {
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
                if (clear)
                    return Qt.point(x, y);

            }
        }
        const k = notes.length % 8;
        return Qt.point(Theme.dp(48) + k * Theme.dp(28), Math.max(0, Math.min(top + k * Theme.dp(28), drawer.fieldH - h)));
    }

    function addAtFreeSpot(tone) {
        const p = drawer.freeSpot(Theme.dp(220), Theme.dp(200));
        Desk.addNote(drawer.screenName, p.x, p.y, tone);
    }

    function openDoc(path) {
        const p = drawer.freeSpot(Theme.dp(560), Theme.dp(620));
        Desk.addDoc(drawer.screenName, path, p.x, p.y);
    }

    function newDoc() {
        const p = drawer.freeSpot(Theme.dp(560), Theme.dp(620));
        Desk.createDoc(drawer.screenName, p.x, p.y);
    }

    function isOpen(path) {
        return Desk.notesOn(drawer.screenName).some((n) => {
            return n.kind === "doc" && n.path === path;
        });
    }

    function listDocs() {
        lister.command = ["sh", "-c", 'find -L "$1" -maxdepth 2 -type f -iname "*.md" -printf "%T@\t%p\n" 2>/dev/null | sort -rn | head -n 8', "sh", Desk.notesDir];
        lister.running = true;
    }

    property var recent: []

    // listed before it first opens, so the drawer doesn't grow under the pointer
    Component.onCompleted: drawer.listDocs()
    onOpenChanged: {
        if (drawer.open)
            drawer.listDocs();

    }

    Connections {
        function onNotesDirChanged() {
            if (drawer.open)
                drawer.listDocs();

        }

        function onDocMade() {
            if (drawer.open)
                drawer.listDocs();

        }

        target: Desk
    }

    Process {
        id: lister

        stdout: StdioCollector {
            onStreamFinished: {
                drawer.recent = this.text.split("\n").filter((l) => {
                    return l.indexOf("\t") > 0;
                }).map((l) => {
                    return l.substring(l.indexOf("\t") + 1);
                });
            }
        }

    }

    Process {
        id: folderPick

        stdout: StdioCollector {
            onStreamFinished: {
                const dir = this.text.trim();
                if (dir !== "")
                    Prefs.deskNotesFolder = dir;

            }
        }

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
