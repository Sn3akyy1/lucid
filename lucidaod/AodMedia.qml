import QtQuick
import Quickshell.Services.Mpris
import qs
import qs.lucidui

// what is playing, in one line. nothing once it pauses
Row {
    id: media

    property var tokens: null
    readonly property var player: {
        var ps = Mpris.players.values;
        for (var i = 0; i < ps.length; i++) {
            if (ps[i].playbackState === MprisPlaybackState.Playing)
                return ps[i];

        }
        return null;
    }
    readonly property string title: media.player ? (media.player.trackTitle || media.player.identity || "") : ""
    readonly property string artist: media.player ? (media.player.trackArtist || "") : ""
    readonly property string words: media.artist !== "" ? I18n.tr("%1 · %2", media.title, media.artist) : media.title
    readonly property bool any: media.player !== null && media.title !== ""
    readonly property real most: Theme.dp(520)

    spacing: Theme.dp(8)

    Icon {
        anchors.verticalCenter: parent.verticalCenter
        name: "music_note"
        size: Math.round(media.tokens.fontBodyLg * 1.15)
        animateFill: false
        animateColor: false
        color: media.tokens.accent
    }

    Text {
        id: label

        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(Math.ceil(full.width) + 2, media.most)
        text: media.words
        elide: Text.ElideRight
        color: media.tokens.subtext
        font.family: media.tokens.fontFamily
        font.pixelSize: media.tokens.fontBodyLg
        font.variableAxes: media.tokens.axes(media.tokens.fontBodyLg, 480, 0)
    }

    TextMetrics {
        id: full

        font: label.font
        text: media.words
    }

}
