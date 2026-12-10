import QtQuick
import qs
import qs.lucidui
import "Markdown.js" as Md

// a table: the first row is the header. each cell is typed straight in, with
// the same bold and italic as a paragraph. Tab walks the cells and adds a row
// past the last one, Enter goes down a row. while a cell has the keys, buttons
// under the table add or take away rows and columns
Item {
    id: blk

    required property string blockId
    required property var doc
    readonly property var entry: blk.doc.blockById(blk.blockId)
    readonly property var rows: blk.entry && blk.entry.rows ? blk.entry.rows : [[""]]
    readonly property int rowCount: blk.rows.length
    readonly property int colCount: blk.rows.length > 0 ? blk.rows[0].length : 1
    readonly property real colW: Math.max(Theme.dp(110), Math.floor(blk.width / blk.colCount))
    property int curR: 0
    property int curC: 0
    readonly property bool active: blk.doc.focusedId === blk.blockId

    signal cellFocus(int r, int c, int pos)

    function setRows(rows, r, c) {
        blk.doc.update(blk.blockId, {
            "rows": rows
        });
        Qt.callLater(() => {
            return blk.cellFocus(r, c, -1);
        });
    }

    function copy() {
        return blk.rows.map((row) => {
            return row.slice();
        });
    }

    function addRow(at) {
        const rows = blk.copy();
        const row = [];
        for (let c = 0; c < blk.colCount; c++) row.push("")
        rows.splice(at, 0, row);
        blk.setRows(rows, at, 0);
    }

    function addCol(at) {
        const rows = blk.copy();
        for (const row of rows) row.splice(at, 0, "")
        blk.setRows(rows, blk.curR, at);
    }

    function dropRow(r) {
        if (blk.rowCount <= 1)
            return blk.doc.removeBlock(blk.blockId);

        const rows = blk.copy();
        rows.splice(r, 1);
        blk.setRows(rows, Math.min(r, rows.length - 1), blk.curC);
    }

    function dropCol(c) {
        if (blk.colCount <= 1)
            return blk.doc.removeBlock(blk.blockId);

        const rows = blk.copy();
        for (const row of rows) row.splice(c, 1)
        blk.setRows(rows, blk.curR, Math.min(c, rows[0].length - 1));
    }

    function move(r, c) {
        if (r < 0)
            return blk.doc.step(blk.blockId, -1);

        if (r >= blk.rowCount)
            return blk.addRow(blk.rowCount);

        blk.cellFocus(r, Math.max(0, Math.min(blk.colCount - 1, c)), -1);
    }

    implicitHeight: grid.height + (tools.visible ? tools.height + Theme.dp(8) : 0) + Theme.dp(4)
    Component.onCompleted: {
        if (blk.doc.focusReq && blk.doc.focusReq.id === blk.blockId)
            Qt.callLater(blk.doc.serveFocus);

    }

    Connections {
        function onFocusRequested(id, pos) {
            if (id === blk.blockId) {
                blk.doc.focusReq = null;
                blk.cellFocus(pos < 0 ? blk.rowCount - 1 : 0, 0, pos);
            }

        }

        target: blk.doc
    }

    Flickable {
        id: grid

        width: blk.width
        height: cells.height
        contentWidth: cells.width
        contentHeight: cells.height
        clip: true
        interactive: cells.width > width
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: cells

            Repeater {
                model: blk.rowCount

                Row {
                    id: rowItem

                    required property int index
                    readonly property int r: rowItem.index

                    Repeater {
                        model: blk.colCount

                        Rectangle {
                            id: cellBox

                            required property int index
                            readonly property int c: cellBox.index

                            width: blk.colW
                            height: Math.max(Theme.dp(36), cellEdit.height + Theme.dp(16))
                            color: rowItem.r === 0 ? Theme.alpha(Theme.primary, 0.1) : "transparent"
                            border.width: 1
                            border.color: Theme.outline

                            TextEdit {
                                id: cellEdit

                                // each block sits in its own focus scope, so focus alone would leave a caret in every one
                                cursorVisible: cellEdit.activeFocus

                                property bool loading: true

                                x: Theme.dp(10)
                                y: Theme.dp(8)
                                width: cellBox.width - Theme.dp(20)
                                textFormat: TextEdit.MarkdownText
                                wrapMode: TextEdit.Wrap
                                color: Theme.text
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.dp(14)
                                font.variableAxes: Theme.axes(Theme.dp(14), rowItem.r === 0 ? 620 : 420, 0)
                                selectByMouse: true
                                selectionColor: Theme.alpha(Theme.primary, 0.35)
                                selectedTextColor: Theme.text
                                Component.onCompleted: {
                                    cellEdit.text = blk.rows[rowItem.r] ? blk.rows[rowItem.r][cellBox.c] || "" : "";
                                    cellEdit.loading = false;
                                }
                                onActiveFocusChanged: {
                                    if (cellEdit.activeFocus) {
                                        blk.curR = rowItem.r;
                                        blk.curC = cellBox.c;
                                        blk.doc.focused(blk.blockId, null);
                                    }
                                }
                                onCursorRectangleChanged: {
                                    if (cellEdit.activeFocus)
                                        blk.doc.reveal(cellEdit, cellEdit.cursorRectangle);

                                }
                                onTextChanged: {
                                    if (cellEdit.loading)
                                        return ;

                                    const rows = blk.copy();
                                    if (rows[rowItem.r]) {
                                        rows[rowItem.r][cellBox.c] = Md.cleanInline(cellEdit.text);
                                        blk.doc.update(blk.blockId, {
                                            "rows": rows
                                        }, true);
                                    }
                                }
                                Keys.onPressed: (event) => {
                                    const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                                    if (ctrl && event.key === Qt.Key_B) {
                                        cellEdit.cursorSelection.font.bold = !cellEdit.cursorSelection.font.bold;
                                        event.accepted = true;
                                    } else if (ctrl && event.key === Qt.Key_I) {
                                        cellEdit.cursorSelection.font.italic = !cellEdit.cursorSelection.font.italic;
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Tab) {
                                        if (cellBox.c + 1 < blk.colCount)
                                            blk.move(rowItem.r, cellBox.c + 1);
                                        else
                                            blk.move(rowItem.r + 1, 0);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Backtab) {
                                        if (cellBox.c > 0)
                                            blk.move(rowItem.r, cellBox.c - 1);
                                        else if (rowItem.r > 0)
                                            blk.move(rowItem.r - 1, blk.colCount - 1);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                        blk.move(rowItem.r + 1, cellBox.c);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Up && cellEdit.cursorRectangle.y < cellEdit.cursorRectangle.height / 2) {
                                        blk.move(rowItem.r - 1, cellBox.c);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Down && cellEdit.cursorRectangle.y + cellEdit.cursorRectangle.height > cellEdit.height - cellEdit.cursorRectangle.height / 2) {
                                        if (rowItem.r + 1 < blk.rowCount)
                                            blk.move(rowItem.r + 1, cellBox.c);
                                        else
                                            blk.doc.leaveBelow(blk.blockId);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Escape) {
                                        blk.doc.leave();
                                        event.accepted = true;
                                    }
                                }

                                Connections {
                                    function onCellFocus(r, c, pos) {
                                        if (r === rowItem.r && c === cellBox.c) {
                                            cellEdit.forceActiveFocus();
                                            cellEdit.cursorPosition = pos < 0 ? cellEdit.length : Math.min(pos, cellEdit.length);
                                        }
                                    }

                                    target: blk
                                }

                                Text {
                                    visible: cellEdit.length === 0 && rowItem.r === 0
                                    text: I18n.tr("Column")
                                    color: Theme.alpha(Theme.subtext, 0.6)
                                    font: cellEdit.font
                                }

                            }

                        }

                    }

                }

            }

        }

    }

    Flow {
        id: tools

        y: grid.height + Theme.dp(8)
        width: blk.width
        spacing: Theme.dp(4)
        visible: blk.active

        Button {
            variant: "text"
            size: "xs"
            icon: "add"
            text: I18n.tr("Row below")
            onClicked: blk.addRow(blk.curR + 1)
        }

        Button {
            variant: "text"
            size: "xs"
            icon: "add"
            text: I18n.tr("Column to the right")
            onClicked: blk.addCol(blk.curC + 1)
        }

        Button {
            variant: "text"
            size: "xs"
            icon: "remove"
            text: I18n.tr("Remove row")
            onClicked: blk.dropRow(blk.curR)
        }

        Button {
            variant: "text"
            size: "xs"
            icon: "remove"
            text: I18n.tr("Remove column")
            onClicked: blk.dropCol(blk.curC)
        }

        Button {
            variant: "text"
            size: "xs"
            danger: true
            icon: "delete"
            text: I18n.tr("Remove table")
            onClicked: blk.doc.removeBlock(blk.blockId)
        }

    }

}
