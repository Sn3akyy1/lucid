import QtQuick
import qs

// the marker on one screen's desk. the strokes already down sit on one canvas,
// redrawn only when they change; the one under the pointer gets its own, so a
// long session of scribbles never repaints them all on every move
Item {
    id: ink

    required property string screenName
    // the marker is in the hand on this screen
    readonly property bool active: Desk.drawingOn === ink.screenName
    readonly property var strokes: Desk.strokesOn(ink.screenName)
    property var live: []

    // a highlighter is a wide, see-through pen
    function widthOf(s) {
        return s.tool === "highlighter" ? s.size * 4 : s.size;
    }

    readonly property var shapes: ["rect", "ellipse", "arrow", "line"]

    function isShape(tool) {
        return ink.shapes.indexOf(tool) >= 0;
    }

    // a shape is stored as its two corners (or ends); Shift makes it square,
    // round or snaps the line to 45 degrees
    function shaped(tool, x0, y0, x, y, even) {
        if (!even)
            return [x0, y0, x, y];

        let dx = x - x0;
        let dy = y - y0;
        if (tool === "rect" || tool === "ellipse") {
            const d = Math.max(Math.abs(dx), Math.abs(dy));
            return [x0, y0, x0 + Math.sign(dx || 1) * d, y0 + Math.sign(dy || 1) * d];
        }
        const a = Math.round(Math.atan2(dy, dx) / (Math.PI / 4)) * (Math.PI / 4);
        const len = Math.hypot(dx, dy);
        return [x0, y0, Math.round(x0 + Math.cos(a) * len), Math.round(y0 + Math.sin(a) * len)];
    }

    // a shape as a polyline, for the eraser to find it by its outline
    function outline(s) {
        if (!ink.isShape(s.tool))
            return s.pts;

        const [x0, y0, x1, y1] = s.pts;
        if (s.tool === "rect")
            return [x0, y0, x1, y0, x1, y1, x0, y1, x0, y0];

        if (s.tool === "ellipse") {
            const out = [];
            const cx = (x0 + x1) / 2;
            const cy = (y0 + y1) / 2;
            const rx = Math.abs(x1 - x0) / 2;
            const ry = Math.abs(y1 - y0) / 2;
            for (let i = 0; i <= 48; i++) {
                const t = i / 48 * Math.PI * 2;
                out.push(cx + Math.cos(t) * rx, cy + Math.sin(t) * ry);
            }
            return out;
        }
        return [x0, y0, x1, y1];
    }

    function traceShape(ctx, s) {
        const [x0, y0, x1, y1] = s.pts;
        ctx.save();
        ctx.strokeStyle = s.color;
        ctx.lineWidth = s.size;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";
        ctx.beginPath();
        if (s.tool === "rect") {
            ctx.rect(Math.min(x0, x1), Math.min(y0, y1), Math.abs(x1 - x0), Math.abs(y1 - y0));
        } else if (s.tool === "ellipse") {
            ctx.ellipse(Math.min(x0, x1), Math.min(y0, y1), Math.abs(x1 - x0), Math.abs(y1 - y0));
        } else {
            ctx.moveTo(x0, y0);
            ctx.lineTo(x1, y1);
            if (s.tool === "arrow" && Math.hypot(x1 - x0, y1 - y0) > 2) {
                const a = Math.atan2(y1 - y0, x1 - x0);
                const head = Math.max(Theme.dp(12), s.size * 4);
                for (const side of [-1, 1]) {
                    ctx.moveTo(x1, y1);
                    ctx.lineTo(x1 - Math.cos(a + side * 0.5) * head, y1 - Math.sin(a + side * 0.5) * head);
                }
            }
        }
        ctx.stroke();
        ctx.restore();
    }

    function trace(ctx, s) {
        if (ink.isShape(s.tool)) {
            if (s.pts && s.pts.length === 4)
                ink.traceShape(ctx, s);

            return ;
        }
        const p = s.pts;
        if (!p || p.length < 2)
            return ;

        ctx.save();
        ctx.globalAlpha = s.tool === "highlighter" ? 0.35 : 1;
        ctx.strokeStyle = s.color;
        ctx.fillStyle = s.color;
        ctx.lineWidth = ink.widthOf(s);
        ctx.lineCap = "round";
        ctx.lineJoin = "round";
        if (p.length === 2) {
            ctx.beginPath();
            ctx.arc(p[0], p[1], ink.widthOf(s) / 2, 0, Math.PI * 2);
            ctx.fill();
            ctx.restore();
            return ;
        }
        // through the midpoints, so a quick scribble comes out as a curve
        ctx.beginPath();
        ctx.moveTo(p[0], p[1]);
        for (let i = 2; i < p.length - 2; i += 2) {
            const mx = (p[i] + p[i + 2]) / 2;
            const my = (p[i + 1] + p[i + 3]) / 2;
            ctx.quadraticCurveTo(p[i], p[i + 1], mx, my);
        }
        ctx.lineTo(p[p.length - 2], p[p.length - 1]);
        ctx.stroke();
        ctx.restore();
    }

    function distToSegment(px, py, ax, ay, bx, by) {
        const dx = bx - ax;
        const dy = by - ay;
        const len = dx * dx + dy * dy;
        const t = len > 0 ? Math.max(0, Math.min(1, ((px - ax) * dx + (py - ay) * dy) / len)) : 0;
        return Math.hypot(px - (ax + t * dx), py - (ay + t * dy));
    }

    // the eraser takes whole strokes, the topmost one it touches
    function eraseAt(x, y) {
        const list = ink.strokes;
        for (let k = list.length - 1; k >= 0; k--) {
            const s = list[k];
            const reach = ink.widthOf(s) / 2 + Theme.dp(8);
            const p = ink.outline(s);
            for (let i = 0; i + 1 < p.length; i += 2) {
                const bx = i + 3 < p.length ? p[i + 2] : p[i];
                const by = i + 3 < p.length ? p[i + 3] : p[i + 1];
                if (ink.distToSegment(x, y, p[i], p[i + 1], bx, by) <= reach) {
                    Desk.removeStroke(ink.screenName, s.id);
                    return ;
                }
            }
        }
    }

    onStrokesChanged: done.requestPaint()
    onWidthChanged: done.requestPaint()
    onHeightChanged: done.requestPaint()

    Canvas {
        id: done

        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            for (const s of ink.strokes) ink.trace(ctx, s)
        }
    }

    Canvas {
        id: wet

        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            if (ink.live.length > 0)
                ink.trace(ctx, {
                "tool": Desk.tool,
                "color": String(Desk.penColor),
                "size": Desk.penSize,
                "pts": ink.live
            });

        }
    }

    MouseArea {
        id: hand

        anchors.fill: parent
        enabled: ink.active
        visible: ink.active
        cursorShape: Desk.tool === "eraser" ? Qt.PointingHandCursor : Qt.CrossCursor
        preventStealing: true
        onPressed: (mouse) => {
            if (Desk.tool === "eraser") {
                ink.eraseAt(mouse.x, mouse.y);
                return ;
            }
            ink.live = [Math.round(mouse.x), Math.round(mouse.y)];
            if (ink.isShape(Desk.tool))
                ink.live = ink.live.concat(ink.live);

            wet.requestPaint();
        }
        onPositionChanged: (mouse) => {
            if (!hand.pressed)
                return ;

            if (Desk.tool === "eraser") {
                ink.eraseAt(mouse.x, mouse.y);
                return ;
            }
            const p = ink.live;
            if (ink.isShape(Desk.tool)) {
                ink.live = ink.shaped(Desk.tool, p[0], p[1], Math.round(mouse.x), Math.round(mouse.y), (mouse.modifiers & Qt.ShiftModifier) !== 0);
                wet.requestPaint();
                return ;
            }
            const lx = p[p.length - 2];
            const ly = p[p.length - 1];
            // points closer than this add weight to the file and nothing to the line
            if (Math.hypot(mouse.x - lx, mouse.y - ly) < 2)
                return ;

            ink.live = p.concat([Math.round(mouse.x), Math.round(mouse.y)]);
            wet.requestPaint();
        }
        onReleased: (mouse) => {
            if (Desk.tool === "eraser" || ink.live.length === 0)
                return ;

            // where the button comes up counts too: the last move may not have reported it
            const p = ink.live;
            if (ink.isShape(Desk.tool))
                ink.live = ink.shaped(Desk.tool, p[0], p[1], Math.round(mouse.x), Math.round(mouse.y), (mouse.modifiers & Qt.ShiftModifier) !== 0);
            else if (Math.hypot(mouse.x - p[p.length - 2], mouse.y - p[p.length - 1]) >= 1)
                ink.live = p.concat([Math.round(mouse.x), Math.round(mouse.y)]);

            // a click with a shape tool draws nothing
            if (ink.isShape(Desk.tool) && Math.hypot(ink.live[2] - ink.live[0], ink.live[3] - ink.live[1]) < 3) {
                ink.live = [];
                wet.requestPaint();
                return ;
            }

            Desk.addStroke(ink.screenName, {
                "id": Desk.newId("s"),
                "tool": Desk.tool,
                "color": String(Desk.penColor),
                "size": Desk.penSize,
                "pts": ink.live
            });
            ink.live = [];
            wet.requestPaint();
        }
    }

}
