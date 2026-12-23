import QtQuick
import qs
import qs.lucidui

// a code block, typed as plain text in a fixed-width face, or the file's front
// matter (Obsidian's properties), kept exactly as written. Enter is a new line
// here; Enter on an empty last line, or Down at the bottom, steps out
Item {
    id: blk

    required property string blockId
    required property var doc
    readonly property var entry: blk.doc.blockById(blk.blockId)
    readonly property bool front: blk.entry && blk.entry.type === "front"
    property bool loading: true

    function focusAt(pos) {
        editor.forceActiveFocus();
        editor.cursorPosition = pos < 0 ? editor.length : Math.min(pos, editor.length);
    }

    implicitHeight: box.height + (blk.front ? Theme.dp(22) : 0)
    Component.onCompleted: {
        editor.text = blk.entry ? blk.entry.md : "";
        blk.loading = false;
        if (blk.doc.focusReq && blk.doc.focusReq.id === blk.blockId)
            Qt.callLater(blk.doc.serveFocus);

    }

    Connections {
        function onFocusRequested(id, pos) {
            if (id === blk.blockId) {
                blk.doc.focusReq = null;
                blk.focusAt(pos);
            }

        }

        target: blk.doc
    }

    LText {
        visible: blk.front
        role: "labelMedium"
        color: Theme.subtext
        text: I18n.tr("File properties")
    }

    Rectangle {
        id: box

        y: blk.front ? Theme.dp(22) : 0
        width: blk.width
        height: editor.height + Theme.dp(24)
        radius: Theme.rad(10)
        color: Theme.surfaceHighest

        TextEdit {
            id: editor

            // each block sits in its own focus scope, so focus alone would leave a caret in every one
            cursorVisible: editor.activeFocus

            x: Theme.dp(14)
            y: Theme.dp(12)
            width: box.width - Theme.dp(28)
            textFormat: TextEdit.PlainText
            wrapMode: TextEdit.WrapAnywhere
            color: Theme.text
            font.family: "monospace"
            font.pixelSize: Theme.dp(13)
            selectByMouse: true
            persistentSelection: true
            selectionColor: Theme.alpha(Theme.primary, 0.35)
            selectedTextColor: Theme.text
            onActiveFocusChanged: {
                if (editor.activeFocus)
                    blk.doc.focused(blk.blockId, null);

            }
            onCursorRectangleChanged: {
                if (editor.activeFocus)
                    blk.doc.reveal(editor, editor.cursorRectangle);

            }
            onTextChanged: {
                if (!blk.loading)
                    blk.doc.update(blk.blockId, {
                    "md": editor.text
                }, true);

            }
            Keys.onPressed: (event) => {
                const atEnd = editor.cursorPosition === editor.length;
                if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && atEnd && /\n$/.test(editor.text) && !blk.front) {
                    editor.remove(editor.length - 1, editor.length);
                    blk.doc.leaveBelow(blk.blockId);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Backspace && editor.length === 0 && !blk.front) {
                    blk.doc.update(blk.blockId, {
                        "type": "p",
                        "md": ""
                    });
                    event.accepted = true;
                } else if (event.key === Qt.Key_Up && editor.cursorRectangle.y < editor.cursorRectangle.height / 2) {
                    blk.doc.step(blk.blockId, -1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Down && editor.cursorRectangle.y + editor.cursorRectangle.height > editor.height - editor.cursorRectangle.height / 2) {
                    blk.doc.leaveBelow(blk.blockId);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Tab) {
                    editor.insert(editor.cursorPosition, "    ");
                    event.accepted = true;
                } else if (event.key === Qt.Key_Escape) {
                    blk.doc.leave();
                    event.accepted = true;
                }
            }

            Text {
                visible: editor.length === 0
                text: I18n.tr("Code")
                color: Theme.alpha(Theme.subtext, 0.7)
                font: editor.font
            }

        }

    }

}
