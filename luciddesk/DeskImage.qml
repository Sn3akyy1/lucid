import QtQuick
import QtQuick.Effects
import qs
import qs.lucidui

// a picture on the desk: a capture, something pasted, a QR code. held anywhere
// it moves, the corner stretches it in proportion, and on hover it offers its
// words as a note. the marker draws over it like over anything else
Item {
    id: pic

    required property string modelData
    required property string screenName
    required property real fieldW
    required property real fieldH
    required property Item home

    readonly property var entry: Desk.entryOn(pic.screenName, pic.modelData)
    readonly property real ratio: pic.entry && pic.entry.w > 0 ? pic.entry.h / pic.entry.w : 1
    readonly property bool held: body.pressed || grip.pressed
    readonly property bool hovered: hover.hovered || pic.held
    property real liveX: 0
    property real liveY: 0
    property real liveW: 0

    function clampX(v) {
        return Math.max(0, Math.min(pic.fieldW - pic.width, v));
    }

    function clampY(v) {
        return Math.max(0, Math.min(pic.fieldH - pic.height, v));
    }

    visible: pic.entry !== null
    x: pic.held ? pic.liveX : pic.clampX(pic.entry ? pic.entry.x : 0)
    y: pic.held ? pic.liveY : pic.clampY(pic.entry ? pic.entry.y : 0)
    width: grip.pressed ? pic.liveW : (pic.entry ? pic.entry.w : 200)
    height: Math.round(pic.width * pic.ratio)
    scale: body.pressed ? 1.02 : 1
    opacity: 0
    Component.onCompleted: pic.opacity = 1

    HoverHandler {
        id: hover
    }

    RectangularShadow {
        anchors.fill: frame
        radius: frame.radius
        blur: body.pressed ? Theme.dp(28) : Theme.dp(12)
        offset.y: body.pressed ? Theme.dp(10) : Theme.dp(3)
        color: Theme.alpha("#000000", body.pressed ? 0.32 : 0.24)
    }

    Rectangle {
        id: frame

        anchors.fill: parent
        radius: Theme.rad(10)
        color: Theme.surfaceHigh
    }

    Image {
        id: shot

        anchors.fill: parent
        anchors.margins: Theme.dp(4)
        source: pic.entry ? "file://" + pic.entry.path : ""
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        cache: false
        smooth: true
        mipmap: true
    }

    LText {
        anchors.centerIn: parent
        visible: shot.status === Image.Error
        role: "bodySmall"
        color: Theme.subtext
        text: I18n.tr("The picture is gone")
    }

    MouseArea {
        id: body

        property real offX: 0
        property real offY: 0

        anchors.fill: parent
        cursorShape: body.pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        preventStealing: true
        onPressed: (mouse) => {
            pic.liveX = pic.x;
            pic.liveY = pic.y;
            body.offX = mouse.x;
            body.offY = mouse.y;
            Desk.raise(pic.screenName, pic.modelData);
        }
        onPositionChanged: (mouse) => {
            if (!body.pressed)
                return ;

            const p = body.mapToItem(pic.home, mouse.x, mouse.y);
            pic.liveX = pic.clampX(p.x - body.offX);
            pic.liveY = pic.clampY(p.y - body.offY);
        }
        onReleased: Desk.setNote(pic.screenName, pic.modelData, {
            "x": Math.round(pic.liveX),
            "y": Math.round(pic.liveY)
        })
    }

    Row {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Theme.dp(8)
        spacing: Theme.dp(4)
        opacity: pic.hovered ? 1 : 0
        visible: opacity > 0

        Button {
            variant: "tonal"
            size: "xs"
            icon: "document_scanner"
            text: Desk.busy === "text" ? I18n.tr("Reading…") : I18n.tr("Copy its text")
            disabled: Desk.busy !== ""
            onClicked: Desk.readText(pic.screenName, pic.modelData)
        }

        IconButton {
            variant: "tonal"
            size: "xs"
            icon: "close"
            tooltip: I18n.tr("Take it off the desk")
            onClicked: Desk.removeNote(pic.screenName, pic.modelData)
        }

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durShort
            }

        }

    }

    MouseArea {
        id: grip

        property real startW: 0
        property real startX: 0

        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: Theme.dp(24)
        height: Theme.dp(24)
        cursorShape: Qt.SizeFDiagCursor
        preventStealing: true
        onPressed: (mouse) => {
            const p = grip.mapToItem(pic.home, mouse.x, mouse.y);
            pic.liveX = pic.x;
            pic.liveY = pic.y;
            grip.startW = pic.width;
            grip.startX = p.x;
            pic.liveW = pic.width;
        }
        onPositionChanged: (mouse) => {
            if (!grip.pressed)
                return ;

            const p = grip.mapToItem(pic.home, mouse.x, mouse.y);
            const most = Math.min(pic.fieldW - pic.x, (pic.fieldH - pic.y) / pic.ratio);
            pic.liveW = Math.max(Theme.dp(80), Math.min(most, grip.startW + p.x - grip.startX));
        }
        onReleased: Desk.setNote(pic.screenName, pic.modelData, {
            "w": Math.round(pic.liveW),
            "h": Math.round(pic.liveW * pic.ratio)
        })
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
