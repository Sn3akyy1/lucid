import QtQuick
import qs
import qs.lucidui
import "Markdown.js" as Md

// one text block of a document: a paragraph, a heading, a list item, a task or
// a quote, shown already formatted. it keys like a word processor: Enter
// starts the next block, Backspace at the start undoes the block's kind and then
// joins it to the one above, the arrows walk between blocks, Tab nests a list
// item. "# ", "- ", "1. ", "[] ", "> " or "```" typed at the start turn it into
// that block, and "/" on an empty line offers every kind by name
Item {
    id: blk

    required property string blockId
    required property var doc
    readonly property var entry: blk.doc.blockById(blk.blockId)
    readonly property string type: blk.entry ? blk.entry.type : "p"
    readonly property int indent: blk.entry && blk.entry.indent ? blk.entry.indent : 0
    readonly property bool listy: ["bullet", "number", "todo"].indexOf(blk.type) >= 0
    readonly property bool heading: blk.type.charAt(0) === "h"
    readonly property int px: ({
        "h1": Theme.dp(26),
        "h2": Theme.dp(21),
        "h3": Theme.dp(18)
    })[blk.type] || Theme.dp(15)
    readonly property int weight: ({
        "h1": 720,
        "h2": 660,
        "h3": 620
    })[blk.type] || 420
    readonly property real gutter: blk.indent * Theme.dp(22) + (blk.listy ? Theme.dp(26) : (blk.type === "quote" ? Theme.dp(16) : 0))
    property bool loading: true

    function plain() {
        return editor.getText(0, editor.length);
    }

    function clean() {
        return Md.cleanInline(editor.text);
    }

    function setFrom(md) {
        blk.loading = true;
        editor.text = md;
        blk.loading = false;
    }

    function focusAt(pos) {
        editor.forceActiveFocus();
        editor.cursorPosition = pos < 0 ? editor.length : Math.min(pos, editor.length);
    }

    function toggle(what) {
        const f = editor.cursorSelection.font;
        if (what === "bold")
            editor.cursorSelection.font.bold = !f.bold;
        else if (what === "italic")
            editor.cursorSelection.font.italic = !f.italic;
        else if (what === "strike")
            editor.cursorSelection.font.strikeout = !f.strikeout;
    }

    function split() {
        const pos = editor.cursorPosition;
        const empty = blk.plain().trim() === "";
        // an empty item ends the list (or steps out one level) instead of adding another
        if (empty && (blk.listy || blk.type === "quote")) {
            if (blk.indent > 0)
                blk.doc.update(blk.blockId, {
                "indent": blk.indent - 1
            });
            else
                blk.doc.update(blk.blockId, {
                "type": "p"
            });
            return ;
        }
        const left = Md.cleanInline(editor.getFormattedText(0, pos));
        const right = Md.cleanInline(editor.getFormattedText(pos, editor.length));
        blk.setFrom(left);
        blk.doc.update(blk.blockId, {
            "md": left
        }, true);
        const next = blk.listy || blk.type === "quote" ? blk.type : "p";
        blk.doc.insertAfter(blk.blockId, next, right, {
            "indent": blk.indent,
            "checked": false
        }, 0);
    }

    implicitHeight: editor.y + editor.height + (blk.heading ? Theme.dp(4) : Theme.dp(2))
    Component.onCompleted: {
        blk.setFrom(blk.entry ? blk.entry.md : "");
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

        function onRetextRequested(id, md) {
            if (id === blk.blockId) {
                blk.setFrom(md);
                editor.cursorPosition = 0;
            }
        }

        target: blk.doc
    }

    // the mark in the gutter: a dot, the item's number, a box to tick, a quote's bar
    Item {
        x: blk.indent * Theme.dp(22)
        y: editor.y
        width: Theme.dp(22)
        height: Math.round(blk.px * 1.45)
        visible: blk.listy

        LText {
            anchors.centerIn: parent
            visible: blk.type === "bullet"
            text: blk.indent % 2 === 0 ? "•" : "◦"
            size: Theme.dp(18)
            color: Theme.subtext
        }

        LText {
            anchors.right: parent.right
            anchors.rightMargin: Theme.dp(4)
            anchors.verticalCenter: parent.verticalCenter
            visible: blk.type === "number"
            text: blk.doc.numberOf(blk.blockId) + "."
            size: blk.px
            color: Theme.subtext
            tabular: true
        }

        Rectangle {
            anchors.centerIn: parent
            visible: blk.type === "todo"
            width: Theme.dp(16)
            height: Theme.dp(16)
            radius: Theme.dp(4)
            color: blk.entry && blk.entry.checked ? Theme.primary : "transparent"
            border.width: Theme.dp(2)
            border.color: blk.entry && blk.entry.checked ? Theme.primary : Theme.outlineStrong

            Icon {
                anchors.centerIn: parent
                visible: blk.entry && blk.entry.checked === true
                name: "check"
                size: Theme.dp(14)
                color: Theme.fgPrimary
            }

            MouseArea {
                anchors.fill: parent
                anchors.margins: -Theme.dp(6)
                cursorShape: Qt.PointingHandCursor
                onClicked: blk.doc.update(blk.blockId, {
                    "checked": !(blk.entry && blk.entry.checked)
                })
            }

        }

    }

    Rectangle {
        visible: blk.type === "quote"
        x: 0
        y: editor.y + Theme.dp(2)
        width: Theme.dp(3)
        height: editor.height - Theme.dp(4)
        radius: width / 2
        color: Theme.primary
    }

    TextEdit {
        id: editor

        // each block sits in its own focus scope, so focus alone would leave a caret in every one
        cursorVisible: editor.activeFocus

        x: blk.gutter
        y: blk.heading ? Theme.dp(10) : 0
        width: blk.width - blk.gutter
        textFormat: TextEdit.MarkdownText
        wrapMode: TextEdit.Wrap
        color: blk.type === "quote" || (blk.type === "todo" && blk.entry && blk.entry.checked) ? Theme.subtext : Theme.text
        font.family: Theme.fontFamily
        font.pixelSize: blk.px
        font.variableAxes: Theme.axes(blk.px, blk.weight, 0)
        selectByMouse: true
        persistentSelection: true
        selectionColor: Theme.alpha(Theme.primary, 0.35)
        selectedTextColor: Theme.text
        onLinkActivated: (link) => {
            return Qt.openUrlExternally(link);
        }
        onActiveFocusChanged: {
            if (editor.activeFocus) {
                blk.doc.focused(blk.blockId, blk);
                return ;
            }
            // markers typed by hand (**like this**) take effect once you leave the block
            if (Md.hasTypedMarks(editor.text)) {
                const md = Md.unescapeMarks(blk.clean());
                blk.setFrom(md);
                blk.doc.update(blk.blockId, {
                    "md": blk.clean()
                }, true);
            }
        }
        onCursorRectangleChanged: {
            if (editor.activeFocus)
                blk.doc.reveal(editor, editor.cursorRectangle);

        }
        onTextChanged: {
            if (blk.loading)
                return ;

            const text = blk.plain();
            if (blk.type === "p" && text === "/") {
                blk.doc.openMenu(blk.blockId, blk, "slash");
                return ;
            }
            if (blk.doc.menuFor === blk.blockId && blk.doc.menuMode === "slash") {
                if (text.charAt(0) !== "/")
                    blk.doc.closeMenu();
                else
                    blk.doc.menuQuery = text.substring(1);
                return ;
            }
            if (blk.type === "p" && editor.cursorPosition <= 6) {
                const want = Md.shortcutFor(editor.getText(0, editor.cursorPosition));
                if (want !== "") {
                    const rest = editor.getText(editor.cursorPosition, editor.length);
                    blk.setFrom("");
                    blk.doc.convert(blk.blockId, want, rest);
                    return ;
                }
            }
            blk.doc.update(blk.blockId, {
                "md": blk.clean()
            }, true);
        }
        Keys.onPressed: (event) => {
            const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
            if (blk.doc.menuFor === blk.blockId && blk.doc.menuKey(event))
                return ;

            if (ctrl && event.key === Qt.Key_B) {
                blk.toggle("bold");
                event.accepted = true;
            } else if (ctrl && event.key === Qt.Key_I) {
                blk.toggle("italic");
                event.accepted = true;
            } else if (ctrl && (event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_X) {
                blk.toggle("strike");
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                blk.split();
                event.accepted = true;
            } else if (event.key === Qt.Key_Backspace && editor.selectionStart === editor.selectionEnd && editor.cursorPosition === 0) {
                blk.doc.backspaceAt(blk.blockId, blk.clean());
                event.accepted = true;
            } else if (event.key === Qt.Key_Up && editor.cursorRectangle.y < editor.cursorRectangle.height / 2) {
                blk.doc.step(blk.blockId, -1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Down && editor.cursorRectangle.y + editor.cursorRectangle.height > editor.height - editor.cursorRectangle.height / 2) {
                blk.doc.step(blk.blockId, 1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                if (blk.listy)
                    blk.doc.update(blk.blockId, {
                    "indent": Math.max(0, Math.min(4, blk.indent + (event.key === Qt.Key_Backtab ? -1 : 1)))
                });

                event.accepted = true;
            } else if (event.key === Qt.Key_Escape) {
                blk.doc.leave();
                event.accepted = true;
            }
        }

        // an empty document says where to start
        Text {
            visible: editor.length === 0 && (blk.heading || blk.doc.onlyBlock(blk.blockId) || editor.activeFocus)
            text: blk.heading ? I18n.tr("Heading") : (editor.activeFocus ? I18n.tr("Type, or / for a heading, list, table…") : I18n.tr("Start writing…"))
            color: Theme.alpha(Theme.subtext, 0.7)
            font: editor.font
        }

        MouseArea {
            // Ctrl+click follows a link; any other click is the editor's
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: editor.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.IBeamCursor
            onPressed: (mouse) => {
                const link = editor.linkAt(mouse.x, mouse.y);
                mouse.accepted = (mouse.modifiers & Qt.ControlModifier) !== 0 && link !== "";
            }
            onClicked: (mouse) => {
                return Qt.openUrlExternally(editor.linkAt(mouse.x, mouse.y));
            }
        }

    }

}
