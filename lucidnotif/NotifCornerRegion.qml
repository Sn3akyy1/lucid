import QtQuick
import Quickshell

// one card of the corner stack, as part of its window's input or blur region.
// the window keeps a fixed pool of these, since a region can't be bound to a list
Region {
    id: reg

    property var corner: null
    property int at: 0
    readonly property var slot: reg.corner && reg.at < reg.corner.slots.length ? reg.corner.slots[reg.at] : null
    // where the card's face is in the window, read again whenever it, its slot or the list moves
    readonly property point pos: reg.slot ? (reg.slot.x, reg.slot.y, reg.slot.parent ? reg.slot.parent.y : 0, reg.corner.listY, reg.corner.listContentY, reg.slot.mapToItem(reg.corner.contentItem, 0, 0)) : Qt.point(0, 0)

    x: Math.round(reg.pos.x)
    y: Math.round(reg.pos.y)
    width: reg.slot ? Math.round(reg.slot.width) : 0
    height: reg.slot ? Math.round(reg.slot.height) : 0
    radius: reg.corner ? reg.corner.cardRadius : 0
}
