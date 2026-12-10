import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs
import qs.lucidui
import "Markdown.js" as Md

// a markdown file open on the desk. its name is the file's, edited in the
// header; the body is a column of blocks, each one already formatted, so a
// heading looks like a heading while you write it. what you type is written
// back to the .md a moment after you stop, in plain markdown any other editor
// (Obsidian included) reads the same. taking it off the desk leaves the file
Item {
    id: doc

    required property string modelData
    required property string screenName
    required property real fieldW
    required property real fieldH
    required property Item home

    readonly property var entry: Desk.entryOn(doc.screenName, doc.modelData)
    readonly property string path: doc.entry ? doc.entry.path : ""
    readonly property string fileName: doc.path.substring(doc.path.lastIndexOf("/") + 1).replace(/\.md$/i, "")
    readonly property string folder: doc.path.substring(0, doc.path.lastIndexOf("/"))
    readonly property int minW: Theme.dp(380)
    readonly property int minH: Theme.dp(300)
    readonly property bool held: band.pressed || grip.pressed
    readonly property var textKinds: ["p", "h1", "h2", "h3", "bullet", "number", "todo", "quote"]
    readonly property var kinds: [{
        "type": "p",
        "icon": "text_fields",
        "label": I18n.tr("Text")
    }, {
        "type": "h1",
        "icon": "format_h1",
        "label": I18n.tr("Heading 1")
    }, {
        "type": "h2",
        "icon": "format_h2",
        "label": I18n.tr("Heading 2")
    }, {
        "type": "h3",
        "icon": "format_h3",
        "label": I18n.tr("Heading 3")
    }, {
        "type": "bullet",
        "icon": "format_list_bulleted",
        "label": I18n.tr("Bulleted list")
    }, {
        "type": "number",
        "icon": "format_list_numbered",
        "label": I18n.tr("Numbered list")
    }, {
        "type": "todo",
        "icon": "checklist",
        "label": I18n.tr("Tasks")
    }, {
        "type": "quote",
        "icon": "format_quote",
        "label": I18n.tr("Quote")
    }, {
        "type": "code",
        "icon": "code",
        "label": I18n.tr("Code")
    }, {
        "type": "table",
        "icon": "table",
        "label": I18n.tr("Table")
    }, {
        "type": "hr",
        "icon": "horizontal_rule",
        "label": I18n.tr("Divider")
    }]

    property var blocks: []
    property bool ready: false
    property bool dirty: false
    property string lastWritten: ""
    property string saveState: "saved"
    property var focusReq: null
    property string focusedId: ""
    property Item focusedItem: null
    // the kind menu: "" shut, "slash" from a "/" typed on an empty line, "pick" from the toolbar
    property string menuFor: ""
    property string menuMode: ""
    property string menuQuery: ""
    property int menuIndex: 0
    property real menuY: 0
    // the top of the line that opened it, for when the menu has to open above it
    property real menuTop: 0
    readonly property var menuItems: doc.kinds.filter((k) => {
        const q = doc.menuQuery.toLowerCase();
        return q === "" || k.label.toLowerCase().indexOf(q) >= 0 || k.type.indexOf(q) === 0;
    })
    readonly property string focusedType: {
        const b = doc.blockById(doc.focusedId);
        return b ? b.type : "p";
    }
    property real liveX: 0
    property real liveY: 0
    property real liveW: 0
    property real liveH: 0

    signal focusRequested(string id, int pos)
    signal retextRequested(string id, string md)

    function blockById(id) {
        for (let i = 0; i < doc.blocks.length; i++) {
            if (doc.blocks[i].id === id)
                return doc.blocks[i];

        }
        return null;
    }

    function indexOf(id) {
        for (let i = 0; i < doc.blocks.length; i++) {
            if (doc.blocks[i].id === id)
                return i;

        }
        return -1;
    }

    function onlyBlock(id) {
        return doc.blocks.length === 1 && doc.blocks[0].id === id;
    }

    function numberOf(id) {
        const i = doc.indexOf(id);
        const me = doc.blocks[i];
        let n = 1;
        for (let k = i - 1; k >= 0; k--) {
            const b = doc.blocks[k];
            const ind = b.indent || 0;
            if (["bullet", "number", "todo"].indexOf(b.type) < 0 || ind < (me.indent || 0))
                break;

            if (ind === (me.indent || 0)) {
                if (b.type !== "number")
                    break;

                n++;
            }
        }
        return n;
    }

    // a list or table that ends the file still leaves a line to type below it
    function withTail(list) {
        const last = list[list.length - 1];
        if (!last || doc.textKinds.indexOf(last.type) < 0)
            return list.concat([Md.block("p", "")]);

        return list;
    }

    function touched() {
        doc.dirty = true;
        doc.saveState = "pending";
        saveTimer.restart();
    }

    // typing changes only what a block holds; the block's own editor already shows it
    function update(id, changes, typing) {
        const i = doc.indexOf(id);
        if (i < 0)
            return ;

        const next = doc.blocks.slice();
        next[i] = Object.assign({}, next[i], changes);
        doc.blocks = next;
        doc.touched();
    }

    // handed over at once when the block is there; a block still being made
    // picks it up as it completes
    function requestFocus(id, pos) {
        doc.focusReq = {
            "id": id,
            "pos": pos
        };
        doc.focusRequested(id, pos);
    }

    function serveFocus() {
        const r = doc.focusReq;
        if (!r)
            return ;

        doc.focusReq = null;
        doc.focusRequested(r.id, r.pos);
    }

    function insertAfter(id, type, md, extra, focusPos) {
        const i = doc.indexOf(id);
        const b = Md.block(type, md || "", extra || ({}));
        if (type === "table" && !b.rows)
            b.rows = [["", ""], ["", ""]];

        const next = doc.blocks.slice();
        next.splice(i + 1, 0, b);
        doc.blocks = next;
        doc.touched();
        if (focusPos !== undefined)
            doc.requestFocus(b.id, focusPos);

        return b.id;
    }

    function removeBlock(id) {
        const i = doc.indexOf(id);
        if (i < 0)
            return ;

        const next = doc.blocks.slice();
        next.splice(i, 1);
        doc.blocks = doc.withTail(next);
        doc.touched();
        const near = doc.blocks[Math.max(0, i - 1)];
        if (near)
            doc.requestFocus(near.id, -1);

    }

    // what a block becomes; text the block already holds comes along
    function convert(id, type, rest) {
        const b = doc.blockById(id);
        if (!b)
            return ;

        if (doc.textKinds.indexOf(type) >= 0) {
            // the same editor carries on, keys and caret included
            doc.update(id, {
                "type": type,
                "md": rest !== undefined ? rest : b.md
            });
            if (rest !== undefined)
                doc.retextRequested(id, rest);

        } else if (type === "code") {
            doc.update(id, {
                "type": "code",
                "md": rest !== undefined ? rest : Md.unescapeMarks(b.md),
                "lang": ""
            });
            doc.requestFocus(id, 0);
        } else if (type === "hr" || type === "table") {
            const empty = String(rest !== undefined ? rest : b.md).trim() === "" && doc.textKinds.indexOf(b.type) >= 0;
            let at = id;
            if (empty) {
                doc.update(id, {
                    "type": type,
                    "md": "",
                    "rows": type === "table" ? [["", ""], ["", ""]] : undefined
                });
            } else {
                at = doc.insertAfter(id, type, "");
            }
            const after = doc.blocks[doc.indexOf(at) + 1];
            if (!after || doc.textKinds.indexOf(after.type) < 0)
                doc.insertAfter(at, "p", "");

            doc.requestFocus(type === "table" ? at : doc.blocks[doc.indexOf(at) + 1].id, 0);
        }
    }

    // a rough count of what a block shows, to put the cursor where two blocks meet
    function shownLength(md) {
        return Md.unescapeMarks(String(md)).replace(/\[([^\]]*)\]\([^)]*\)/g, "$1").replace(/(\*\*|__|~~|\*|_|`)/g, "").length;
    }

    function backspaceAt(id, md) {
        const b = doc.blockById(id);
        if (!b)
            return ;

        if (b.type !== "p") {
            if ((b.indent || 0) > 0 && ["bullet", "number", "todo"].indexOf(b.type) >= 0)
                doc.update(id, {
                "indent": b.indent - 1
            });
            else
                doc.update(id, {
                "type": "p"
            });
            return ;
        }
        const i = doc.indexOf(id);
        if (i <= 0)
            return ;

        const prev = doc.blocks[i - 1];
        if (prev.type === "hr") {
            const next = doc.blocks.slice();
            next.splice(i - 1, 1);
            doc.blocks = next;
            doc.touched();
            return ;
        }
        if (doc.textKinds.indexOf(prev.type) >= 0) {
            const at = doc.shownLength(prev.md);
            const merged = prev.md + md;
            const next = doc.blocks.slice();
            next[i - 1] = Object.assign({}, prev, {
                "md": merged
            });
            next.splice(i, 1);
            doc.blocks = next;
            doc.touched();
            doc.retextRequested(prev.id, merged);
            doc.requestFocus(prev.id, at);
            return ;
        }
        if (md.trim() === "")
            doc.removeBlock(id);
        else
            doc.requestFocus(prev.id, -1);
    }

    function step(id, dir) {
        let i = doc.indexOf(id) + dir;
        while (i >= 0 && i < doc.blocks.length && doc.blocks[i].type === "hr") i += dir
        if (i < 0 || i >= doc.blocks.length)
            return ;

        doc.requestFocus(doc.blocks[i].id, dir < 0 ? -1 : 0);
    }

    function leaveBelow(id) {
        const i = doc.indexOf(id);
        const next = doc.blocks[i + 1];
        if (next && next.type !== "hr")
            doc.requestFocus(next.id, 0);
        else
            doc.insertAfter(id, "p", "", {}, 0);
    }

    function leave() {
        doc.closeMenu();
        doc.home.forceActiveFocus();
    }

    function focused(id, item) {
        doc.focusedId = id;
        doc.focusedItem = item;
        Desk.raise(doc.screenName, doc.modelData);
    }

    function reveal(item, rect) {
        const p = item.mapToItem(column, rect.x, rect.y);
        const pad = Theme.dp(12);
        if (p.y < body.contentY + pad)
            body.contentY = Math.max(0, p.y - pad);
        else if (p.y + rect.height > body.contentY + body.height - pad)
            body.contentY = Math.min(Math.max(0, body.contentHeight - body.height), p.y + rect.height - body.height + pad);
    }

    function openMenu(id, item, mode) {
        doc.menuFor = id;
        doc.menuMode = mode;
        doc.menuQuery = "";
        doc.menuIndex = 0;
        if (item) {
            const p = item.mapToItem(doc, 0, item.height);
            doc.menuY = p.y + Theme.dp(4);
            doc.menuTop = item.mapToItem(doc, 0, 0).y - Theme.dp(4);
        } else {
            doc.menuY = toolbar.y + toolbar.height + Theme.dp(4);
            doc.menuTop = doc.menuY;
        }
    }

    function closeMenu() {
        doc.menuFor = "";
        doc.menuMode = "";
        doc.menuQuery = "";
    }

    function pick(type) {
        const id = doc.menuFor;
        const mode = doc.menuMode;
        doc.closeMenu();
        if (id === "")
            return ;

        if (mode === "slash") {
            doc.retextRequested(id, "");
            doc.update(id, {
                "md": ""
            });
            doc.convert(id, type, "");
        } else {
            const b = doc.blockById(id);
            if (type === "code" && doc.focusedItem && doc.focusedItem.plain)
                doc.convert(id, "code", doc.focusedItem.plain());
            else if (b && doc.textKinds.indexOf(b.type) < 0 && doc.textKinds.indexOf(type) >= 0)
                doc.insertAfter(id, type, "", {}, 0);
            else
                doc.convert(id, type);
        }
    }

    // the menu takes the arrows, Enter and Esc from the block that opened it
    function menuKey(event) {
        const n = doc.menuItems.length;
        if (event.key === Qt.Key_Down) {
            doc.menuIndex = n > 0 ? (doc.menuIndex + 1) % n : 0;
        } else if (event.key === Qt.Key_Up) {
            doc.menuIndex = n > 0 ? (doc.menuIndex + n - 1) % n : 0;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (n > 0)
                doc.pick(doc.menuItems[Math.min(doc.menuIndex, n - 1)].type);
            else
                doc.closeMenu();
        } else if (event.key === Qt.Key_Escape) {
            doc.closeMenu();
        } else {
            return false;
        }
        event.accepted = true;
        return true;
    }

    function format(what) {
        if (doc.focusedItem && doc.focusedItem.toggle)
            doc.focusedItem.toggle(what);

    }

    function save() {
        saveTimer.stop();
        if (!doc.ready || doc.path === "")
            return ;

        const text = Md.serialize(doc.blocks);
        if (text !== doc.lastWritten) {
            doc.lastWritten = text;
            file.setText(text);
        }
        doc.dirty = false;
        doc.saveState = "saved";
    }

    function rename(title) {
        const clean = String(title).replace(/[\/\x00]/g, "-").trim();
        if (clean === "" || clean === doc.fileName) {
            titleInput.text = doc.fileName;
            return ;
        }
        doc.save();
        renamer.command = ["sh", "-c", 'new="$2/$3.md"; i=2; while [ -e "$new" ]; do new="$2/$3 $i.md"; i=$((i+1)); done; mv -n -- "$1" "$new" && printf %s "$new"', "sh", doc.path, doc.folder, clean];
        renamer.running = true;
    }

    function clampX(v) {
        return Math.max(0, Math.min(doc.fieldW - doc.width, v));
    }

    function clampY(v) {
        return Math.max(0, Math.min(doc.fieldH - doc.height, v));
    }

    visible: doc.entry !== null
    x: doc.held ? doc.liveX : doc.clampX(doc.entry ? doc.entry.x : 0)
    y: doc.held ? doc.liveY : doc.clampY(doc.entry ? doc.entry.y : 0)
    width: grip.pressed ? doc.liveW : Math.max(doc.minW, doc.entry ? doc.entry.w : Theme.dp(560))
    height: grip.pressed ? doc.liveH : Math.max(doc.minH, doc.entry ? doc.entry.h : Theme.dp(620))
    scale: band.pressed ? 1.01 : 1
    opacity: 0
    Component.onCompleted: doc.opacity = 1
    Component.onDestruction: {
        if (doc.dirty)
            doc.save();

    }

    RectangularShadow {
        anchors.fill: sheet
        radius: sheet.radius
        blur: band.pressed ? Theme.dp(30) : Theme.dp(14)
        offset.y: band.pressed ? Theme.dp(12) : Theme.dp(4)
        color: Theme.alpha("#000000", band.pressed ? 0.32 : 0.24)
    }

    Rectangle {
        id: sheet

        anchors.fill: parent
        radius: Theme.rad(18)
        color: Theme.surfaceLow
        border.width: 1
        border.color: Theme.outline
    }

    // the header: hold it to move the document, its name is the file's
    MouseArea {
        id: band

        property real offX: 0
        property real offY: 0

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Theme.dp(52)
        cursorShape: band.pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        preventStealing: true
        onPressed: (mouse) => {
            doc.liveX = doc.x;
            doc.liveY = doc.y;
            band.offX = mouse.x;
            band.offY = mouse.y;
            Desk.raise(doc.screenName, doc.modelData);
        }
        onPositionChanged: (mouse) => {
            if (!band.pressed)
                return ;

            const p = band.mapToItem(doc.home, mouse.x, mouse.y);
            doc.liveX = doc.clampX(p.x - band.offX);
            doc.liveY = doc.clampY(p.y - band.offY);
        }
        onReleased: Desk.setNote(doc.screenName, doc.modelData, {
            "x": Math.round(doc.liveX),
            "y": Math.round(doc.liveY)
        })

        Icon {
            id: docIcon

            x: Theme.dp(18)
            anchors.verticalCenter: parent.verticalCenter
            name: "description"
            size: Theme.dp(20)
            color: Theme.primary
        }

        TextInput {
            id: titleInput

            anchors.left: docIcon.right
            anchors.leftMargin: Theme.dp(10)
            anchors.right: status.left
            anchors.rightMargin: Theme.dp(10)
            anchors.verticalCenter: parent.verticalCenter
            text: doc.fileName
            color: Theme.text
            clip: true
            font.family: Theme.fontFamily
            font.pixelSize: Theme.dp(16)
            font.variableAxes: Theme.axes(Theme.dp(16), 600, 0)
            selectByMouse: true
            selectionColor: Theme.alpha(Theme.primary, 0.35)
            onEditingFinished: doc.rename(titleInput.text)
            Keys.onEscapePressed: {
                titleInput.text = doc.fileName;
                doc.home.forceActiveFocus();
            }
        }

        LText {
            id: status

            anchors.right: shut.left
            anchors.rightMargin: Theme.dp(4)
            anchors.verticalCenter: parent.verticalCenter
            role: "bodySmall"
            color: doc.saveState === "failed" ? Theme.error : Theme.subtext
            text: doc.saveState === "failed" ? I18n.tr("Couldn't save") : (doc.saveState === "pending" ? I18n.tr("Saving…") : I18n.tr("All saved"))
        }

        IconButton {
            id: shut

            anchors.right: parent.right
            anchors.rightMargin: Theme.dp(8)
            anchors.verticalCenter: parent.verticalCenter
            size: "xs"
            icon: "close"
            tooltip: I18n.tr("Take it off the desk (the file stays)")
            onClicked: {
                doc.save();
                Desk.removeNote(doc.screenName, doc.modelData);
            }
        }

    }

    // the kind of the block you are in, by name, and the three marks
    Row {
        id: toolbar

        x: Theme.dp(14)
        y: band.height
        spacing: Theme.dp(4)

        Button {
            variant: "tonal"
            size: "xs"
            icon: (doc.kinds.find((k) => {
                return k.type === doc.focusedType;
            }) || doc.kinds[0]).icon
            text: (doc.kinds.find((k) => {
                return k.type === doc.focusedType;
            }) || doc.kinds[0]).label
            disabled: doc.focusedId === ""
            onClicked: {
                if (doc.menuFor !== "")
                    doc.closeMenu();
                else
                    doc.openMenu(doc.focusedId, null, "pick");
            }
        }

        Item {
            width: Theme.dp(6)
            height: 1
        }

        IconButton {
            size: "xs"
            icon: "format_bold"
            tooltip: I18n.tr("Bold (Ctrl+B)")
            disabled: doc.focusedItem === null
            onClicked: doc.format("bold")
        }

        IconButton {
            size: "xs"
            icon: "format_italic"
            tooltip: I18n.tr("Italic (Ctrl+I)")
            disabled: doc.focusedItem === null
            onClicked: doc.format("italic")
        }

        IconButton {
            size: "xs"
            icon: "format_strikethrough"
            tooltip: I18n.tr("Strikethrough (Ctrl+Shift+X)")
            disabled: doc.focusedItem === null
            onClicked: doc.format("strike")
        }

    }

    Rectangle {
        x: 0
        y: toolbar.y + toolbar.height + Theme.dp(8)
        width: doc.width
        height: 1
        color: Theme.divider
    }

    Flickable {
        id: body

        x: Theme.dp(28)
        y: toolbar.y + toolbar.height + Theme.dp(9)
        width: doc.width - Theme.dp(56)
        height: doc.height - y - Theme.dp(14)
        contentWidth: width
        contentHeight: column.height + Theme.dp(80)
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        // a click below the last block starts a new line there, or goes back to the empty one
        MouseArea {
            width: body.width
            height: Math.max(body.height, body.contentHeight)
            cursorShape: Qt.IBeamCursor
            onClicked: {
                const last = doc.blocks[doc.blocks.length - 1];
                if (!last)
                    return ;

                if (last.type === "p" && String(last.md).trim() === "")
                    doc.requestFocus(last.id, 0);
                else
                    doc.insertAfter(last.id, "p", "", {}, 0);
            }
        }

        Column {
            id: column

            y: Theme.dp(14)
            width: body.width
            spacing: Theme.dp(6)

            Repeater {
                model: ScriptModel {
                    values: doc.blocks.map((b) => {
                        return b.id;
                    })
                }

                delegate: Loader {
                    id: slot

                    required property string modelData
                    // a block's own `doc` property would shadow the id inside its component
                    readonly property var owner: doc
                    readonly property var entry: doc.blockById(slot.modelData)
                    readonly property string kind: !slot.entry ? "" : (doc.textKinds.indexOf(slot.entry.type) >= 0 ? "text" : (slot.entry.type === "front" ? "code" : slot.entry.type))
                    property Component textC: Component {
                        DocText {
                            blockId: slot.modelData
                            doc: slot.owner
                        }
                    }
                    property Component codeC: Component {
                        DocCode {
                            blockId: slot.modelData
                            doc: slot.owner
                        }
                    }
                    property Component tableC: Component {
                        DocTable {
                            blockId: slot.modelData
                            doc: slot.owner
                        }
                    }
                    property Component hrC: Component {
                        Item {
                            implicitHeight: Theme.dp(26)

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 1
                                color: Theme.outlineStrong
                            }

                            HoverHandler {
                                id: hrHover
                            }

                            IconButton {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                size: "xs"
                                icon: "close"
                                tooltip: I18n.tr("Remove the divider")
                                opacity: hrHover.hovered ? 1 : 0
                                onClicked: doc.removeBlock(slot.modelData)
                            }

                        }
                    }

                    width: column.width
                    height: slot.item ? slot.item.implicitHeight : 0
                    sourceComponent: slot.kind === "text" ? slot.textC : (slot.kind === "code" ? slot.codeC : (slot.kind === "table" ? slot.tableC : (slot.kind === "hr" ? slot.hrC : null)))
                }

            }

        }

    }

    // the kinds of block, by name: from the toolbar, or from "/" on an empty line
    Rectangle {
        id: menu

        readonly property real rowH: Theme.dp(38)

        visible: doc.menuFor !== ""
        x: Theme.dp(20)
        y: doc.menuY + height <= doc.height - Theme.dp(10) ? doc.menuY : Math.max(band.height, doc.menuTop - height)
        z: 10
        width: Theme.dp(240)
        height: Math.min(doc.menuItems.length, 8) * menu.rowH + Theme.dp(12) + (doc.menuItems.length === 0 ? Theme.dp(38) : 0)
        radius: Theme.rad(14)
        color: Theme.surfaceContainer
        border.width: 1
        border.color: Theme.outline

        LText {
            visible: doc.menuItems.length === 0
            x: Theme.dp(14)
            y: Theme.dp(16)
            role: "bodyMedium"
            color: Theme.subtext
            text: I18n.tr("No block by that name")
        }

        ListView {
            anchors.fill: parent
            anchors.margins: Theme.dp(6)
            model: doc.menuItems
            clip: true
            currentIndex: doc.menuIndex
            boundsBehavior: Flickable.StopAtBounds

            delegate: Rectangle {
                id: row

                required property var modelData
                required property int index

                width: ListView.view.width
                height: menu.rowH
                radius: Theme.rad(10)
                color: row.index === doc.menuIndex ? Theme.secondaryContainer : "transparent"

                Icon {
                    x: Theme.dp(10)
                    anchors.verticalCenter: parent.verticalCenter
                    name: row.modelData.icon
                    size: Theme.dp(20)
                    color: Theme.text
                }

                LText {
                    x: Theme.dp(42)
                    anchors.verticalCenter: parent.verticalCenter
                    role: "bodyMedium"
                    text: row.modelData.label
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: doc.menuIndex = row.index
                    onClicked: doc.pick(row.modelData.type)
                }

            }

        }

    }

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
            const p = grip.mapToItem(doc.home, mouse.x, mouse.y);
            doc.liveX = doc.x;
            doc.liveY = doc.y;
            grip.startW = doc.width;
            grip.startH = doc.height;
            grip.startX = p.x;
            grip.startY = p.y;
            doc.liveW = doc.width;
            doc.liveH = doc.height;
        }
        onPositionChanged: (mouse) => {
            if (!grip.pressed)
                return ;

            const p = grip.mapToItem(doc.home, mouse.x, mouse.y);
            doc.liveW = Math.max(doc.minW, Math.min(doc.fieldW - doc.x, grip.startW + p.x - grip.startX));
            doc.liveH = Math.max(doc.minH, Math.min(doc.fieldH - doc.y, grip.startH + p.y - grip.startY));
        }
        onReleased: Desk.setNote(doc.screenName, doc.modelData, {
            "w": Math.round(doc.liveW),
            "h": Math.round(doc.liveH)
        })
    }

    FileView {
        id: file

        path: doc.path
        blockLoading: true
        blockWrites: true
        watchChanges: true
        printErrors: false
        onFileChanged: file.reload()
        onLoaded: {
            const text = file.text();
            // our own write coming back, or a change from elsewhere while you type
            if (doc.ready && (text === doc.lastWritten || doc.dirty))
                return ;

            doc.lastWritten = text;
            doc.blocks = doc.withTail(Md.parse(text));
            doc.ready = true;
            if (Desk.freshNote === doc.modelData) {
                Desk.freshNote = "";
                doc.requestFocus(doc.blocks[0].id, -1);
            }
        }
        onLoadFailed: {
            if (!doc.ready) {
                doc.blocks = [Md.block("p", "")];
                doc.ready = true;
            }
        }
        onSaveFailed: doc.saveState = "failed"
    }

    Timer {
        id: saveTimer

        interval: 700
        onTriggered: doc.save()
    }

    Process {
        id: renamer

        stdout: StdioCollector {
            onStreamFinished: {
                const moved = this.text.trim();
                if (moved !== "")
                    Desk.setNote(doc.screenName, doc.modelData, {
                    "path": moved
                });
                else
                    titleInput.text = doc.fileName;
            }
        }

    }

    Behavior on opacity {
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

}
