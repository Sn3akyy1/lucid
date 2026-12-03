import QtQuick
import qs

// an Icon for a control whose glyph stands for its state (play and pause): a new
// name pops in rather than cutting. the old glyph shrinks and is gone within the
// first third, the new one grows in from half its size and lands with a little
// give. nothing turns: a play triangle turned 30 degrees already reads as
// pointing up, and 60 as pointing back. both are google's own glyphs at every
// moment; only their scale and opacity move
Item {
    id: si

    property string name: ""
    property real size: Theme.dp(20)
    property real fill: 0
    property color color: Theme.text
    property bool animateFill: true
    // off where a change should cut, as a plain Icon's does
    property bool animate: true
    // only a change between two of these turns, any other cuts. empty: every one turns
    property var turns: []
    property string _from: ""
    property string _to: ""
    // 0 the old glyph, 1 the new one; linear in time, eased below
    property real _k: 1
    readonly property real _outK: si._ease(si._k / 0.3)
    readonly property real _inK: si._back(si._clamp((si._k - 0.1) / 0.9))
    readonly property real _inFade: si._ease((si._k - 0.1) / 0.3)
    // Icon samples its layer smoothly while it is scaled only when told
    readonly property bool jellyWobbling: si._k < 1

    function _clamp(x) {
        return Math.max(0, Math.min(1, x));
    }

    function _ease(x) {
        var c = si._clamp(x);
        return 1 - Math.pow(1 - c, 3);
    }

    // out-back: lands a hair past its size and settles
    function _back(x) {
        var c1 = 1.4, c3 = c1 + 1, t = x - 1;
        return 1 + c3 * t * t * t + c1 * t * t;
    }

    function _turns(a, b) {
        if (si.turns.length === 0)
            return true;

        return si.turns.indexOf(a) >= 0 && si.turns.indexOf(b) >= 0;
    }

    implicitWidth: si.size
    implicitHeight: si.size
    width: si.size
    height: si.size
    onNameChanged: {
        if (si.name === si._to)
            return ;

        if (!si.animate || Theme.motionScale <= 0 || si._to === "" || si.name === "" || !si._turns(si._to, si.name)) {
            turn.stop();
            si._from = "";
            si._to = si.name;
            si._k = 1;
            return ;
        }
        // caught mid-turn: whichever glyph is mostly showing is the one leaving
        if (si._k >= 0.5 || si._from === "")
            si._from = si._to;

        si._to = si.name;
        si._k = 0;
        turn.restart();
    }
    Component.onCompleted: si._to = si.name

    NumberAnimation {
        id: turn

        target: si
        property: "_k"
        from: 0
        to: 1
        duration: Theme.ms(420)
    }

    // the glyph on its way out
    Item {
        anchors.fill: parent
        visible: si._k < 1 && si._from !== ""
        opacity: 1 - si._outK
        scale: 1 - 0.5 * si._outK

        Icon {
            anchors.centerIn: parent
            name: si._from
            size: si.size
            fill: si.fill
            color: si.color
            animateFill: false
        }

    }

    // the glyph it turns into, or the only one at rest
    Item {
        anchors.fill: parent
        opacity: si._k >= 1 ? 1 : si._inFade
        scale: si._k >= 1 ? 1 : 0.5 + 0.5 * si._inK

        Icon {
            anchors.centerIn: parent
            name: si._to
            size: si.size
            fill: si.fill
            color: si.color
            animateFill: si.animateFill
        }

    }

}
