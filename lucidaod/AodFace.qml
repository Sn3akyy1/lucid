import QtQuick
import qs
import qs.lucidui
import "../lucidlock/parts"

// what the screen wears while it dozes: the lock screen's clock, the day and a
// line of what is going on, dim on true black. the desktop's overlay and the
// lock both draw it, so a doze looks the same whichever is underneath
Item {
    id: face

    // the shell's own screen gets the face; the others stay black
    property bool primary: true
    // 0 awake, 1 dozing. linear in time; each layer eases its own stretch of it
    property real k: 0
    readonly property real backK: face.smooth(face.clamp01(face.k / 0.55))
    readonly property real showK: face.smooth(face.clamp01((face.k - 0.4) / 0.6))
    // a few pixels each minute, so nothing burns in, worked out from the minute
    // itself so every surface on one screen agrees on where the face is
    readonly property real shiftX: Math.round(Math.sin(Aod.tick * 2.39996) * Theme.dp(24))
    readonly property real shiftY: Math.round(Math.sin(Aod.tick * 1.61803 + 1) * Theme.dp(16))

    function clamp01(x) {
        return Math.max(0, Math.min(1, x));
    }

    function smooth(x) {
        return x * x * (3 - 2 * x);
    }

    // from wherever it has got to, so a doze cut short turns straight round
    function play() {
        dozeAnim.stop();
        wakeAnim.stop();
        if (Aod.dozing) {
            dozeAnim.duration = Math.round(Theme.ms(1100) * (1 - face.k));
            dozeAnim.start();
        } else {
            wakeAnim.duration = Math.round(Theme.ms(380) * face.k);
            wakeAnim.start();
        }
    }

    visible: face.k > 0
    // a surface made mid-doze, a lock arriving over one, is dark from its first frame
    Component.onCompleted: {
        if (Aod.dozing)
            face.k = 1;

    }

    Connections {
        function onDozingChanged() {
            face.play();
        }

        target: Aod
    }

    NumberAnimation {
        id: dozeAnim

        target: face
        property: "k"
        to: 1
    }

    NumberAnimation {
        id: wakeAnim

        target: face
        property: "k"
        to: 0
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: face.backK
    }

    Item {
        id: stage

        anchors.fill: parent
        visible: face.primary && face.showK > 0
        opacity: face.showK
        // only on the way in and out: at rest the text is drawn at its own size
        scale: face.showK >= 1 ? 1 : 0.96 + 0.04 * face.showK

        Column {
            id: body

            x: Math.round((stage.width - body.width) / 2 + face.shiftX)
            y: Math.round((stage.height - body.height) / 2 - stage.height * 0.03 + face.shiftY)
            spacing: Theme.dp(14)

            Clock {
                anchors.horizontalCenter: parent.horizontalCenter
                theme: tokens
                lock: Aod
                align: Qt.AlignHCenter
                screenH: face.height
                opts: ({
                    "style": LockStyle.opt("clock", "style") || "stacked",
                    "size": "L",
                    "tone": "accent",
                    "seconds": false
                })
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                topPadding: Theme.dp(8)
                text: Aod.now.toLocaleDateString(Aod.locale, I18n.tr("dddd, d MMMM"))
                color: tokens.text
                font.family: tokens.fontFamily
                font.pixelSize: tokens.fontTitleLg
                font.variableAxes: tokens.axes(tokens.fontTitleLg, 500, 0)
            }

            AodLine {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: any
                tokens: tokens
            }

            AodNotifs {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: any
                tokens: tokens
            }

            AodMedia {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: any
                tokens: tokens
            }

        }

        // locked: the lock's mark, low on the screen
        Icon {
            visible: Lockscreen.locked
            name: "lock"
            size: Theme.dp(20)
            fill: 1
            animateFill: false
            animateColor: false
            color: tokens.subtextDim
            x: Math.round((stage.width - width) / 2 + face.shiftX)
            y: Math.round(stage.height - Theme.dp(72) + face.shiftY)
        }

    }

    // the click that wakes it goes no further, and no pointer is drawn over a
    // dozing screen. a moving pointer is Aod's wakeWatch to answer: qt hands a
    // face appearing under a still pointer hover positions that jump further
    // than any jitter, and those woke it in its first frames (issue #135)
    MouseArea {
        id: catcher

        anchors.fill: parent
        enabled: Aod.dozing
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        cursorShape: Qt.BlankCursor
        onPressed: Aod.poke("click")
        onWheel: Aod.poke("wheel")
    }

    AodTokens {
        id: tokens
    }

}
