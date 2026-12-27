import Quickshell
import qs

// one part a module hands over in its overlayRects, as part of the module's
// input or blur region. the module keeps a fixed pool of these, since a region
// can't be bound to a list
Region {
    id: part

    property var mod: null
    property bool blur: false
    // a bottom bar is mirrored, and the overlay counter-turns with it, so its
    // own coordinates already are the window's
    property bool mirrored: false
    property var rect: null

    readonly property real inset: part.blur ? 1 : 0
    readonly property real px: part.rect ? part.mod.x + part.rect.x : 0
    readonly property real py: part.rect ? (part.mirrored ? part.rect.y : part.mod.y + part.rect.y) : 0
    readonly property real pw: part.rect ? part.rect.w : 0
    readonly property real ph: part.rect ? part.rect.h : 0
    readonly property real pr: part.rect ? part.rect.r : 0

    function lo(v) {
        return Math.ceil(v - 0.002);
    }

    function hi(v) {
        return Math.floor(v + 0.002);
    }

    Region {
        x: part.rect ? part.lo(part.px + part.inset) : 0
        y: part.rect ? part.lo(part.py + part.inset) : 0
        width: part.rect ? Math.max(0, part.hi(part.px + part.pw - part.inset) - part.lo(part.px + part.inset)) : 0
        height: part.rect ? Math.max(0, part.hi(part.py + part.ph - part.inset) - part.lo(part.py + part.inset)) : 0
        radius: part.rect ? Math.max(0, part.pr - part.inset) : 0
    }

    // bands put the flat edges back, stopping short of the rounder corners
    Region {
        x: part.rect ? part.lo(part.px + part.pr) : 0
        y: part.rect ? part.lo(part.py) : 0
        width: (part.blur && part.rect) ? Math.max(0, part.hi(part.px + part.pw - part.pr) - part.lo(part.px + part.pr)) : 0
        height: part.rect ? Math.max(0, part.hi(part.py + part.ph) - part.lo(part.py)) : 0
    }

    Region {
        x: part.rect ? part.lo(part.px) : 0
        y: part.rect ? part.lo(part.py + part.pr) : 0
        width: (part.blur && part.rect) ? Math.max(0, part.hi(part.px + part.pw) - part.lo(part.px)) : 0
        height: part.rect ? Math.max(0, part.hi(part.py + part.ph - part.pr) - part.lo(part.py + part.pr)) : 0
    }

}
