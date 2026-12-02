import QtQuick
import qs

// the action chips plus, where the app supports it, the inline reply field
Item {
    id: actions

    property var notification: null
    property bool replyOpen: false
    property var actionList: []
    property NotifTones tones: null
    readonly property color fieldColor: actions.tones ? actions.tones.track : Theme.bgActive
    readonly property color fieldInk: actions.tones ? actions.tones.ink : Theme.text
    readonly property color fieldHint: actions.tones ? actions.tones.dimInk : Theme.subtextDim
    readonly property bool canReply: Notifs.canReply(actions.notification) === true
    readonly property bool hasAny: actions.actionList.length > 0 || actions.canReply

    signal replyToggled(bool open)

    function closeReply() {
        actions.replyOpen = false;
        replyInput.text = "";
    }

    function send() {
        if (replyInput.text.length === 0)
            return ;

        Notifs.reply(actions.notification, replyInput.text);
        actions.closeReply();
    }

    onReplyOpenChanged: {
        actions.replyToggled(actions.replyOpen);
        if (actions.replyOpen)
            replyInput.forceActiveFocus();

    }
    implicitHeight: actions.hasAny ? (actions.replyOpen ? replyRow.implicitHeight : chipRow.implicitHeight) : 0
    clip: true
    // only animate once the row has its real size; animating up from zero on
    // creation makes any enclosing ListView lay out from a moving number
    Component.onCompleted: Qt.callLater(() => {
        return actions.settled = true;
    })

    property bool settled: false

    Behavior on implicitHeight {
        enabled: actions.settled

        NumberAnimation {
            duration: Theme.ms(220)
            easing.type: Easing.Bezier
            easing.bezierCurve: Theme.easeEmphasizedDecel
        }

    }

    Flow {
        id: chipRow

        width: parent.width
        spacing: Theme.dp(8)
        opacity: actions.replyOpen ? 0 : 1
        visible: opacity > 0.01

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.ms(140)
            }

        }

        // reply leads, because it is the one that needs no reading
        NotifChip {
            visible: actions.canReply
            tones: actions.tones
            label: actions.notification && actions.notification.inlineReplyPlaceholder ? actions.notification.inlineReplyPlaceholder : I18n.tr("Reply")
            iconPath: Notifs.icons.reply
            onClicked: actions.replyOpen = true
        }

        Repeater {
            model: actions.actionList

            NotifChip {
                required property var modelData

                tones: actions.tones
                label: modelData.text
                onClicked: modelData.invoke()
            }

        }

    }

    Row {
        id: replyRow

        width: parent.width
        spacing: Theme.dp(6)
        opacity: actions.replyOpen ? 1 : 0
        visible: opacity > 0.01

        Rectangle {
            id: replyBox

            width: parent.width - sendButton.width - parent.spacing
            height: Theme.dp(36)
            radius: height / 2
            color: actions.fieldColor
            // the focus ring is the only line on a card
            border.width: replyInput.activeFocus ? Theme.dp(2) : 0
            border.color: actions.tones ? actions.tones.progress : Theme.accent

            Text {
                anchors.left: parent.left
                anchors.leftMargin: Theme.dp(14)
                anchors.verticalCenter: parent.verticalCenter
                visible: replyInput.text.length === 0
                text: I18n.tr("Message…")
                color: actions.fieldHint
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fs(12)
                font.variableAxes: Theme.axes(Theme.fs(12), 420, 0)
            }

            TextInput {
                id: replyInput

                anchors.fill: parent
                anchors.leftMargin: Theme.dp(14)
                anchors.rightMargin: Theme.dp(14)
                verticalAlignment: Text.AlignVCenter
                color: actions.fieldInk
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fs(12)
                font.variableAxes: Theme.axes(Theme.fs(12), 420, 0)
                selectByMouse: true
                selectionColor: Theme.accent
                selectedTextColor: Theme.fgAccent
                onAccepted: actions.send()
                Keys.onEscapePressed: actions.closeReply()
                // erasing is done here rather than left to the field: on the bar's
                // layer the field's own backspace never took effect
                Keys.onPressed: (e) => {
                    if (e.key !== Qt.Key_Backspace && e.key !== Qt.Key_Delete)
                        return ;

                    console.log("TESTONLY notif reply key", e.key, "mods", e.modifiers, "len", replyInput.text.length, "cursor", replyInput.cursorPosition); // i18n-skip
                    const t = replyInput.text;
                    let from = replyInput.selectionStart;
                    let to = replyInput.selectionEnd;
                    if (from === to) {
                        const word = (e.modifiers & Qt.ControlModifier) !== 0;
                        if (e.key === Qt.Key_Backspace) {
                            to = replyInput.cursorPosition;
                            from = to;
                            if (word) {
                                while (from > 0 && /\s/.test(t.charAt(from - 1)))
                                    from--;
                                while (from > 0 && !/\s/.test(t.charAt(from - 1)))
                                    from--;
                            } else {
                                from = Math.max(0, to - 1);
                            }
                        } else {
                            from = replyInput.cursorPosition;
                            to = from;
                            if (word) {
                                while (to < t.length && /\s/.test(t.charAt(to)))
                                    to++;
                                while (to < t.length && !/\s/.test(t.charAt(to)))
                                    to++;
                            } else {
                                to = Math.min(t.length, from + 1);
                            }
                        }
                    }
                    if (to > from)
                        replyInput.remove(from, to);

                    e.accepted = true;
                }
            }

        }

        // the one place a filled accent circle is right: the commit
        Rectangle {
            id: sendButton

            width: Theme.dp(36)
            height: Theme.dp(36)
            radius: sendArea.pressed ? Theme.shapeMd : width / 2
            color: replyInput.text.length > 0 ? (actions.tones ? actions.tones.commit : Theme.accent) : actions.fieldColor

            NotifIcon {
                anchors.centerIn: parent
                size: Theme.dp(18)
                path: Notifs.icons.send
                color: replyInput.text.length > 0 ? (actions.tones ? actions.tones.commitInk : Theme.fgAccent) : actions.fieldHint
            }

            MouseArea {
                id: sendArea

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: actions.send()
            }

            Behavior on color {
                enabled: !Theme.paletteSwap

                ColorAnimation {
                    duration: Theme.ms(150)
                }

            }

            Behavior on radius {
                NumberAnimation {
                    duration: Theme.ms(220)
                    easing.type: Theme.easeEmphasized
                    easing.overshoot: Theme.emphasizedOvershoot
                }

            }

        }

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.ms(180)
            }

        }

    }

}
