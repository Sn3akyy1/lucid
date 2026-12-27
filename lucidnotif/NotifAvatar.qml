import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets
import qs

// the app's icon, its supplied image, or its initial as a last resort.
// framed, it sits in a tonal circle: a photo fills the circle and the app's
// own icon rides on its corner, the way a phone shows a message
Item {
    id: avatar

    property var notification: null
    property int size: Theme.dp(28)
    // the app's own icon only, never the picture it sent (a face, a photo)
    property bool iconOnly: false
    // the card's circle; off, the icon stands on its own (the aod shelf)
    property bool framed: false
    property NotifTones tones: null
    readonly property string rawImg: avatar.notification ? (avatar.notification.image || "") : ""
    // an image-path hint arrives as image://icon/ around a file: that is a
    // picture the app sent, not a name in the icon theme
    readonly property bool imgIsFile: avatar.rawImg.indexOf("image://icon//") === 0 || avatar.rawImg.indexOf("image://icon/file:") === 0
    readonly property string img: avatar.imgIsFile ? avatar.rawImg.slice(13).replace(/^file:\/\//, "") : avatar.rawImg
    readonly property string themeIconName: {
        if (!avatar.notification)
            return "";

        if (avatar.notification.appIcon)
            return avatar.notification.appIcon;

        return (!avatar.imgIsFile && avatar.img.indexOf("image://icon/") === 0) ? avatar.img.slice(13) : "";
    }
    readonly property string directImage: avatar.iconOnly || avatar.img === "" || avatar.img.indexOf("image://icon/") === 0 ? "" : (avatar.imgIsFile ? "file://" + avatar.img : avatar.img)
    readonly property string iconSource: avatar.themeIconName ? Quickshell.iconPath(avatar.themeIconName, true) : ""
    readonly property string source: avatar.directImage || avatar.iconSource
    property bool ready: false
    readonly property bool critical: avatar.notification && avatar.notification.urgency === NotificationUrgency.Critical
    readonly property color tint: avatar.critical ? Theme.error : Theme.accent
    readonly property color discColor: avatar.tones ? avatar.tones.disc : Theme.bgHigh
    readonly property color discInk: avatar.tones ? avatar.tones.discInk : avatar.tint
    // a photo fills the circle; an app icon sits inside it with room around
    readonly property bool photo: avatar.framed && photoImg.status === Image.Ready
    readonly property bool badged: avatar.photo && avatar.iconSource !== "" && badgeImg.status === Image.Ready

    implicitWidth: avatar.size
    implicitHeight: avatar.size
    Component.onCompleted: avatar.ready = true

    // ── unframed: the icon alone, or an initial on a flat disc ──────────────
    IconImage {
        id: img

        anchors.fill: parent
        source: avatar.ready && !avatar.framed ? avatar.source : ""
        // never off the main thread: an icon theme source loaded
        // asynchronously takes the whole shell down
        asynchronous: false
        visible: !avatar.framed && avatar.ready && status === Image.Ready
    }

    // ── framed ──────────────────────────────────────────────────────────────
    Rectangle {
        id: disc

        anchors.fill: parent
        radius: width / 2
        color: avatar.discColor
        visible: avatar.framed || !img.visible

        Behavior on color {
            enabled: !Theme.paletteSwap

            ColorAnimation {
                duration: Theme.ms(220)
            }

        }

    }

    IconImage {
        id: appImg

        anchors.centerIn: parent
        width: Math.round(avatar.size * 0.6)
        height: width
        source: avatar.ready && avatar.framed && avatar.directImage === "" ? avatar.iconSource : ""
        visible: avatar.framed && !avatar.photo && status === Image.Ready
    }

    ClippingRectangle {
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        visible: avatar.photo

        Image {
            id: photoImg

            anchors.fill: parent
            source: avatar.ready && avatar.framed ? avatar.directImage : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: avatar.size * 2
            sourceSize.height: avatar.size * 2
            smooth: true
            mipmap: true
        }

    }

    // the sender's app, on the photo's corner, cut out of the card behind it
    Rectangle {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: -Theme.dp(3)
        anchors.bottomMargin: -Theme.dp(3)
        width: Math.round(avatar.size * 0.46)
        height: width
        radius: width / 2
        color: avatar.tones ? avatar.tones.surface : Theme.bgHover
        visible: avatar.badged

        IconImage {
            id: badgeImg

            anchors.centerIn: parent
            width: Math.round(parent.width * 0.78)
            height: width
            source: avatar.ready && avatar.framed && avatar.directImage !== "" ? avatar.iconSource : ""
        }

    }

    // nothing to draw: the app's initial, or a bell when it is critical
    Item {
        anchors.fill: parent
        visible: avatar.framed ? (!avatar.photo && !appImg.visible) : !img.visible

        NotifIcon {
            anchors.centerIn: parent
            visible: avatar.critical
            size: Math.round(avatar.size * (avatar.framed ? 0.5 : 0.62))
            path: Notifs.icons.notifications_active
            color: avatar.discInk
        }

        Text {
            anchors.centerIn: parent
            visible: !avatar.critical
            text: ((avatar.notification ? avatar.notification.appName : "") || "?").charAt(0).toUpperCase()
            color: avatar.discInk
            font.family: Theme.fontFamily
            font.bold: true
            font.pixelSize: Math.round(avatar.size * (avatar.framed ? 0.4 : 0.45))
            font.variableAxes: Theme.axes(Math.round(avatar.size * (avatar.framed ? 0.4 : 0.45)), 640, 0)
        }

    }

}
