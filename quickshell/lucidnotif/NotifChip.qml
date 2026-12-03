import QtQuick
import qs

// an action on a card: a filled tonal pill in the card's own colours
NotifPillButton {
    id: chip

    property NotifTones tones: null

    container: chip.tones ? chip.tones.fill : Theme.bgActive
    ink: chip.tones ? chip.tones.fillInk : Theme.accent
    pillHeight: Theme.dp(30)
    fontSize: Theme.fs(11)
}
