import QtQuick
import qs

// caelestia-shell's liquid edge blend, in pure QML: the smooth-min union of
// every bar surface drawn only where it reaches past their plain union, so the
// bar, its pills and its open panels grow liquid necks and softened corners as
// they meet, part and move. shapes are { x, y, w, h, tl, tr, br, bl } in the
// parent's coordinates; the shader is built by support/shaders/liquid-edge.py
ShaderEffect {
    id: root

    property color color: Theme.bg
    // blend radius in pixels; 0 draws nothing
    property real smoothing: 0
    // how close two boxes may stand and still melt together
    property real joinGap: 1.5
    property var shapes: []
    // the item's own box to clip against; 0 falls back to the parent's
    property real boundWidth: 0
    property real boundHeight: 0

    readonly property var _layout: root._compute(root.shapes, root.smoothing, root.boundWidth > 0 ? root.boundWidth : (root.parent ? root.parent.width : 0), root.boundHeight > 0 ? root.boundHeight : (root.parent ? root.parent.height : 0))
    property var _rects: root._layout.rects
    property var _radii: root._layout.radii

    x: root._layout.x
    y: root._layout.y
    width: root._layout.w
    height: root._layout.h
    visible: root.smoothing > 0.01 && root._layout.count > 0
    property real areaX: root.x
    property real areaY: root.y
    property real areaW: root.width
    property real areaH: root.height
    property int shapeCount: root._layout.count

    Behavior on color {
        enabled: !Theme.paletteSwap

        ColorAnimation {
            duration: Theme.barMs(260)
            easing.type: Easing.OutCubic
        }

    }

    function _compute(list, k, boundW, boundH) {
        const MAX = 32;
        const rects = [];
        const radii = [];
        for (let i = 0; i < MAX; i++) {
            rects.push(Qt.vector4d(0, 0, 0, 0));
            radii.push(Qt.vector4d(0, 0, 0, 0));
        }
        let count = 0;
        let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
        if (list) {
            for (let i = 0; i < list.length && count < MAX; i++) {
                const s = list[i];
                if (!s || !(s.w > 0.5) || !(s.h > 0.5))
                    continue;

                const x = +s.x || 0;
                const y = +s.y || 0;
                const w = +s.w;
                const h = +s.h;
                const tl = Math.max(0, +s.tl || 0);
                const tr = Math.max(0, +s.tr || 0);
                const br = Math.max(0, +s.br || 0);
                const bl = Math.max(0, +s.bl || 0);
                rects[count] = Qt.vector4d(x, y, w, h);
                radii[count] = Qt.vector4d(tr, br, bl, tl);
                count++;
                x0 = Math.min(x0, x);
                y0 = Math.min(y0, y);
                x1 = Math.max(x1, x + w);
                y1 = Math.max(y1, y + h);
            }
        }
        if (count === 0)
            return { x: 0, y: 0, w: 0, h: 0, count: 0, rects: rects, radii: radii };

        const pad = Math.max(0, k) * 2 + 4;
        const bx0 = Math.max(0, Math.floor(x0 - pad));
        const by0 = Math.max(0, Math.floor(y0 - pad));
        const bx1 = boundW > 0 ? Math.min(boundW, Math.ceil(x1 + pad)) : Math.ceil(x1 + pad);
        const by1 = boundH > 0 ? Math.min(boundH, Math.ceil(y1 + pad)) : Math.ceil(y1 + pad);
        return { x: bx0, y: by0, w: Math.max(0, bx1 - bx0), h: Math.max(0, by1 - by0), count: count, rects: rects, radii: radii };
    }

    property vector4d r0: root._rects[0]
    property vector4d c0: root._radii[0]
    property vector4d r1: root._rects[1]
    property vector4d c1: root._radii[1]
    property vector4d r2: root._rects[2]
    property vector4d c2: root._radii[2]
    property vector4d r3: root._rects[3]
    property vector4d c3: root._radii[3]
    property vector4d r4: root._rects[4]
    property vector4d c4: root._radii[4]
    property vector4d r5: root._rects[5]
    property vector4d c5: root._radii[5]
    property vector4d r6: root._rects[6]
    property vector4d c6: root._radii[6]
    property vector4d r7: root._rects[7]
    property vector4d c7: root._radii[7]
    property vector4d r8: root._rects[8]
    property vector4d c8: root._radii[8]
    property vector4d r9: root._rects[9]
    property vector4d c9: root._radii[9]
    property vector4d r10: root._rects[10]
    property vector4d c10: root._radii[10]
    property vector4d r11: root._rects[11]
    property vector4d c11: root._radii[11]
    property vector4d r12: root._rects[12]
    property vector4d c12: root._radii[12]
    property vector4d r13: root._rects[13]
    property vector4d c13: root._radii[13]
    property vector4d r14: root._rects[14]
    property vector4d c14: root._radii[14]
    property vector4d r15: root._rects[15]
    property vector4d c15: root._radii[15]
    property vector4d r16: root._rects[16]
    property vector4d c16: root._radii[16]
    property vector4d r17: root._rects[17]
    property vector4d c17: root._radii[17]
    property vector4d r18: root._rects[18]
    property vector4d c18: root._radii[18]
    property vector4d r19: root._rects[19]
    property vector4d c19: root._radii[19]
    property vector4d r20: root._rects[20]
    property vector4d c20: root._radii[20]
    property vector4d r21: root._rects[21]
    property vector4d c21: root._radii[21]
    property vector4d r22: root._rects[22]
    property vector4d c22: root._radii[22]
    property vector4d r23: root._rects[23]
    property vector4d c23: root._radii[23]
    property vector4d r24: root._rects[24]
    property vector4d c24: root._radii[24]
    property vector4d r25: root._rects[25]
    property vector4d c25: root._radii[25]
    property vector4d r26: root._rects[26]
    property vector4d c26: root._radii[26]
    property vector4d r27: root._rects[27]
    property vector4d c27: root._radii[27]
    property vector4d r28: root._rects[28]
    property vector4d c28: root._radii[28]
    property vector4d r29: root._rects[29]
    property vector4d c29: root._radii[29]
    property vector4d r30: root._rects[30]
    property vector4d c30: root._radii[30]
    property vector4d r31: root._rects[31]
    property vector4d c31: root._radii[31]

    fragmentShader: Qt.resolvedUrl("shaders/liquid-edge.frag.qsb")
}
