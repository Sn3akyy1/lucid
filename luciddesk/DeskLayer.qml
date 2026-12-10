import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.lucidui

// one desk per screen, up whenever that screen shows the scratchpad. it sits
// over the scratchpad's own windows (a layer can't go between them and the
// workspace underneath), so only the notes, the drawer and the marker's tray
// take clicks: everywhere else they fall through to the windows. with the marker
// in the hand the whole screen is paper, windows included
Variants {
    model: Quickshell.screens

    Scope {
        id: unit

        required property var modelData

        PanelWindow {
            id: layer

            readonly property string screenId: unit.modelData ? unit.modelData.name : ""
            readonly property bool drawing: Desk.drawingOn === layer.screenId
            readonly property var notes: Desk.notesOn(layer.screenId)
            property string dragTone: ""
            property point dragAt: Qt.point(0, 0)
            // the removal the Undo pill is offering, while it shows
            property var offered: null

            // a note's box for the mask, with room for its lean
            function noteBox(i) {
                const n = layer.notes[i];
                if (!n)
                    return Qt.rect(0, 0, 0, 0);

                const pad = Theme.dp(8);
                return Qt.rect(Math.max(0, n.x - pad), Math.max(0, n.y - pad), n.w + pad * 2, n.h + pad * 2);
            }

            function dropNote(x, y) {
                const tone = layer.dragTone;
                layer.dragTone = "";
                if (tone === "" || x > drawer.hitBox.x)
                    return ;

                const w = Theme.dp(220);
                const h = Theme.dp(200);
                Desk.addNote(layer.screenId, Math.max(0, Math.min(board.width - w, x - w / 2)), Math.max(0, Math.min(board.height - h, y - Theme.dp(17))), tone);
            }

            screen: unit.modelData
            // out of the way while a region of this screen is picked for a capture
            visible: Desk.shown(layer.screenId) && Desk.capturingOn !== layer.screenId
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "lucid-desk"
            WlrLayershell.keyboardFocus: layer.drawing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
            onVisibleChanged: {
                if (!layer.visible) {
                    drawer.open = false;
                    layer.dragTone = "";
                }
            }
            onDrawingChanged: {
                if (layer.drawing)
                    board.forceActiveFocus();

            }

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Item {
                id: board

                // read from inside a delegate, where the window's own properties don't resolve
                readonly property string screenId: layer.screenId

                anchors.fill: parent
                focus: true
                opacity: layer.visible ? 1 : 0
                Keys.onEscapePressed: {
                    if (layer.drawing)
                        Desk.drawingOn = "";
                    else if (drawer.open)
                        drawer.open = false;
                    else
                        Desk.close();
                }
                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Z && (event.modifiers & Qt.ControlModifier)) {
                        if (layer.drawing)
                            Desk.undoInk(layer.screenId);
                        else
                            Desk.undoRemove();
                        event.accepted = true;
                    }
                }

                Repeater {
                    model: ScriptModel {
                        values: layer.notes.map((n) => {
                            return n.id;
                        })
                    }

                    // a loader per entry, at the board's origin: notes and documents
                    // place themselves in board coordinates
                    delegate: Loader {
                        id: slot

                        required property string modelData
                        readonly property var entry: Desk.entryOn(board.screenId, slot.modelData)
                        property Component noteC: Component {
                            DeskNote {
                                modelData: slot.modelData
                                screenName: board.screenId
                                fieldW: board.width
                                fieldH: board.height
                                home: board
                            }
                        }
                        property Component docC: Component {
                            DeskDoc {
                                modelData: slot.modelData
                                screenName: board.screenId
                                fieldW: board.width
                                fieldH: board.height
                                home: board
                            }
                        }

                        property Component imageC: Component {
                            DeskImage {
                                modelData: slot.modelData
                                screenName: board.screenId
                                fieldW: board.width
                                fieldH: board.height
                                home: board
                            }
                        }

                        z: slot.entry && slot.entry.z ? slot.entry.z : 0
                        sourceComponent: !slot.entry ? null : (slot.entry.kind === "doc" ? slot.docC : (slot.entry.kind === "image" ? slot.imageC : slot.noteC))
                    }

                }

                // ink goes over the notes, so a note can be circled or crossed out
                DeskInk {
                    anchors.fill: parent
                    z: 1000
                    screenName: layer.screenId
                }

                // an empty desk says what it is for, beside the card that opens the drawer
                Rectangle {
                    z: 1001
                    visible: layer.notes.length === 0 && Desk.strokesOn(layer.screenId).length === 0 && !drawer.open && !layer.drawing
                    width: hint.implicitWidth + Theme.dp(32)
                    height: hint.implicitHeight + Theme.dp(24)
                    x: board.width - drawer.peek - width - Theme.dp(16)
                    y: Math.round(board.height * 0.42 - height / 2)
                    radius: Theme.rad(18)
                    color: Theme.surfaceContainer

                    Column {
                        id: hint

                        anchors.centerIn: parent
                        spacing: Theme.dp(2)

                        LText {
                            role: "titleMedium"
                            text: I18n.tr("Your desk is empty")
                        }

                        LText {
                            role: "bodyMedium"
                            color: Theme.subtext
                            text: I18n.tr("Stick a note or draw from the drawer")
                        }

                    }

                }

                DeskDrawer {
                    id: drawer

                    z: 1002
                    screenName: layer.screenId
                    fieldW: board.width
                    fieldH: board.height
                    topGap: Widgets.spawnTop
                    bottomGap: Widgets.spawnBottom
                    visible: !layer.drawing
                    onDragStarted: (tone, x, y) => {
                        layer.dragTone = tone;
                        layer.dragAt = Qt.point(x, y);
                    }
                    onDragMoved: (x, y) => {
                        return layer.dragAt = Qt.point(x, y);
                    }
                    onDragEnded: (x, y) => {
                        return layer.dropNote(x, y);
                    }
                }

                // the note on its way out of the drawer
                Rectangle {
                    z: 1003
                    visible: layer.dragTone !== ""
                    width: Theme.dp(220)
                    height: Theme.dp(200)
                    x: layer.dragAt.x - width / 2
                    y: layer.dragAt.y - Theme.dp(17)
                    radius: Theme.rad(6)
                    rotation: -3
                    opacity: 0.92
                    color: layer.dragTone !== "" ? Desk.paper(layer.dragTone) : "transparent"
                }

                DeskTools {
                    id: tools

                    z: 1004
                    screenName: layer.screenId
                    visible: layer.drawing
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Widgets.spawnBottom + Theme.dp(16)
                }

                Rectangle {
                    id: undoPill

                    readonly property string what: {
                        const r = layer.offered;
                        if (!r)
                            return "";

                        if (r.kind === "note")
                            return r.item && r.item.kind === "doc" ? I18n.tr("Document taken off the desk") : (r.item && r.item.kind === "image" ? I18n.tr("Picture taken off the desk") : I18n.tr("Note removed"));

                        return I18n.tr("Drawing cleared");
                    }

                    z: 1005
                    visible: layer.offered !== null && !layer.drawing
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Widgets.spawnBottom + Theme.dp(16)
                    width: undoRow.implicitWidth + Theme.dp(28)
                    height: Theme.dp(52)
                    radius: height / 2
                    color: Theme.inverseSurface

                    Row {
                        id: undoRow

                        anchors.centerIn: parent
                        spacing: Theme.dp(12)

                        LText {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "bodyMedium"
                            color: Theme.fgInverseSurface
                            text: undoPill.what
                        }

                        Button {
                            anchors.verticalCenter: parent.verticalCenter
                            variant: "text"
                            size: "xs"
                            icon: "undo"
                            text: I18n.tr("Undo")
                            contentOverride: Theme.atTone(Theme.cPrimary, Theme.isLight ? 80 : 35)
                            onClicked: {
                                Desk.undoRemove();
                                layer.offered = null;
                            }
                        }

                    }

                }

                // a tool that couldn't do its job says why, for a few seconds
                Rectangle {
                    id: problemPill

                    z: 1006
                    visible: Desk.problem !== "" && !undoPill.visible
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Widgets.spawnBottom + Theme.dp(16)
                    width: problemText.implicitWidth + Theme.dp(40)
                    height: Theme.dp(48)
                    radius: height / 2
                    color: Theme.inverseSurface
                    onVisibleChanged: {
                        if (problemPill.visible)
                            problemTimer.restart();

                    }

                    LText {
                        id: problemText

                        anchors.centerIn: parent
                        role: "bodyMedium"
                        color: Theme.fgInverseSurface
                        text: Desk.problem
                    }

                    Timer {
                        id: problemTimer

                        interval: 5000
                        onTriggered: Desk.problem = ""
                    }

                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.durShort
                        easing.type: Theme.easeStandard
                    }

                }

            }

            Connections {
                function onLastRemovedChanged() {
                    const r = Desk.lastRemoved;
                    layer.offered = r && r.screen === layer.screenId ? r : null;
                    if (layer.offered)
                        undoTimer.restart();

                }

                target: Desk
            }

            Timer {
                id: undoTimer

                interval: 6000
                onTriggered: layer.offered = null
            }

            mask: Region {
                x: 0
                y: 0
                width: layer.drawing || layer.dragTone !== "" ? layer.width : 0
                height: layer.drawing || layer.dragTone !== "" ? layer.height : 0

                Region {
                    x: drawer.hitBox.x
                    y: drawer.hitBox.y
                    width: drawer.hitBox.width
                    height: drawer.hitBox.height
                }

                Region {
                    x: undoPill.visible ? undoPill.x : 0
                    y: undoPill.visible ? undoPill.y : 0
                    width: undoPill.visible ? undoPill.width : 0
                    height: undoPill.visible ? undoPill.height : 0
                }

            Region {
                readonly property rect r: layer.noteBox(0)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(1)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(2)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(3)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(4)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(5)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(6)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(7)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(8)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(9)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(10)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(11)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(12)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(13)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(14)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(15)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(16)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(17)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(18)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(19)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(20)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(21)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(22)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(23)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(24)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(25)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(26)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(27)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(28)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            Region {
                readonly property rect r: layer.noteBox(29)

                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }
            }

        }

    }

}
