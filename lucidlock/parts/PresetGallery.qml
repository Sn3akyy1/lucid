import QtQuick

// gallery: the wallpaper first. the time sits low in one corner, the sign-in
// as one line in the other with a column over it and a row beside it, and a
// single slot keeps the top corner above it
Item {
    id: p

    property var stage: null
    readonly property alias authHost: auth
    readonly property real pad: p.stage.pad
    readonly property real fk: p.stage.focusK
    readonly property bool onRight: p.stage.presetOpt("side") === "right"
    readonly property real edge: p.pad + p.dp(14)
    readonly property real authW: Math.round(Math.max(p.dp(300), Math.min(p.dp(380), p.width * 0.24)))
    // the line through the sign-in's face and field, that the row beside it sits on
    readonly property real lineY: auth.y + p.dp(28)
    // which way the sign-in's side reads: away from the time
    readonly property int sideAlign: p.onRight ? Qt.AlignLeft : Qt.AlignRight

    function dp(px) {
        return p.stage.dp(px);
    }

    Slot {
        id: hero

        stage: p.stage
        slotId: "hero"
        align: p.onRight ? Qt.AlignRight : Qt.AlignLeft
        x: p.onRight ? p.width - p.edge - width : p.edge
        y: p.height - p.pad - height
        maxWidth: Math.round(p.width * 0.5)
        maxHeight: Math.round(p.height * 0.7)
        gap: p.dp(10)
        delay: 0.06
        dim: 0
        shrinkTo: 0.62
        rise: p.dp(34)
    }

    // the top corner over the sign-in
    Slot {
        stage: p.stage
        slotId: "corner"
        align: p.sideAlign
        x: p.onRight ? p.edge : p.width - p.edge - width
        y: p.pad
        maxWidth: Math.round(p.width * 0.32)
        delay: 0.2
        dim: 0.6
        rise: -p.dp(24)
    }

    // a column standing on the sign-in
    Slot {
        id: side

        stage: p.stage
        slotId: "side"
        align: p.sideAlign
        x: p.onRight ? auth.x : auth.x + auth.width - width
        y: auth.y - p.dp(30) - height
        maxWidth: Math.round(Math.max(p.authW, Math.min(p.dp(440), p.width * 0.28)))
        maxHeight: Math.max(p.dp(160), auth.y - p.pad * 2 - p.dp(90))
        gap: p.dp(16)
        delay: 0.28
        dim: 0.55
        rise: 0
        riseX: p.onRight ? -p.dp(36) : p.dp(36)
    }

    // the row beside the sign-in, toward the middle of the screen
    Slot {
        id: foot

        stage: p.stage
        slotId: "foot"
        row: true
        align: p.sideAlign
        x: p.onRight ? auth.x + auth.width + p.dp(32) : auth.x - p.dp(32) - width
        y: Math.round(Math.min(p.height - p.pad - height, p.lineY - height / 2))
        maxWidth: Math.round(p.width * 0.26)
        gap: p.dp(14)
        delay: 0.4
        rise: p.dp(26)
    }

    AuthHost {
        id: auth

        stage: p.stage
        authStyle: "row"
        width: p.authW
        x: p.onRight ? p.edge : p.width - p.edge - p.authW
        y: p.height - p.pad - height
        opacity: p.stage.rv(0.26)

        transform: Translate {
            y: (1 - p.stage.rv(0.26)) * 26
        }

    }

}
