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

    function trace(ctx, s) {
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
            const p = s.pts;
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
            const lx = p[p.length - 2];
            const ly = p[p.length - 1];
            // points closer than this add weight to the file and nothing to the line
            if (Math.hypot(mouse.x - lx, mouse.y - ly) < 2)
                return ;

            ink.live = p.concat([Math.round(mouse.x), Math.round(mouse.y)]);
            wet.requestPaint();
        }
        onReleased: {
            if (Desk.tool === "eraser" || ink.live.length === 0)
                return ;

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
