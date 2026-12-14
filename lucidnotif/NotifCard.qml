import QtQuick
import Quickshell.Services.Notifications
import qs

// one notification, rendered the same way in the shade, in a popup and on the
// lock screen: the app's circle on the left, everything it said beside it
Item {
    id: card

    property var notification: null
    property bool showClose: true
    property bool showApp: true
    // inside an expanded group the heading already says who sent it
    property bool showAppName: true
    property bool showAvatar: true
    // keep the avatar's column even without the avatar, so a group's cards
    // line up under its heading
    property bool indent: false
    property int indentWidth: card.avatarSize + Theme.dp(12)
    // a group puts its count and collapse control where the close button sits
    property alias trailingContent: trailingHolder.data
    readonly property bool hasTrailing: trailingHolder.children.length > 0
    property int bodyLines: 0
    property bool interactive: true
    // the lock screen can keep what a notification says to itself: who sent
    // it shows, the words do not
    property bool redacted: false
    property int avatarSize: Theme.dp(40)
    // colour: fresh puts the card on the accent container
    property bool fresh: false
    property bool tonalSurface: true
    property color baseColor: Theme.bgHover
    readonly property NotifTones tones: NotifTones {
        fresh: card.fresh
        critical: card.critical
        tonalSurface: card.tonalSurface
        base: card.baseColor
    }
    readonly property bool hovered: hover.hovered

    // mirrored, because the notification object dies the moment it is dismissed
    property string appName: ""
    property string summary: ""
    property string body: ""
    property int urgency: NotificationUrgency.Normal
    property var actionList: []
    property real progress: -1
    property bool replyOpen: false

    readonly property bool critical: card.urgency === NotificationUrgency.Critical
    readonly property color tint: card.tones.tint
    readonly property bool avatarShown: Prefs.notifShowIcons && card.showAvatar
    readonly property int textLeft: !Prefs.notifShowIcons ? 0 : (card.showAvatar ? card.avatarSize + Theme.dp(12) : (card.indent ? card.indentWidth : 0))
    // with no app name to show (a group's heading has it), the title leads
    // the top line and the age follows it
    readonly property bool summaryInHead: card.showApp && !card.showAppName
    readonly property string summaryText: card.redacted ? I18n.tr("New notification") : card.summary

    signal replyToggled(bool open)
    signal activated()

    function sync() {
        const n = card.notification;
        // a notification freed under the card reads back as undefined fields
        if (!n || n.summary === undefined)
            return ;

        card.appName = n.appName || I18n.tr("Unknown");
        card.summary = n.summary;
        // StyledText fetches an <img> from wherever its src points, and the
        // server says it takes no images: a tag goes, quoted ">" and all, and
        // one made of the leftovers is shown as text. Qt counts more
        // characters as space than JavaScript's \s does (U+0085), so anything
        // but a letter between "<" and "img" is caught. No part may run past
        // the next "<", which keeps a body of thousands of them linear
        card.body = String(n.body || "").replace(/<[^A-Za-z<>]*img\b(?:[^<>"']|"[^"<]*"|'[^'<]*')*>/gi, "").replace(/<(?=[^A-Za-z<>]*img\b)/gi, "&lt;");
        card.urgency = n.urgency;
        card.progress = Notifs.hasProgress(n) ? Notifs.progressOf(n) : -1;
        var out = [];
        for (var i = 0; i < n.actions.length; i++) {
            const a = n.actions[i];
            // the default action is the card's own click target, not a chip
            if (!a || a.identifier === "default")
                continue;

            out.push({
                "text": a.text,
                "invoke": () => {
                    return Notifs.invokeAction(a);
                }
            });
        }
        card.actionList = out;
    }

    onNotificationChanged: card.sync()
    Component.onCompleted: card.sync()
    implicitHeight: Math.max(card.avatarShown ? card.avatarSize : 0, column.implicitHeight)

    Connections {
        function onSummaryChanged() {
            card.sync();
        }

        function onBodyChanged() {
            card.sync();
        }

        function onAppNameChanged() {
            card.sync();
        }

        function onAppIconChanged() {
            card.sync();
        }

        function onImageChanged() {
            card.sync();
        }

        function onUrgencyChanged() {
            card.sync();
        }

        function onActionsChanged() {
            card.sync();
        }

        function onHintsChanged() {
            card.sync();
        }

        target: card.notification
    }

    HoverHandler {
        id: hover

        // a pointer handler keeps firing inside a disabled item; the lock
        // screen switches whole blocks off and needs the hover to go with them
        enabled: card.enabled
    }

    NotifAvatar {
        id: avatarItem

        visible: card.avatarShown
        size: card.avatarSize
        framed: true
        tones: card.tones
        notification: card.notification
        iconOnly: card.redacted
    }

    Column {
        id: column

        x: card.textLeft
        width: parent.width - card.textLeft

        // app name in the card's accent, then how long it has been waiting.
        // the controls float on this line so they never push the text down
        Item {
            id: headLine

            width: parent.width
            height: Theme.dp(20)
            visible: card.showApp

            Row {
                id: headRow

                // what the controls on the right leave for the words
                readonly property real room: headLine.width - (card.hasTrailing ? trailingHolder.width + Theme.dp(8) : Theme.dp(30))

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.dp(5)

                Text {
                    id: appText

                    readonly property int px: card.summaryInHead ? Theme.fs(13) : Theme.fs(11)

                    width: Math.max(0, Math.min(implicitWidth, headRow.room - (ageText.visible ? ageText.implicitWidth + dot.implicitWidth + headRow.spacing * 2 : 0)))
                    visible: text !== ""
                    text: card.summaryInHead ? card.summaryText : card.appName
                    color: card.summaryInHead ? card.tones.ink : card.tint
                    font.family: Theme.fontFamily
                    font.weight: Font.DemiBold
                    font.pixelSize: appText.px
                    font.variableAxes: Theme.axes(appText.px, 600, 0)
                    font.letterSpacing: card.summaryInHead ? 0 : 0.2
                    elide: Text.ElideRight
                }

                Text {
                    id: dot

                    visible: appText.visible && ageText.visible
                    text: "·"
                    color: card.tones.dimInk
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fs(11)
                }

                Text {
                    id: ageText

                    readonly property string age: (Prefs.notifTimestamps && card.notification) ? Notifs.relLabel(card.notification.id) : ""

                    visible: text !== ""
                    text: ageText.age
                    color: card.tones.dimInk
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fs(11)
                    font.variableAxes: Theme.axes(Theme.fs(11), 450, 0)
                }

            }

            Item {
                id: trailingHolder

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: childrenRect.width
                implicitHeight: childrenRect.height
                width: implicitWidth
                height: implicitHeight
            }

            NotifGhostButton {
                id: closeButton

                anchors.right: parent.right
                anchors.rightMargin: -Theme.dp(6)
                anchors.verticalCenter: parent.verticalCenter
                size: Theme.dp(28)
                iconSize: Theme.dp(16)
                iconPath: Notifs.icons.close
                tint: card.tones.subInk
                visible: card.showClose && card.interactive && !card.hasTrailing
                opacity: hover.hovered || closeButton.hovered ? 1 : 0
                onClicked: Notifs.dismiss(card.notification)

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.ms(140)
                    }

                }

            }

        }

        Item {
            width: parent.width
            height: Theme.dp(2)
            visible: headLine.visible
        }

        Text {
            width: parent.width
            visible: !card.summaryInHead && (card.summary !== "" || card.redacted)
            text: card.summaryText
            color: card.tones.ink
            font.family: Theme.fontFamily
            font.weight: Font.DemiBold
            font.pixelSize: Theme.fs(13)
            font.variableAxes: Theme.axes(Theme.fs(13), 600, 0)
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }

        Item {
            width: parent.width
            height: Theme.dp(2)
            visible: bodyText.visible
        }

        Text {
            id: bodyText

            width: parent.width
            visible: card.body !== "" && Prefs.toastShowBody && !card.redacted
            text: card.body
            color: card.tones.subInk
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fs(12)
            font.variableAxes: Theme.axes(Theme.fs(12), 420, 0)
            lineHeight: 1.18
            wrapMode: Text.WordWrap
            maximumLineCount: card.bodyLines > 0 ? card.bodyLines : 99
            elide: Text.ElideRight
            textFormat: Text.StyledText
            linkColor: card.tint
        }

        Item {
            width: parent.width
            height: Theme.dp(10)
            visible: card.progress >= 0
        }

        NotifProgress {
            width: parent.width
            visible: card.progress >= 0
            value: card.progress
            color: card.tones.progress
            trackColor: card.tones.track
        }

        Item {
            width: parent.width
            height: Theme.dp(12)
            visible: actionRow.visible && actionRow.hasAny
        }

        NotifActions {
            id: actionRow

            width: parent.width
            visible: Prefs.toastShowActions && card.interactive
            notification: card.notification
            actionList: card.actionList
            tones: card.tones
            onReplyToggled: (open) => {
                card.replyOpen = open;
                card.replyToggled(open);
            }
        }

    }

}
