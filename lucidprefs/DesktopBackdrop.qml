import QtQuick
import Quickshell
import Quickshell.Io
import qs

// the wallpaper you have on, filling the item the way it fills the screen; a
// wash of the accent while there is none to show
Item {
    id: backdrop

    // given, or read from the file the wallpaper switcher keeps
    property string wallpaper: ""
    property string _applied: ""
    readonly property string path: {
        const p = backdrop.wallpaper !== "" ? backdrop.wallpaper : backdrop._applied;
        // a live wallpaper shows its still
        return LiveWall.isVideo(p) ? LiveWall.picture : p;
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bgSunken

        gradient: Gradient {
            GradientStop {
                position: 0
                color: Theme.alpha(Theme.accent, 0.2)
            }

            GradientStop {
                position: 1
                color: Theme.alpha(Theme.accent, 0.05)
            }

        }

    }

    Image {
        anchors.fill: parent
        source: backdrop.path !== "" ? "file://" + encodeURI(backdrop.path).replace(/#/g, "%23").replace(/\?/g, "%3F") : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        // decoded once at about the size drawn; the settings window keeps its size
        sourceSize.width: Math.ceil(backdrop.width / 64) * 64
        sourceSize.height: Math.ceil(backdrop.height / 64) * 64
        opacity: status === Image.Ready ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durShort
            }

        }

    }

    FileView {
        path: backdrop.wallpaper === "" ? Quickshell.env("HOME") + "/.cache/current_wallpaper" : ""
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: backdrop._applied = text().trim()
    }

}
