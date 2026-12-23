import QtQuick
import QtQuick.Effects
import qs
import qs.lucidui
import "Calc.js" as Calc

// a sticky note on the desk: paper in one of Desk.tones, text you type straight
// in, a band on top to drag it by, a corner to stretch it. it leans a little
// while it sits, the way paper does, and straightens when you pick it up
Item {
    id: note

    required property string modelData
    required property string screenName
    required property real fieldW
    required property real fieldH
    required property Item home

    readonly property var entry: {
        const list = Desk.notesOn(note.screenName);
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === note.modelData)
                return list[i];

        }
        return null;
    }
    readonly property string tone: note.entry ? note.entry.tone : "yellow"
    readonly property color paper: Desk.paper(note.tone)
    readonly property color ink: Desk.ink(note.tone)
    readonly property bool held: band.pressed || grip.pressed
    readonly property bool hovered: hover.hovered || note.held
    readonly property bool editing: editor.activeFocus
    // a lean of its own from its id, the same every time it is drawn
    readonly property real lean: {
        let h = 0;
        for (let i = 0; i < note.modelData.length; i++) h = (h * 31 + note.modelData.charCodeAt(i)) % 997
        return (h / 997) * 5 - 2.5;
    }
    readonly property int minW: Theme.dp(150)
    readonly property int minH: Theme.dp(120)

    // while the band or the corner is held the note runs off the pointer
    property real liveX: 0
    property real liveY: 0
    property real liveW: 0
    property real liveH: 0

    function clampX(v) {
        return Math.max(0, Math.min(note.fieldW - note.width, v));
    }

    function clampY(v) {
        return Math.max(0, Math.min(note.fieldH - note.height, v));
    }

    // only typing is saved: text arriving from the store must never be written back over it
    property bool typed: false

    function commitText() {
        saveText.stop();
        if (!note.typed)
            return ;

        note.typed = false;
        if (note.entry && editor.text !== note.entry.text)
            Desk.setNote(note.screenName, note.modelData, {
                "text": editor.text
            });

    }

    visible: note.entry !== null
    x: note.held ? note.liveX : note.clampX(note.entry ? note.entry.x : 0)
    y: note.held ? note.liveY : note.clampY(note.entry ? note.entry.y : 0)
    width: grip.pressed ? note.liveW : Math.max(note.minW, note.entry ? note.entry.w : 220)
    height: grip.pressed ? note.liveH : Math.max(note.minH, note.entry ? note.entry.h : 200)
    rotation: note.hovered || note.editing ? 0 : note.lean
    scale: band.pressed ? 1.03 : 1
    opacity: 0
    Component.onCompleted: {
        editor.text = note.entry ? note.entry.text : "";
        note.opacity = 1;
        // a note just pulled out of the drawer is ready to be written on
        if (note.entry && note.entry.text === "" && Desk.freshNote === note.modelData) {
            Desk.freshNote = "";
            editor.forceActiveFocus();
        }
    }
    // the stored text only flows in while you are not typing in it
    onEntryChanged: {
        if (note.entry && !editor.activeFocus && editor.text !== note.entry.text)
            editor.text = note.entry.text;

    }

    HoverHandler {
        id: hover
    }

    RectangularShadow {
        anchors.fill: paperBox
        radius: paperBox.radius
        blur: band.pressed ? Theme.dp(26) : Theme.dp(10)
        offset.y: band.pressed ? Theme.dp(12) : Theme.dp(3)
        color: Theme.alpha("#000000", band.pressed ? 0.3 : 0.22)

        Behavior on blur {
            NumberAnimation {
                duration: Theme.durShort
                easing.type: Theme.easeStandard
            }

        }

    }

    Rectangle {
        id: paperBox

        anchors.fill: parent
        radius: Theme.rad(6)
        color: note.paper
    }

    // the band you hold it by; the swatches and the bin only show on hover
    MouseArea {
        id: band

        property real offX: 0
        property real offY: 0

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Theme.dp(34)
        cursorShape: band.pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        preventStealing: true
        onPressed: (mouse) => {
            note.liveX = note.x;
            note.liveY = note.y;
            band.offX = mouse.x;
            band.offY = mouse.y;
            Desk.raise(note.screenName, note.modelData);
        }
        onPositionChanged: (mouse) => {
            if (!band.pressed)
                return ;

            const p = band.mapToItem(note.home, mouse.x, mouse.y);
            note.liveX = note.clampX(p.x - band.offX);
            note.liveY = note.clampY(p.y - band.offY);
        }
        onReleased: {
            Desk.setNote(note.screenName, note.modelData, {
                "x": Math.round(note.liveX),
                "y": Math.round(note.liveY)
            });
        }

        Row {
            anchors.left: parent.left
            anchors.leftMargin: Theme.dp(10)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.dp(6)
            opacity: note.hovered || note.editing ? 1 : 0
            visible: opacity > 0

            Repeater {
                model: Desk.tones

                Rectangle {
                    id: dot

                    required property string modelData

                    width: Theme.dp(16)
                    height: Theme.dp(16)
                    radius: width / 2
                    color: Desk.paper(dot.modelData)
                    border.width: dot.modelData === note.tone ? Theme.dp(2) : 1
                    border.color: dot.modelData === note.tone ? note.ink : Theme.alpha(note.ink, 0.35)

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -Theme.dp(3)
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Desk.setNote(note.screenName, note.modelData, {
                            "tone": dot.modelData
                        })
                    }

                }

            }

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durShort
                }

            }

        }

        // the note as a code a phone camera reads
        IconButton {
            anchors.right: noteClose.left
            anchors.verticalCenter: parent.verticalCenter
            size: "xs"
            icon: "qr_code"
            tooltip: I18n.tr("Show as a QR code, for a phone")
            tintOverride: note.ink
            opacity: (note.hovered || note.editing) && editor.text.trim() !== "" ? 1 : 0
            visible: opacity > 0
            onClicked: {
                note.commitText();
                Desk.makeQr(note.screenName, editor.text.trim(), note.x + note.width + Theme.dp(16), note.y);
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durShort
                }

            }

        }

        IconButton {
            id: noteClose

            anchors.right: parent.right
            anchors.rightMargin: Theme.dp(4)
            anchors.verticalCenter: parent.verticalCenter
            size: "xs"
            icon: "close"
            tooltip: I18n.tr("Remove the note")
            tintOverride: note.ink
            opacity: note.hovered || note.editing ? 1 : 0
            visible: opacity > 0
            onClicked: Desk.removeNote(note.screenName, note.modelData)

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durShort
                }

            }

        }

    }

    Flickable {
        id: scroller

        anchors.fill: parent
        anchors.topMargin: Theme.dp(34)
        anchors.leftMargin: Theme.dp(16)
        anchors.rightMargin: Theme.dp(16)
        anchors.bottomMargin: Theme.dp(18)
        contentWidth: width
        contentHeight: editor.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        TextEdit {
            id: editor

            cursorVisible: editor.activeFocus

            // the whole body takes a click, not just the lines already written
            width: scroller.width
            height: Math.max(editor.implicitHeight, scroller.height)
            color: note.ink
            font.family: Theme.fontFamily
            font.pixelSize: Theme.dp(17)
            font.variableAxes: Theme.axes(Theme.dp(17), 480, 100)
            wrapMode: TextEdit.Wrap
            selectByMouse: true
            persistentSelection: true
            selectionColor: Theme.alpha(note.ink, 0.25)
            selectedTextColor: note.ink
            activeFocusOnTab: true
            onTextChanged: {
                if (editor.activeFocus)
                    note.typed = true;

                if (note.typed && note.entry && editor.text !== note.entry.text)
                    saveText.restart();

            }
            onActiveFocusChanged: {
                if (editor.activeFocus)
                    Desk.raise(note.screenName, note.modelData);
                else
                    note.commitText();
            }
            onCursorRectangleChanged: {
                const r = editor.cursorRectangle;
                if (r.y < scroller.contentY)
                    scroller.contentY = r.y;
                else if (r.y + r.height > scroller.contentY + scroller.height)
                    scroller.contentY = r.y + r.height - scroller.height;
            }
            // "12*3 =" and Enter writes the answer after the sign
            Keys.onReturnPressed: (event) => {
                const before = editor.getText(0, editor.cursorPosition);
                const line = before.substring(before.lastIndexOf("\n") + 1);
                const answer = Calc.answerFor(line);
                if (answer !== "") {
                    const pad = /=\s$/.test(line) ? "" : " ";
                    editor.insert(editor.cursorPosition, pad + answer + "\n");
                } else {
                    event.accepted = false;
                }
            }
            Keys.onEscapePressed: (event) => {
                note.commitText();
                editor.focus = false;
                note.home.forceActiveFocus();
            }

            Text {
                visible: editor.text === "" && !editor.activeFocus
                text: I18n.tr("Write something…")
                color: Theme.alpha(note.ink, 0.55)
                font: editor.font
            }

        }

    }

    // the corner that stretches it
    MouseArea {
        id: grip

        property real startW: 0
        property real startH: 0
        property real startX: 0
        property real startY: 0

        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: Theme.dp(22)
        height: Theme.dp(22)
        cursorShape: Qt.SizeFDiagCursor
        preventStealing: true
        onPressed: (mouse) => {
            const p = grip.mapToItem(note.home, mouse.x, mouse.y);
            note.liveX = note.x;
            note.liveY = note.y;
            grip.startW = note.width;
            grip.startH = note.height;
            grip.startX = p.x;
            grip.startY = p.y;
            note.liveW = note.width;
            note.liveH = note.height;
        }
        onPositionChanged: (mouse) => {
            if (!grip.pressed)
                return ;

            const p = grip.mapToItem(note.home, mouse.x, mouse.y);
            note.liveW = Math.max(note.minW, Math.min(note.fieldW - note.x, grip.startW + p.x - grip.startX));
            note.liveH = Math.max(note.minH, Math.min(note.fieldH - note.y, grip.startH + p.y - grip.startY));
        }
        onReleased: Desk.setNote(note.screenName, note.modelData, {
            "w": Math.round(note.liveW),
            "h": Math.round(note.liveH)
        })

        // two short strokes, the usual mark for a corner you can pull
        Repeater {
            model: 2

            Rectangle {
                required property int index

                x: grip.width - width - Theme.dp(5)
                y: grip.height - Theme.dp(6) - index * Theme.dp(4)
                width: Theme.dp(8 - index * 4)
                height: 1.5
                radius: 1
                rotation: -45
                transformOrigin: Item.Right
                color: Theme.alpha(note.ink, 0.5)
                opacity: note.hovered ? 1 : 0
            }

        }

    }

    Timer {
        id: saveText

        interval: 500
        onTriggered: note.commitText()
    }

    Behavior on rotation {
        NumberAnimation {
            duration: Theme.durShort
            easing.type: Theme.easeStandard
        }

    }

    Behavior on scale {
        NumberAnimation {
            duration: Theme.durQuick
            easing.type: Theme.easeStandard
        }

    }

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.durShort
            easing.type: Theme.easeStandard
        }

    }

}
