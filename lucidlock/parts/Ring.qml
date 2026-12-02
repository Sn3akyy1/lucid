import QtQuick
import QtQuick.Shapes

// lucidui's CircularProgress for the shared parts, which cannot import the
// shell: a wavy active arc over a plain track, parted by a gap. only the
// active part waves, and only on a ring big enough for the wave to read
Item {
    id: rg

    property var theme: null
    property real value: 0
    property real thickness: 6
    property color color: "white"
    property color trackColor: "grey"
    property bool wavy: true
    // a value that moves on its own (a countdown) eases; the clock's does not
    property bool animated: true
    readonly property real wavelength: rg.thickness * 3.75
    readonly property real amplitude: rg.thickness * 0.4
    property real _v: Math.max(0, Math.min(1, rg.value))
    readonly property real gapDeg: rg._v <= 0.001 || rg._v >= 0.999 ? 0 : Math.min(18, (rg.thickness * 2 + 4) / (Math.PI * Math.max(8, rg.width)) * 360)
    readonly property real _radius: (Math.min(rg.width, rg.height) - rg.thickness) / 2 - (rg._waveOn ? rg.amplitude : 0)
    readonly property real _circumference: 2 * Math.PI * Math.max(1, rg._radius)
    // an integer count closes the wave on itself; clamped so a wide ring is not noise
    readonly property int waveCount: Math.max(6, Math.min(14, Math.round(rg._circumference / Math.max(1, rg.wavelength))))
    readonly property bool _waveOn: rg.wavy && rg.amplitude > 0.3 && Math.min(rg.width, rg.height) >= 72
    // the wave needs arc to live in, so it eases in over the first wavelength and a half
    readonly property real _amp: {
        if (!rg._waveOn)
            return 0;

        var span = rg._v * rg.waveCount;
        return Math.max(0, Math.min(1, (span - 0.75) / 0.75));
    }
    readonly property int _steps: Math.max(16, rg.waveCount * 14)

    function _wavePoints() {
        if (!rg._waveOn || rg._v <= 0.001)
            return [];

        var cx = rg.width / 2, cy = rg.height / 2;
        var r = rg._radius, a = rg.amplitude * rg._amp, k = rg.waveCount, n = rg._steps;
        var full = Math.floor(rg._v * n);
        var pts = [];
        for (var i = 0; i <= full; i++) {
            var ang = (-90 + 360 * (i / n)) * Math.PI / 180;
            var rr = r + a * Math.sin(k * (ang + Math.PI / 2));
            pts.push(Qt.point(cx + Math.cos(ang) * rr, cy + Math.sin(ang) * rr));
        }
        var end = (-90 + rg._v * 360) * Math.PI / 180;
        var re = r + a * Math.sin(k * (end + Math.PI / 2));
        pts.push(Qt.point(cx + Math.cos(end) * re, cy + Math.sin(end) * re));
        return pts;
    }

    Behavior on _v {
        enabled: rg.animated && (!rg.theme || rg.theme.motionScale > 0)

        NumberAnimation {
            duration: rg.theme ? rg.theme.ms(500) : 500
            easing.type: Easing.BezierSpline
            easing.bezierCurve: rg.theme ? rg.theme.curveStandard : [0.2, 0, 0, 1, 1, 1]
        }

    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: rg._v < 0.999 ? rg.trackColor : "transparent"
            strokeWidth: rg.thickness
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: rg.width / 2
                centerY: rg.height / 2
                radiusX: rg._radius
                radiusY: rg._radius
                startAngle: -90 + rg._v * 360 + rg.gapDeg
                sweepAngle: Math.max(0, (1 - rg._v) * 360 - rg.gapDeg * 2)
            }

        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: rg._v > 0.001 && !rg._waveOn ? rg.color : "transparent"
            strokeWidth: rg.thickness
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: rg.width / 2
                centerY: rg.height / 2
                radiusX: rg._radius
                radiusY: rg._radius
                startAngle: -90
                sweepAngle: rg._v * 360
            }

        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: rg._v > 0.001 && rg._waveOn ? rg.color : "transparent"
            strokeWidth: rg.thickness
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline {
                path: rg._wavePoints()
            }

        }

    }

}
