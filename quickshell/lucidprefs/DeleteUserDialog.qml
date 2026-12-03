import QtQuick
import qs
import qs.lucidui

// removing an account is two decisions, not one: the account, and their files
Item {
    id: dialog

    property bool shown: false
    property var user: null
    property bool removeFiles: false

    signal submitted(int uid, bool removeFiles)

    function open(u) {
        dialog.user = u;
        dialog.removeFiles = false;
        dialog.shown = true;
    }

    function dismiss() {
        dialog.shown = false;
    }

    function submit() {
        if (!dialog.shown || !dialog.user)
            return ;

        var uid = dialog.user.uid;
        var rm = dialog.removeFiles;
        dialog.dismiss();
        dialog.submitted(uid, rm);
    }

    anchors.fill: parent
    visible: dialog.opacity > 0.01
    opacity: dialog.shown ? 1 : 0

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.cShadow, 0.55)

        MouseArea {
            anchors.fill: parent
            onClicked: dialog.dismiss()
        }

    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        width: Math.min(Theme.dp(460), dialog.width - Theme.dp(64))
        height: cardCol.implicitHeight + Theme.dp(56)
        radius: Theme.shapeXl
        color: Theme.bgHigh
        scale: dialog.shown ? 1 : 0.88
        opacity: dialog.shown ? 1 : 0

        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: cardCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.dp(28)
            spacing: Theme.dp(12)

            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: "warning"
                size: Theme.dp(26)
                color: Theme.error
            }

            Text {
                width: parent.width
                text: I18n.tr("Remove %1?", Users.displayName(dialog.user))
                color: Theme.text
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontHeadlineSm
                font.variableAxes: Theme.axes(Theme.fontHeadlineSm, 520, 0)
                font.weight: Font.Medium
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }

            Text {
                width: parent.width
                text: I18n.tr("They will no longer be able to sign in to this machine.")
                color: Theme.subtext
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontBodyLg
                font.variableAxes: Theme.axes(Theme.fontBodyLg, 420, 0)
                lineHeight: 1.3
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }

            Item {
                width: parent.width
                height: Theme.dp(2)
            }

            // the files are the half that cannot be undone, so it is its own choice
            Rectangle {
                width: parent.width
                height: fileCol.implicitHeight + Theme.dp(32)
                radius: Theme.shapeLg
                color: dialog.removeFiles ? Theme.errorContainer : Theme.bgSunken

                Behavior on color {
                    enabled: !Theme.paletteSwap

                    ColorAnimation {
                        duration: Theme.durShort
                    }

                }

                Column {
                    id: fileCol

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Theme.dp(16)
                    spacing: Theme.dp(8)

                    CheckLine {
                        label: I18n.tr("Delete their home folder as well")
                        checked: dialog.removeFiles
                        danger: true
                        onToggled: dialog.removeFiles = !dialog.removeFiles
                    }

                    Text {
                        width: parent.width
                        text: dialog.removeFiles ? I18n.tr("Everything in ") + (dialog.user ? dialog.user.home : "") + I18n.tr(" is erased. There is no undoing this.") : I18n.tr("Their files stay in ") + (dialog.user ? dialog.user.home : "") + I18n.tr(" for you to keep or clear out later.")
                        color: dialog.removeFiles ? Theme.fgErrorContainer : Theme.subtext
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontBodySm
                        font.variableAxes: Theme.axes(Theme.fontBodySm, 420, 0)
                        lineHeight: 1.25
                        wrapMode: Text.WordWrap
                    }

                }

            }

            Item {
                width: parent.width
                height: Theme.dp(6)
            }

            Row {
                anchors.right: parent.right
                spacing: Theme.dp(8)

                M3Button {
                    text: I18n.tr("Cancel")
                    variant: "text"
                    onClicked: dialog.dismiss()
                }

                M3Button {
                    text: dialog.removeFiles ? I18n.tr("Remove and erase") : I18n.tr("Remove")
                    variant: "filled"
                    destructive: true
                    onClicked: dialog.submit()
                }

            }

        }

        Behavior on scale {
            NumberAnimation {
                duration: Theme.durMedium
                easing.type: Theme.easeEmphasized
                easing.overshoot: Theme.emphasizedOvershoot
            }

        }

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durShort
            }

        }

    }

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.durShort
            easing.type: Theme.easeStandard
        }

    }

}
