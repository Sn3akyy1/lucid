import QtQuick
import qs
import qs.lucidui

SettingCard {
    id: card

    required property var dev
    property string replyingTo: ""

    readonly property var list: card.dev.notifications || []

    title: I18n.tr("NOTIFICATIONS ON THE PHONE")

    SettingRow {
        title: card.list.length === 0 ? I18n.tr("Nothing waiting") : (card.list.length === 1 ? I18n.tr("1 notification") : I18n.tr("%1 notifications", card.list.length))
        description: card.list.length === 0 ? I18n.tr("Anything that arrives on the phone shows up here while it is connected.") : I18n.tr("Dismissing one here dismisses it on the phone too.")
        showDivider: card.list.length > 0
    }

    Column {
        width: parent.width
        spacing: Theme.dp(2)
        topPadding: card.list.length > 0 ? Theme.dp(6) : 0
        bottomPadding: card.list.length > 0 ? Theme.dp(10) : 0

        Repeater {
            model: card.list

            Column {
                id: note

                required property var modelData

                readonly property bool replying: card.replyingTo === note.modelData.id
                readonly property bool canReply: note.modelData.replyId !== ""

                width: parent.width

                Rectangle {
                    width: parent.width - Theme.dp(24)
                    x: Theme.dp(12)
                    height: inner.implicitHeight + Theme.dp(22)
                    radius: Theme.radiusMd
                    color: noteArea.containsMouse ? Theme.bgHover : Theme.bgSunken

                    Behavior on color {
                        enabled: !Theme.paletteSwap

                        ColorAnimation {
                            duration: Theme.durQuick
                        }

                    }

                    MouseArea {
                        id: noteArea

                        anchors.fill: parent
                        hoverEnabled: true
                    }

                    Column {
                        id: inner

                        anchors.left: parent.left
                        anchors.right: dismissBtn.left
                        anchors.leftMargin: Theme.dp(16)
                        anchors.rightMargin: Theme.dp(10)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.dp(3)

                        Text {
                            width: parent.width
                            text: note.modelData.app
                            color: Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontLabel
                            font.variableAxes: Theme.axes(Theme.fontLabel, 640, 0)
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: note.modelData.title
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontBody
                            font.variableAxes: Theme.axes(Theme.fontBody, 640, 0)
                            font.bold: true
                            elide: Text.ElideRight
                            visible: note.modelData.title !== ""
                        }

                        Text {
                            width: parent.width
                            text: note.modelData.text !== "" ? note.modelData.text : note.modelData.ticker
                            color: Theme.subtext
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontLabel
                            font.variableAxes: Theme.axes(Theme.fontLabel, 420, 0)
                            wrapMode: Text.WordWrap
                            maximumLineCount: 4
                            elide: Text.ElideRight
                        }

                        Row {
                            spacing: Theme.dp(10)
                            topPadding: Theme.dp(4)
                            visible: note.canReply && !note.replying

                            M3Button {
                                variant: "tonal"
                                text: I18n.tr("Reply")
                                onClicked: card.replyingTo = note.modelData.id
                            }

                        }

                        Row {
                            width: parent.width
                            spacing: Theme.dp(10)
                            topPadding: Theme.dp(4)
                            visible: note.replying

                            M3TextField {
                                id: replyField

                                width: parent.width - Theme.dp(100)
                                placeholder: I18n.tr("Type a reply…")
                                onAccepted: (v) => {
                                    if (v.trim() === "")
                                        return ;

                                    KdeConnect.notifyReply(card.dev.id, note.modelData.id, v.trim());
                                    replyField.clear();
                                    card.replyingTo = "";
                                }
                            }

                            M3Button {
                                anchors.verticalCenter: parent.verticalCenter
                                variant: "text"
                                text: I18n.tr("Cancel")
                                onClicked: card.replyingTo = ""
                            }

                        }

                    }

                    Rectangle {
                        id: dismissBtn

                        width: Theme.dp(30)
                        height: Theme.dp(30)
                        radius: Theme.dp(15)
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.dp(12)
                        anchors.top: parent.top
                        anchors.topMargin: Theme.dp(11)
                        visible: note.modelData.dismissable
                        color: dismissArea.containsMouse ? Theme.alpha(Theme.text, Theme.stateHover) : "transparent"

                        Behavior on color {
                            enabled: !Theme.paletteSwap

                            ColorAnimation {
                                duration: Theme.durQuick
                            }

                        }

                        Icon {
                            anchors.centerIn: parent
                            name: "close"
                            size: Theme.dp(18)
                            color: Theme.subtext
                        }

                        MouseArea {
                            id: dismissArea

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: KdeConnect.dismiss(card.dev.id, note.modelData.id)
                        }

                    }

                }

                Item {
                    width: 1
                    height: Theme.dp(6)
                }

            }

        }

    }

}
