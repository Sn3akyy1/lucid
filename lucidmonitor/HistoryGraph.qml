import QtQuick
import qs

Canvas {
    id: graph
    property var values: []
    property color tint: Theme.primary
    property real ceiling: 100
    onValuesChanged: requestPaint()
    onTintChanged: requestPaint()
    onCeilingChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        ctx.strokeStyle = Theme.alpha(graph.tint, 0.12);
        ctx.lineWidth = 1;
        for (let i = 1; i < 4; ++i) {
            ctx.beginPath();
            ctx.moveTo(0, height * i / 4);
            ctx.lineTo(width, height * i / 4);
            ctx.stroke();
        }
        if (values.length < 2)
            return;
        const step = width / 59;
        function y(v) {
            return height - Math.min(1, Math.max(0, v / Math.max(1, graph.ceiling))) * (height - 4) - 2;
        }
        const start = width - (values.length - 1) * step;
        ctx.beginPath();
        ctx.moveTo(start, height);
        for (let j = 0; j < values.length; ++j)
            ctx.lineTo(start + j * step, y(values[j]));
        ctx.lineTo(width, height);
        ctx.closePath();
        const gradient = ctx.createLinearGradient(0, 0, 0, height);
        gradient.addColorStop(0, Theme.alpha(tint, 0.3));
        gradient.addColorStop(1, Theme.alpha(tint, 0.02));
        ctx.fillStyle = gradient;
        ctx.fill();
        ctx.beginPath();
        ctx.moveTo(start, y(values[0]));
        for (let k = 1; k < values.length; ++k)
            ctx.lineTo(start + k * step, y(values[k]));
        ctx.lineWidth = 3;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";
        ctx.strokeStyle = tint;
        ctx.stroke();
        ctx.beginPath();
        ctx.arc(width - 3, y(values[values.length - 1]), 3, 0, Math.PI * 2);
        ctx.fillStyle = tint;
        ctx.fill();
    }
}
