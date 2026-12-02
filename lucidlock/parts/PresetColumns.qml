import QtQuick

// columns: the whole day at once. the time in the middle with the sign-in
// low under it, a column down each side, a row along the top and one in the
// bottom corner. while typing the sides step back and the time rises
Item {
    id: p

    property var stage: null
    readonly property alias authHost: auth
    readonly property real pad: p.stage.pad
    readonly property real fk: p.stage.focusK
    // the columns gather in toward the middle on an ultrawide
    readonly property real edge: Math.round(Math.max(p.pad + p.dp(14), (p.width - p.dp(2200)) / 2))
    readonly property real colW: Math.round(Math.max(p.dp(280), Math.min(p.dp(420), p.width * 0.23)))
    readonly property real midW: p.width - (p.edge + p.colW + p.dp(40)) * 2
    // the band the columns centre in, between the top row and the bottom
    readonly property real bandTop: p.pad + (topRow.height > 0 ? topRow.height + p.dp(36) : p.dp(28))
    readonly property real bandBottom: p.height - p.pad - Math.max(foot.height, p.dp(40)) - p.dp(36)
    // the middle column centres above the sign-in at rest
    readonly property real midBottom: auth.y - p.dp(28)
    readonly property real restY: p.bandTop + Math.max(0, (p.midBottom - p.bandTop - hero.height) / 2)
    readonly property real typingY: p.bandTop

    function dp(px) {
        return p.stage.dp(px);
    }

    function colY(h) {
        return Math.round(p.bandTop + Math.max(0, (p.bandBottom - p.bandTop - h) / 2));
    }

    Slot {
        id: topRow

        stage: p.stage
        slotId: "top"
        row: true
        align: Qt.AlignHCenter
        x: (p.width - width) / 2
        y: p.pad
        maxWidth: Math.round(p.width * 0.6)
        gap: p.dp(18)
        delay: 0
        rise: -p.dp(24)
    }

    Slot {
        stage: p.stage
        slotId: "left"
        align: Qt.AlignLeft
        x: p.edge
        y: p.colY(height)
        maxWidth: p.colW
        maxHeight: p.bandBottom - p.bandTop
        gap: p.dp(28)
        delay: 0.16
        dim: 0.7
        rise: 0
        riseX: -p.dp(44)
    }

    Slot {
        id: hero

        stage: p.stage
        slotId: "hero"
        align: Qt.AlignHCenter
        x: (p.width - width) / 2
        y: p.restY + (p.typingY - p.restY) * p.fk
        maxWidth: p.midW
        gap: p.dp(16)
        delay: 0.06
        dim: 0
        shrinkTo: 0.62
    }

    Slot {
        stage: p.stage
        slotId: "right"
        align: Qt.AlignRight
        x: p.width - p.edge - width
        y: p.colY(height)
        maxWidth: p.colW
        maxHeight: p.bandBottom - p.bandTop
        gap: p.dp(22)
        delay: 0.22
        dim: 0.7
        rise: 0
        riseX: p.dp(44)
    }

    AuthHost {
        id: auth

        stage: p.stage
        authStyle: "bare"
        collapse: 1 - p.fk
        width: Math.round(Math.min(p.dp(380), p.midW * 0.8))
        x: (p.width - width) / 2
        y: p.height - p.pad - p.dp(18) - height
        opacity: p.stage.rv(0.24)

        transform: Translate {
            y: (1 - p.stage.rv(0.24)) * 36
        }

    }

    Slot {
        id: foot

        stage: p.stage
        slotId: "foot"
        row: true
        align: Qt.AlignLeft
        x: p.edge
        y: p.height - p.pad - height
        maxWidth: Math.round(p.width * 0.26)
        gap: p.dp(14)
        delay: 0.5
        rise: p.dp(30)
    }

}
