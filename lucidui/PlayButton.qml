import QtQuick
import qs

// the shell's play button, m3 expressive. square, it is a shape from the m3
// library, eased between pausedShape and playingShape, that squares up while it
// is held and springs back when let go; wider, it is a pill whose corners
// tighten the same way. the glyph turns between play and pause (SwapIcon), and
// hover and press tint the fill like a state layer. any swell is the shape's
// alone, so the glyph stays on the pixel grid, and a spin turns the drawn shape
// rather than rebuilding its outline every frame
Item {
    id: pb

    property bool playing: false
    property bool actionable: true
    // a button that cannot act still takes its own click: on the lock, a click
    // let through drops the field's focus and what was typed with it
    property bool swallowDisabled: false
    // square buttons: the m3 shapes at rest, and the one it squares up into
    property string pausedShape: "circle"
    property string playingShape: pb.pausedShape
    property string heldShape: "square"
    // degrees, for a shape that turns with what is playing (the lock's deck)
    property real spin: 0
    // wide buttons: corner radii at rest, and held
    property real pausedRadius: Math.min(pb.width, pb.height) / 2
    property real playingRadius: pb.pausedRadius
    property real heldRadius: Math.round(Math.min(pb.width, pb.height) * 0.24)
    property color color: Theme.accent
    property color glyphColor: Theme.fgAccent
    property real glyphSize: Math.round(Math.min(pb.width, pb.height) * 0.46)
    property real glyphFill: 1
    property string playGlyph: "play_arrow"
    property string pauseGlyph: "pause"
    // the glyph shown, when it is more than play and pause (a timer's replay)
    property string glyph: pb.playing ? pb.pauseGlyph : pb.playGlyph
    // the shape swells this much under the pointer; the state layer alone barely
    // shows on a saturated fill
    property real hoverScale: 1
    readonly property bool hovered: area.containsMouse && pb.actionable
    readonly property bool pressed: area.pressed && pb.actionable
    readonly property bool shaped: Math.abs(pb.width - pb.height) < 1
    // 0 paused, 1 playing, and 0 at rest, 1 held; both spring a little past
    property real playK: pb.playing ? 1 : 0
    property real holdK: 0
    property real hoverK: area.containsMouse && pb.actionable ? 1 : 0
    // a change of colour (a stopwatch starting) eases rather than cuts
    property color _base: pb.color
    readonly property color fill: Qt.tint(pb._base, Theme.alpha(pb.glyphColor, 0.08 * pb.hoverK + 0.1 * Math.max(0, Math.min(1, pb.holdK))))

    signal clicked()

    function _hold(down) {
        if (down) {
            letGo.stop();
            holdIn.start();
        } else {
            holdIn.stop();
            letGo.start();
        }
    }

    implicitWidth: Theme.dp(48)
    implicitHeight: Theme.dp(48)

    Behavior on playK {
        NumberAnimation {
            duration: Theme.durDefaultSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.curveDefaultSpatial
        }

    }

    Behavior on _base {
        ColorAnimation {
            duration: Theme.durDefaultEffects
        }

    }

    Behavior on hoverK {
        NumberAnimation {
            duration: Theme.durFastEffects
        }

    }

    // in quickly and a touch past square; out on a slower spring
    NumberAnimation {
        id: holdIn

        target: pb
        property: "holdK"
        to: 1
        duration: Theme.ms(260)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.curveFastSpatial
    }

    NumberAnimation {
        id: letGo

        target: pb
        property: "holdK"
        to: 0
        duration: Theme.durDefaultSpatial
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.curveDefaultSpatial
    }

    Item {
        id: body

        anchors.fill: parent
        scale: 1 + (pb.hoverScale - 1) * pb.hoverK

        MaterialShape {
            anchors.fill: parent
            visible: pb.shaped
            shape: pb.pausedShape
            to: pb.playingShape
            morph: pb.playK
            held: pb.heldShape
            hold: pb.holdK
            color: pb.fill
            // the held square sits straight, so the spin unwinds as it squares up
            rotation: pb.spin * (1 - Math.max(0, Math.min(1, pb.holdK)))
        }

        Rectangle {
            anchors.fill: parent
            visible: !pb.shaped
            antialiasing: true
            color: pb.fill
            radius: {
                var rest = pb.pausedRadius + (pb.playingRadius - pb.pausedRadius) * pb.playK;
                var r = rest + (pb.heldRadius - rest) * pb.holdK;
                return Math.max(0, Math.min(pb.height / 2, r));
            }
        }

    }

    // whole pixels, size and place, or the glyph is resampled soft
    SwapIcon {
        x: Math.round((pb.width - width) / 2)
        y: Math.round((pb.height - height) / 2)
        name: pb.glyph
        size: Math.round(pb.glyphSize)
        fill: pb.glyphFill
        color: pb.glyphColor
    }

    MouseArea {
        id: area

        anchors.fill: parent
        enabled: pb.actionable || pb.swallowDisabled
        hoverEnabled: pb.actionable
        cursorShape: pb.actionable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressedChanged: pb._hold(area.pressed && pb.actionable)
        onCanceled: pb._hold(false)
        onClicked: {
            if (pb.actionable)
                pb.clicked();

        }
    }

}
