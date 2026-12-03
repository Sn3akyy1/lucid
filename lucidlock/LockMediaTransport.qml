import QtQuick
import qs
import qs.lucidui
import "parts"

// previous, play and next for LockMedia: m3's filled play pill between two bare skips
Row {
    id: part

    property var media: null

    property real big: Theme.dp(40)

    spacing: 0

    LockIconButton {
        anchors.verticalCenter: parent.verticalCenter
        diameter: parent.big * 0.9
        glyphSize: parent.big * 0.48
        glyph: "prev"
        glyphColor: Theme.subtext
        actionable: !!media.player && media.player.canGoPrevious && !media.editing
        onClicked: media.player.previous()
    }

    // the one filled thing on the card: m3's play pill, squared off while it
    // plays and squaring up under a press
    PlayButton {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.round(parent.big * 1.3)
        height: parent.big
        playing: media.playing
        playingRadius: Theme.shapeMd
        color: Theme.accent
        glyphColor: Theme.fgAccent
        glyphSize: Math.round(Math.round(height * 0.5) * 1.1)
        actionable: !!media.player && media.player.canTogglePlaying && !media.editing
        swallowDisabled: !media.editing
        onClicked: media.player.togglePlaying()
    }

    LockIconButton {
        anchors.verticalCenter: parent.verticalCenter
        diameter: parent.big * 0.9
        glyphSize: parent.big * 0.48
        glyph: "next"
        glyphColor: Theme.subtext
        actionable: !!media.player && media.player.canGoNext && !media.editing
        onClicked: media.player.next()
    }

}
