import QtQuick

// two digits on a rounded tile, for the clock's tiles face. a digit that
// changes rolls: the old one leaves upward as the new one rises into place
Rectangle {
    id: tile

    property var theme: null
    property string text: "00"
    property real px: 100
    property color fill: "grey"
    property color ink: "white"
    // room at the trailing edge for something set on the tile (the meridiem)
    property real trail: 0
    readonly property real digitW: Math.ceil(zero.advanceWidth)
    readonly property real padX: Math.round(tile.px * 0.24)
    readonly property var axes: tile.theme ? tile.theme.axes(Math.round(tile.px), 620, 100) : ({})

    implicitWidth: tile.digitW * tile.text.length + tile.padX * 2 + tile.trail
    implicitHeight: Math.round(tile.px * 1.3)
    radius: Math.round(tile.implicitHeight * 0.26)
    color: tile.fill

    TextMetrics {
        id: zero

        text: "0"
        font.family: tile.theme ? tile.theme.fontFamily : ""
        font.pixelSize: Math.round(tile.px)
        font.weight: Font.DemiBold
        font.variableAxes: tile.axes
        font.features: ({
            "tnum": 1
        })
    }

    Row {
        x: tile.padX
        height: tile.height

        Repeater {
            model: tile.text.length

            Item {
                id: dg

                required property int index
                readonly property string ch: tile.text.charAt(dg.index)
                // what is showing, and what it replaced while the roll runs
                property string shown: dg.ch
                property string was: ""
                property real roll: 1

                width: tile.digitW
                height: tile.height
                clip: dg.roll < 1
                onChChanged: {
                    if (dg.ch === dg.shown)
                        return ;

                    dg.was = dg.shown;
                    dg.shown = dg.ch;
                    if (!tile.theme || tile.theme.motionScale > 0)
                        rollIn.restart();

                }

                NumberAnimation {
                    id: rollIn

                    target: dg
                    property: "roll"
                    from: 0
                    to: 1
                    duration: tile.theme ? tile.theme.ms(560) : 560
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: tile.theme ? tile.theme.curveDefaultSpatial : [0.38, 1.21, 0.22, 1, 1, 1]
                }

                Text {
                    width: dg.width
                    height: dg.height
                    visible: dg.roll < 1
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: dg.was
                    color: tile.ink
                    opacity: Math.max(0, 1 - dg.roll * 1.6)
                    y: -dg.roll * dg.height * 0.55
                    font.family: zero.font.family
                    font.pixelSize: zero.font.pixelSize
                    font.weight: Font.DemiBold
                    font.variableAxes: tile.axes
                    font.features: ({
                        "tnum": 1
                    })
                }

                Text {
                    width: dg.width
                    height: dg.height
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: dg.shown
                    color: tile.ink
                    opacity: Math.min(1, 0.15 + dg.roll)
                    y: (1 - dg.roll) * dg.height * 0.55
                    font.family: zero.font.family
                    font.pixelSize: zero.font.pixelSize
                    font.weight: Font.DemiBold
                    font.variableAxes: tile.axes
                    font.features: ({
                        "tnum": 1
                    })
                }

            }

        }

    }

}
