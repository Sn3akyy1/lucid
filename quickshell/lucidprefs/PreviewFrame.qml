import QtQuick
import Quickshell.Widgets
import qs

// the frame every desktop preview shares: a title, a line on the right saying
// what is drawn, and the picture as a screen set in a bezel, its corners nearly
// square so what the bar and dock do at the screen's edges shows. the bezel is
// the bar's and dock's own colour: a notch runs on into it, as it does into
// the edge of the real screen, instead of stopping on a band of another shade
Item {
    id: frame

    property string title: ""
    property string summary: ""
    // the screen's size inside the tile; narrower than the page, it is centred
    property real viewHeight: Theme.dp(180)
    property real viewWidth: frame.width
    readonly property real bezel: Theme.dp(10)
    // what the screen gets of the page's width
    readonly property real innerWidth: Math.max(1, Math.min(frame.width - 2 * frame.bezel, frame.viewWidth))
    readonly property Item view: view
    default property alias content: view.data

    implicitHeight: caption.height + tile.height

    Text {
        id: caption

        anchors.left: tile.left
        anchors.top: parent.top
        leftPadding: Theme.dp(22)
        bottomPadding: Theme.dp(12)
        text: frame.title
        color: Theme.accent
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontTitleSm
        font.variableAxes: Theme.axes(Theme.fontTitleSm, 600, 0)
        font.weight: Font.DemiBold
        font.letterSpacing: 0.1
    }

    Text {
        anchors.right: tile.right
        anchors.left: caption.right
        anchors.leftMargin: Theme.dp(12)
        anchors.baseline: caption.baseline
        rightPadding: Theme.dp(22)
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideLeft
        text: frame.summary
        color: Theme.subtextDim
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontLabel
        font.variableAxes: Theme.axes(Theme.fontLabel, 420, 0)
    }

    Rectangle {
        id: tile

        anchors.top: caption.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: frame.innerWidth + 2 * frame.bezel
        height: frame.viewHeight + 2 * frame.bezel
        radius: Theme.radiusXl
        color: Theme.bgOpaque

        ClippingRectangle {
            id: view

            anchors.fill: parent
            anchors.margins: frame.bezel
            radius: Theme.radiusXs
            color: Theme.bgSunken
        }

    }

}
