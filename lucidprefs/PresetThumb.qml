import "../lucidwidgets"
import QtQuick
import Quickshell
import Quickshell.Widgets
import qs

// a layout drawn small: your wallpaper, the bar and dock, and the real widgets on it
ClippingRectangle {
    id: thumb

    property var cards: []
    property string wallpaper: ""
    // the dock's pinned apps, which the Apps module and the dock show
    readonly property var apps: pins.apps

    readonly property var screenInfo: Monitors.mainScreen
    readonly property real screenW: thumb.screenInfo ? thumb.screenInfo.width : 1920
    readonly property real screenH: thumb.screenInfo ? thumb.screenInfo.height : 1080
    // drawn once at this width into a texture that is then only scaled, so
    // resizing settings never re-lays out the live widgets inside every tile
    readonly property real drawW: Theme.dp(480)
    readonly property real fit: thumb.drawW / thumb.screenW

    implicitHeight: Math.round(thumb.width * thumb.screenH / thumb.screenW)

    PinnedApps {
        id: pins
    }
    radius: Theme.radiusMd
    color: Theme.bgSunken

    Item {
        id: stage

        width: thumb.drawW
        height: Math.round(thumb.drawW * thumb.screenH / thumb.screenW)
        scale: thumb.width / thumb.drawW
        transformOrigin: Item.TopLeft
        layer.enabled: true
        layer.smooth: true
        layer.mipmap: true

        Image {
            anchors.fill: parent
            source: thumb.wallpaper !== "" ? "file://" + encodeURI(thumb.wallpaper).replace(/#/g, "%23").replace(/\?/g, "%3F") : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            // every tile asks for the same size, so they share one decode
            sourceSize.width: Theme.dp(480)
            sourceSize.height: Theme.dp(270)
            opacity: status === Image.Ready ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durShort
                }

            }

        }

        // built off the main thread, so the page opens at once and the cards drop in
        Loader {
            anchors.fill: parent
            asynchronous: true

            sourceComponent: Item {
                Repeater {
                    model: thumb.cards

                    WidgetPreview {
                        id: card

                        required property var modelData
                        readonly property real cw: card.modelData.bw * card.modelData.zoom * card.sizeScale * thumb.fit
                        readonly property real ch: card.modelData.bh * card.modelData.zoom * card.sizeScale * thumb.fit

                        x: Math.max(0, Math.min(stage.width - card.cw, card.modelData.wx * thumb.fit))
                        y: Math.max(0, Math.min(stage.height - card.ch, card.modelData.wy * thumb.fit))
                        width: card.cw
                        height: card.ch
                        wtype: card.modelData.type
                        wvariant: card.modelData.variant
                        bodyW: card.modelData.bw
                        bodyH: card.modelData.bh
                        // a full-width visualiser at fine detail is hundreds of bars under a pixel wide
                        opts: card.modelData.type === "visualiser" ? Object.assign({}, card.modelData.opts || {}, {
                            "density": "wide"
                        }) : (card.modelData.opts || ({}))
                        staggered: true
                    }

                }

            }

        }

        // the bar and the dock as their pages have them, above the cards like the real thing
        BarSketch {
            width: stage.width
            height: stage.height
            span: thumb.screenW
            fit: thumb.fit
            detail: false
            apps: thumb.apps
            visible: Prefs.barEnabled
        }

        DockSketch {
            width: stage.width
            height: stage.height
            fit: thumb.fit
            detail: false
            apps: thumb.apps
            // a dynamic dock is up whenever the desktop is
            visible: Prefs.dockOn && (!Prefs.dockAutoHide || Prefs.dockDynamicHide)
        }

    }

}
