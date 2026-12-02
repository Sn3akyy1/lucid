import QtQuick

// island: one card floating in the middle holds the time, the sign-in and a
// slot under it; the corners and a row along the bottom keep the rest. the
// card is as tall as what it holds, so typing shrinks the clock and the card
// draws in round it
Item {
    id: p

    property var stage: null
    readonly property alias authHost: auth
    readonly property real pad: p.stage.pad
    readonly property real fk: p.stage.focusK
    readonly property real cornerW: Math.round(p.width * 0.28)
    readonly property real cardW: Math.round(Math.max(p.dp(360), Math.min(p.dp(450), p.width * 0.27)))
    readonly property real cardPad: p.dp(34)
    readonly property real inner: p.cardW - p.cardPad * 2
    readonly property real gapIn: p.dp(26)
    // what the card holds, stacked
    readonly property real heroH: hero.height
    readonly property real authY: p.heroH > 0 ? p.heroH + p.gapIn : 0
    readonly property real underY: p.authY + auth.height + (under.height > 0 ? p.gapIn : 0)
    readonly property real cardH: p.underY + under.height + p.cardPad * 2
    // centred in the band between the top corners and the bottom row
    readonly property real bandTop: p.pad + p.dp(48)
    readonly property real bandBottom: (foot.height > 0 ? foot.y : p.height - p.pad) - p.dp(28)
    readonly property real cardY: Math.round(p.bandTop + Math.max(0, (p.bandBottom - p.bandTop - p.cardH) / 2))
    // a widget in or out eases the card to its new size; the clock shrinking
    // while typing is followed directly, never eased a second time
    readonly property bool glide: p.stage.flipOk && (p.fk <= 0 || p.fk >= 1)
    readonly property int glideMs: p.stage.theme.ms(520)

    function dp(px) {
        return p.stage.dp(px);
    }

    Slot {
        stage: p.stage
        slotId: "topLeft"
        align: Qt.AlignLeft
        x: p.pad + p.dp(8)
        y: p.pad
        maxWidth: p.cornerW
        delay: 0.16
        rise: -p.dp(24)
    }

    Slot {
        stage: p.stage
        slotId: "topRight"
        align: Qt.AlignRight
        x: p.width - p.pad - width
        y: p.pad
        maxWidth: p.cornerW
        delay: 0.2
        rise: -p.dp(24)
    }

    // the island: a solid surface, rising into place
    Rectangle {
        id: card

        x: Math.round((p.width - p.cardW) / 2)
        y: p.cardY
        width: p.cardW
        height: p.cardH
        radius: p.stage.theme.shapeXxl
        color: p.stage.theme.card
        opacity: p.stage.rv(0.02)
        scale: 0.94 + 0.06 * p.stage.rv(0.02)

        Behavior on y {
            enabled: p.glide

            NumberAnimation {
                duration: p.glideMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: p.stage.theme.curveDefaultSpatial
            }

        }

        Behavior on height {
            enabled: p.glide

            NumberAnimation {
                duration: p.glideMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: p.stage.theme.curveDefaultSpatial
            }

        }

        transform: Translate {
            y: (1 - p.stage.rv(0.02)) * p.dp(40)
        }

    }

    // what the card holds, riding its drawn edge
    Item {
        id: inside

        x: card.x + p.cardPad
        y: card.y + p.cardPad
        width: p.inner
        height: card.height - p.cardPad * 2

        transform: Translate {
            y: (1 - p.stage.rv(0.02)) * p.dp(40)
        }

        Slot {
            id: hero

            stage: p.stage
            slotId: "hero"
            onCard: true
            align: Qt.AlignHCenter
            x: (inside.width - width) / 2
            y: 0
            maxWidth: p.inner
            gap: p.dp(12)
            delay: 0.1
            dim: 0
            shrinkTo: 0.7
            rise: p.dp(16)
        }

        AuthHost {
            id: auth

            stage: p.stage
            authStyle: "sheet"
            width: p.inner
            y: p.authY
            opacity: p.stage.rv(0.18)

            transform: Translate {
                y: (1 - p.stage.rv(0.18)) * 26
            }

        }

        Slot {
            id: under

            stage: p.stage
            slotId: "card"
            onCard: true
            align: Qt.AlignHCenter
            x: (inside.width - width) / 2
            y: p.underY
            maxWidth: p.inner
            maxHeight: Math.round(p.height * 0.3)
            gap: p.dp(14)
            delay: 0.3
            dim: 0.6
            rise: p.dp(20)
        }

    }

    Slot {
        id: foot

        stage: p.stage
        slotId: "foot"
        row: true
        align: Qt.AlignHCenter
        x: (p.width - width) / 2
        y: p.height - p.pad - height
        maxWidth: Math.round(p.width * 0.6)
        gap: p.dp(18)
        delay: 0.42
        rise: p.dp(26)
    }

}
