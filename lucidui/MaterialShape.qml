import QtQuick
import QtQuick.Shapes
import qs
import "Shapes.js" as Shapes

// one shape from the m3 expressive library, filled. `morph` eases it toward `to`,
// and `hold` eases the result toward `held` (a button squaring up while pressed).
// both may run a little past 0..1, for a spring that overshoots
Shape {
    id: ms

    property string shape: "circle"
    property string to: ""
    property real morph: 0
    property string held: ""
    property real hold: 0
    property color color: Theme.primary
    property real spin: 0
    readonly property bool _mixed: (ms.to !== "" && ms.to !== ms.shape && ms.morph !== 0) || (ms.held !== "" && ms.hold !== 0)

    function _radii() {
        var r = Shapes.radii(ms.shape);
        if (ms.to !== "" && ms.to !== ms.shape && ms.morph !== 0)
            r = Shapes.mix(r, Shapes.radii(ms.to), ms.morph);

        if (ms.held !== "" && ms.hold !== 0)
            r = Shapes.mix(r, Shapes.radii(ms.held), ms.hold);

        return r;
    }

    width: Theme.dp(48)
    height: Theme.dp(48)
    preferredRendererType: Shape.CurveRenderer
    antialiasing: true

    ShapePath {
        fillColor: ms.color
        strokeColor: "transparent"
        strokeWidth: 0

        PathSvg {
            path: ms._mixed ? Shapes.svg(ms._radii(), ms.width, ms.spin * Math.PI / 180) : Shapes.path(ms.shape, ms.width, ms.spin * Math.PI / 180)
        }

    }

}
