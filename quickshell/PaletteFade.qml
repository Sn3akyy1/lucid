import QtQuick
import qs

// drop into a window's root to carry it across palette swaps: the colours ease
// from the old palette to the new while the content stays live. it captures the
// window just before the swap (this item) and again on the first frame after it
// (`afterShot`); then the window draws through a blend (shaders/palette-blend)
// that crossfades a pixel from the first capture while it still matches the
// second, which is to say it is the same content only recoloured, and draws it
// live the moment it no longer does. whatever moves or changes meanwhile (the
// wallpaper strip being browsed, a visualiser, a clock) never freezes or doubles.
// background it uncovers fades along with the rest: the blend knows each of
// Theme's colours before and after, and a changed pixel that is a flat patch of
// exactly one of them takes that colour's old self. colour Behaviors sit the
// swap out (Theme.paletteSwap), so the second capture holds the new colours.
// ShaderEffectSources, because grabToImage refuses a window's content item
ShaderEffectSource {
    id: fade

    // false while the window is not on screen, so it neither captures nor holds
    property bool active: true
    property bool _capturing: false
    property bool _blending: false
    // 0 the old colours, 1 the new
    property real progress: 0
    // the capture after the swap has landed
    property bool _armed: false
    // Theme's colours by name, before the swap
    property var _before: ({})
    // the blend's colour pairs: each colour now, and what it was
    property var _n: fade._unset()
    property var _o: fade._unset()

    // every colour Theme hands out, by name
    function _colours() {
        var out = {};
        for (var k in Theme) {
            var v = Theme[k];
            if (v !== null && typeof v === "object" && v.r !== undefined && v.hsvHue !== undefined)
                out[k] = [v.r, v.g, v.b];

        }
        return out;
    }

    // pairs no pixel can be near
    function _unset() {
        var out = [];
        for (var i = 0; i < 64; i++)
            out.push(Qt.vector4d(-10, -10, -10, 0));
        return out;
    }

    // one pair per colour now; roles that came to share one take the mean of
    // where they came from. the ones that moved furthest first, if too many
    function _pairs(after) {
        var groups = {}, order = [];
        for (var k in after) {
            var a = after[k], b = fade._before[k];
            if (!b)
                continue;

            var key = Math.round(a[0] * 255) + "," + Math.round(a[1] * 255) + "," + Math.round(a[2] * 255);
            if (!groups[key]) {
                groups[key] = {
                    "a": a,
                    "b": [0, 0, 0],
                    "n": 0
                };
                order.push(key);
            }
            var g = groups[key];
            g.b = [g.b[0] + b[0], g.b[1] + b[1], g.b[2] + b[2]];
            g.n++;
        }
        var reach = function(key) {
            var g = groups[key];
            return Math.abs(g.b[0] / g.n - g.a[0]) + Math.abs(g.b[1] / g.n - g.a[1]) + Math.abs(g.b[2] / g.n - g.a[2]);
        };
        order.sort(function(x, y) {
            return reach(y) - reach(x);
        });
        var n = fade._unset(), o = fade._unset();
        for (var i = 0; i < Math.min(64, order.length); i++) {
            var gg = groups[order[i]];
            n[i] = Qt.vector4d(gg.a[0], gg.a[1], gg.a[2], 1);
            o[i] = Qt.vector4d(gg.b[0] / gg.n, gg.b[1] / gg.n, gg.b[2] / gg.n, 1);
        }
        fade._n = n;
        fade._o = o;
    }

    function _blend(on) {
        var host = fade.parent;
        if (!host)
            return ;

        if (on && !fade._blending) {
            fade._blending = true;
            host.layer.effect = blendEffect;
            host.layer.enabled = true;
        } else if (!on && fade._blending) {
            fade._blending = false;
            host.layer.enabled = false;
            host.layer.effect = null;
        }
    }

    function _reset() {
        fadeIn.stop();
        if (fade._capturing)
            Theme.releaseRecolour();

        fade._capturing = false;
        fade._armed = false;
        fade._blend(false);
        fade.sourceItem = null;
        afterShot.sourceItem = null;
        fade.progress = 0;
        fade._n = fade._unset();
        fade._o = fade._unset();
    }

    // parked just past the window's edge, so it is never in its own capture nor
    // in the window's layer; no source at rest, so no texture is held between swaps
    x: parent ? parent.width + 1 : 0
    y: 0
    width: parent ? parent.width : 0
    height: parent ? parent.height : 0
    sourceItem: null
    live: false
    recursive: true
    hideSource: false
    visible: fade._capturing || fade._blending
    onScheduledUpdateCompleted: {
        if (!fade._capturing)
            return ;

        if (!Theme.recolourPending) {
            fade._reset();
            return ;
        }
        // the window draws through the blend from here on, as the capture until
        // the swap has been caught too
        fade._capturing = false;
        fade._blend(true);
        Theme.releaseRecolour();
    }

    // the window on the first frame in its new colours
    ShaderEffectSource {
        id: afterShot

        x: 0
        y: 0
        width: fade.width
        height: fade.height
        sourceItem: null
        live: false
        recursive: true
        hideSource: false
        visible: fade._blending
        onScheduledUpdateCompleted: {
            if (fade._blending && afterShot.sourceItem !== null)
                fade._armed = true;

        }
    }

    NumberAnimation {
        id: fadeIn

        target: fade
        property: "progress"
        from: 0
        to: 1
        duration: Theme.recolourMs
        // awww's own fade curve, so the colours move with the wallpaper
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.54, 0, 0.34, 0.99, 1, 1]
        onFinished: fade._reset()
    }

    Component {
        id: blendEffect

        ShaderEffect {
            property var before: fade
            property var after: afterShot
            property real progress: fade.progress
            property real armed: fade._armed ? 1 : 0
            property size texel: Qt.size(1 / Math.max(1, width), 1 / Math.max(1, height))
            property vector4d n0: fade._n[0]
            property vector4d n1: fade._n[1]
            property vector4d n2: fade._n[2]
            property vector4d n3: fade._n[3]
            property vector4d n4: fade._n[4]
            property vector4d n5: fade._n[5]
            property vector4d n6: fade._n[6]
            property vector4d n7: fade._n[7]
            property vector4d n8: fade._n[8]
            property vector4d n9: fade._n[9]
            property vector4d n10: fade._n[10]
            property vector4d n11: fade._n[11]
            property vector4d n12: fade._n[12]
            property vector4d n13: fade._n[13]
            property vector4d n14: fade._n[14]
            property vector4d n15: fade._n[15]
            property vector4d n16: fade._n[16]
            property vector4d n17: fade._n[17]
            property vector4d n18: fade._n[18]
            property vector4d n19: fade._n[19]
            property vector4d n20: fade._n[20]
            property vector4d n21: fade._n[21]
            property vector4d n22: fade._n[22]
            property vector4d n23: fade._n[23]
            property vector4d n24: fade._n[24]
            property vector4d n25: fade._n[25]
            property vector4d n26: fade._n[26]
            property vector4d n27: fade._n[27]
            property vector4d n28: fade._n[28]
            property vector4d n29: fade._n[29]
            property vector4d n30: fade._n[30]
            property vector4d n31: fade._n[31]
            property vector4d n32: fade._n[32]
            property vector4d n33: fade._n[33]
            property vector4d n34: fade._n[34]
            property vector4d n35: fade._n[35]
            property vector4d n36: fade._n[36]
            property vector4d n37: fade._n[37]
            property vector4d n38: fade._n[38]
            property vector4d n39: fade._n[39]
            property vector4d n40: fade._n[40]
            property vector4d n41: fade._n[41]
            property vector4d n42: fade._n[42]
            property vector4d n43: fade._n[43]
            property vector4d n44: fade._n[44]
            property vector4d n45: fade._n[45]
            property vector4d n46: fade._n[46]
            property vector4d n47: fade._n[47]
            property vector4d n48: fade._n[48]
            property vector4d n49: fade._n[49]
            property vector4d n50: fade._n[50]
            property vector4d n51: fade._n[51]
            property vector4d n52: fade._n[52]
            property vector4d n53: fade._n[53]
            property vector4d n54: fade._n[54]
            property vector4d n55: fade._n[55]
            property vector4d n56: fade._n[56]
            property vector4d n57: fade._n[57]
            property vector4d n58: fade._n[58]
            property vector4d n59: fade._n[59]
            property vector4d n60: fade._n[60]
            property vector4d n61: fade._n[61]
            property vector4d n62: fade._n[62]
            property vector4d n63: fade._n[63]
            property vector4d o0: fade._o[0]
            property vector4d o1: fade._o[1]
            property vector4d o2: fade._o[2]
            property vector4d o3: fade._o[3]
            property vector4d o4: fade._o[4]
            property vector4d o5: fade._o[5]
            property vector4d o6: fade._o[6]
            property vector4d o7: fade._o[7]
            property vector4d o8: fade._o[8]
            property vector4d o9: fade._o[9]
            property vector4d o10: fade._o[10]
            property vector4d o11: fade._o[11]
            property vector4d o12: fade._o[12]
            property vector4d o13: fade._o[13]
            property vector4d o14: fade._o[14]
            property vector4d o15: fade._o[15]
            property vector4d o16: fade._o[16]
            property vector4d o17: fade._o[17]
            property vector4d o18: fade._o[18]
            property vector4d o19: fade._o[19]
            property vector4d o20: fade._o[20]
            property vector4d o21: fade._o[21]
            property vector4d o22: fade._o[22]
            property vector4d o23: fade._o[23]
            property vector4d o24: fade._o[24]
            property vector4d o25: fade._o[25]
            property vector4d o26: fade._o[26]
            property vector4d o27: fade._o[27]
            property vector4d o28: fade._o[28]
            property vector4d o29: fade._o[29]
            property vector4d o30: fade._o[30]
            property vector4d o31: fade._o[31]
            property vector4d o32: fade._o[32]
            property vector4d o33: fade._o[33]
            property vector4d o34: fade._o[34]
            property vector4d o35: fade._o[35]
            property vector4d o36: fade._o[36]
            property vector4d o37: fade._o[37]
            property vector4d o38: fade._o[38]
            property vector4d o39: fade._o[39]
            property vector4d o40: fade._o[40]
            property vector4d o41: fade._o[41]
            property vector4d o42: fade._o[42]
            property vector4d o43: fade._o[43]
            property vector4d o44: fade._o[44]
            property vector4d o45: fade._o[45]
            property vector4d o46: fade._o[46]
            property vector4d o47: fade._o[47]
            property vector4d o48: fade._o[48]
            property vector4d o49: fade._o[49]
            property vector4d o50: fade._o[50]
            property vector4d o51: fade._o[51]
            property vector4d o52: fade._o[52]
            property vector4d o53: fade._o[53]
            property vector4d o54: fade._o[54]
            property vector4d o55: fade._o[55]
            property vector4d o56: fade._o[56]
            property vector4d o57: fade._o[57]
            property vector4d o58: fade._o[58]
            property vector4d o59: fade._o[59]
            property vector4d o60: fade._o[60]
            property vector4d o61: fade._o[61]
            property vector4d o62: fade._o[62]
            property vector4d o63: fade._o[63]

            fragmentShader: Qt.resolvedUrl("shaders/palette-blend.frag.qsb")
        }

    }

    Connections {
        function onRecolourRequested() {
            // a fade still running gives way: the next starts from the window as it is
            fade._reset();
            var host = fade.parent;
            if (!fade.active || !host || host.width < 1 || host.height < 1)
                return ;

            fade._before = fade._colours();
            Theme.holdRecolour();
            fade._capturing = true;
            fade.sourceItem = host;
            fade.scheduleUpdate();
        }

        // the new colours are in and not yet drawn: the next frame is caught,
        // and the blend learns what each colour was
        function onPaletteSwapped() {
            if (!fade._blending)
                return ;

            fade._pairs(fade._colours());
            afterShot.sourceItem = fade.parent;
            afterShot.scheduleUpdate();
        }

        function onRecoloured() {
            // Theme gave up waiting on this capture, so it would hold new colours
            if (fade._capturing)
                fade._reset();
            else if (fade._blending)
                fadeIn.restart();
        }

        target: Theme
    }

}
