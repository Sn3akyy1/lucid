import "../luciddocks"
import QtQuick
import Quickshell.Widgets
import qs
import qs.lucidicons

// an app's icon in a preview, found the way the dock finds it: lucid's own
// tile, else the icon theme's, else its initial on a tile
Item {
    id: icon

    property string appId: ""
    property string iconName: ""
    property string name: ""
    property real size: Theme.dp(24)
    // what the icon sits in from its slot's edge, as Icon padding sets it
    property real inset: 0
    property real radius: icon.size * 0.3
    // the tile behind a theme icon (Icon tiles)
    property bool tile: false

    readonly property string lucidSlot: Prefs.envLegacyIcons ? "" : LucidIcons.slotFor(icon.appId, icon.iconName, icon.name)
    readonly property string source: icon.lucidSlot !== "" ? "" : (icon.iconName.charAt(0) === "/" ? "file://" + icon.iconName : IconTheme.resolve(icon.iconName))

    width: icon.size
    height: icon.size

    Rectangle {
        anchors.fill: parent
        radius: icon.radius
        color: Theme.bgTile
        visible: icon.tile && icon.lucidSlot === ""
    }

    Loader {
        anchors.centerIn: parent
        active: icon.lucidSlot !== ""

        sourceComponent: TonalIcon {
            size: Math.max(1, Math.round(icon.size - 2 * icon.inset))
            slot: icon.lucidSlot
        }

    }

    IconImage {
        anchors.fill: parent
        anchors.margins: icon.inset
        visible: icon.lucidSlot === "" && icon.source !== ""
        source: icon.lucidSlot === "" ? icon.source : ""
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: icon.inset
        radius: Math.max(0, icon.radius - icon.inset)
        color: Theme.bgHigh
        visible: icon.lucidSlot === "" && icon.source === ""

        Text {
            anchors.centerIn: parent
            text: icon.name !== "" ? icon.name.charAt(0).toUpperCase() : "?"
            color: Theme.accent
            font.family: Theme.fontFamily
            font.pixelSize: Math.max(4, Math.round(parent.height * 0.5))
            font.weight: Font.DemiBold
        }

    }

}
