import QtQuick

// horizon: one band across the screen holds the day: the time at its left,
// a row in its middle, the sign-in at its right. a row above and one below
// keep the rest, and the wallpaper has everything else
Item {
    id: p

    property var stage: null
    readonly property alias authHost: auth
    readonly property real pad: p.stage.pad
    readonly property real fk: p.stage.focusK
    readonly property bool low: p.stage.presetOpt("place") === "low"
    readonly property real padX: p.dp(44)
    readonly property real padY: p.dp(32)
    readonly property real authW: Math.round(Math.max(p.dp(300), Math.min(p.dp(380), p.width * 0.22)))
    readonly property real heroW: Math.round(p.width * 0.3)
    // edge to edge, short of an ultrawide, where it would only spread thin
    readonly property real bandW: Math.round(Math.min(p.width - p.pad * 2, p.dp(1840)))
    // the band is as tall as the tallest thing in it
    readonly property real bandH: Math.max(hero.height, mid.height, auth.height, p.dp(88)) + p.padY * 2
    readonly property real bandY: Math.round((p.low ? p.height * 0.64 : p.height * 0.5) - p.bandH / 2)
    readonly property real heroRight: band.x + p.padX + hero.width
    readonly property real authLeft: band.x + p.bandW - p.padX - p.authW
    // picked while the lock is already up, the band sweeps in on its own
    property real enter: 1
    readonly property real bandIn: p.stage.rv(0.02) * p.enter

    function dp(px) {
        return p.stage.dp(px);
    }

    Component.onCompleted: {
        if (p.stage.flipOk) {
            p.enter = 0;
            enterAnim.start();
        }
    }

    NumberAnimation {
        id: enterAnim

        target: p
        property: "enter"
        to: 1
        duration: p.stage.theme.ms(520)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: p.stage.theme.easeEmphasizedDecel
    }

    Slot {
        stage: p.stage
        slotId: "top"
        row: true
        align: Qt.AlignHCenter
        x: (p.width - width) / 2
        y: p.pad
        maxWidth: Math.round(p.width * 0.6)
        gap: p.dp(18)
        delay: 0.3
        rise: -p.dp(24)
    }

    // the band: solid, drawn open from the middle on the way in
    Rectangle {
        id: band

        x: Math.round((p.width - p.bandW) / 2)
        y: p.bandY
        width: p.bandW
        height: p.bandH
        radius: p.stage.theme.shapeXxl
        color: p.stage.theme.card
        opacity: p.bandIn

        Behavior on y {
            enabled: p.stage.flipOk && (p.fk <= 0 || p.fk >= 1)

            NumberAnimation {
                duration: p.stage.theme.ms(520)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: p.stage.theme.curveDefaultSpatial
            }

        }

        Behavior on height {
            enabled: p.stage.flipOk && (p.fk <= 0 || p.fk >= 1)

            NumberAnimation {
                duration: p.stage.theme.ms(520)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: p.stage.theme.curveDefaultSpatial
            }

        }

        transform: Scale {
            origin.x: band.width / 2
            origin.y: band.height / 2
            xScale: 0.9 + 0.1 * p.bandIn
        }

    }

    Slot {
        id: hero

        stage: p.stage
        slotId: "hero"
        onCard: true
        align: Qt.AlignLeft
        x: band.x + p.padX
        y: band.y + (band.height - height) / 2
        maxWidth: p.heroW
        maxHeight: Math.round(p.height * 0.5)
        gap: p.dp(8)
        delay: 0.08
        dim: 0
        shrinkTo: 0.82
        rise: 0
        riseX: -p.dp(36)
    }

    Slot {
        id: mid

        stage: p.stage
        slotId: "band"
        row: true
        onCard: true
        align: Qt.AlignHCenter
        x: Math.round(p.heroRight + (p.authLeft - p.heroRight - width) / 2)
        y: band.y + (band.height - height) / 2
        maxWidth: Math.max(p.dp(160), p.authLeft - p.heroRight - p.dp(64))
        maxHeight: Math.round(p.height * 0.5)
        gap: p.dp(36)
        delay: 0.18
        dim: 0.55
        rise: p.dp(18)
    }

    AuthHost {
        id: auth

        stage: p.stage
        authStyle: "row"
        width: p.authW
        x: p.authLeft
        y: band.y + (band.height - height) / 2
        opacity: p.stage.rv(0.22)

        transform: Translate {
            x: (1 - p.stage.rv(0.22)) * 36
        }

    }

    Slot {
        stage: p.stage
        slotId: "foot"
        row: true
        align: Qt.AlignHCenter
        x: (p.width - width) / 2
        y: p.height - p.pad - height
        maxWidth: Math.round(p.width * 0.7)
        gap: p.dp(20)
        delay: 0.42
        rise: p.dp(26)
    }

}
