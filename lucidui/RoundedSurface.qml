import QtQuick

// a filled rounded rectangle drawn from an analytic distance field. one
// pixel of coverage, measured on the display's pixels, keeps the edge crisp
// at fractional scales, where both the scene graph's rounded-rectangle
// material and Qt's curve renderer left a wider soft fringe.
ShaderEffect {
    id: s

    property color color: "transparent"
    property real radius: 0
    property real topLeftRadius: -1
    property real topRightRadius: -1
    property real bottomLeftRadius: -1
    property real bottomRightRadius: -1

    readonly property real _tl: Math.max(0, s.topLeftRadius >= 0 ? s.topLeftRadius : s.radius)
    readonly property real _tr: Math.max(0, s.topRightRadius >= 0 ? s.topRightRadius : s.radius)
    readonly property real _bl: Math.max(0, s.bottomLeftRadius >= 0 ? s.bottomLeftRadius : s.radius)
    readonly property real _br: Math.max(0, s.bottomRightRadius >= 0 ? s.bottomRightRadius : s.radius)

    visible: s.width > 0 && s.height > 0
    property real surfaceWidth: s.width
    property real surfaceHeight: s.height
    property real radiusTL: s._tl
    property real radiusTR: s._tr
    property real radiusBR: s._br
    property real radiusBL: s._bl

    fragmentShader: Qt.resolvedUrl("../shaders/rounded-surface.frag.qsb")
}
