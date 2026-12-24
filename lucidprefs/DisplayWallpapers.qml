import QtQuick
import Quickshell
import Quickshell.Io
import qs

SettingCard {
    id: card
    title: I18n.tr("WALLPAPER BY DISPLAY")
    property string display: ""
    Component.onCompleted: DesktopSettings.request(["wallpaper", "list"])

    Repeater {
        model: Quickshell.screens
        SettingRow {
            id: displayRow
            required property var modelData
            title: modelData.name + " · " + modelData.width + "×" + modelData.height
            description: DesktopSettings.wallpapers[modelData.name] || I18n.tr("Follows the main wallpaper")
            stacked: true
            warning: DesktopSettings.error
            Flow {
                width: parent.width
                spacing: Theme.dp(10)
                M3Dropdown {
                    width: Math.min(implicitWidth, parent.width)
                    options: [{key: "crop", label: I18n.tr("Fill display")}, {key: "fit", label: I18n.tr("Fit entire image")}]
                    current: DesktopSettings.wallpaperFits[displayRow.modelData.name] || "crop"
                    enabled: !DesktopSettings.busy
                    onChosen: key => DesktopSettings.request(["wallpaper", "fit", displayRow.modelData.name, key])
                }
                M3Button {
                    text: I18n.tr("Choose image")
                    enabled: !DesktopSettings.busy && !picker.running
                    onClicked: {
                        card.display = displayRow.modelData.name;
                        picker.running = true;
                    }
                }
                M3Button {
                    text: I18n.tr("Reset")
                    enabled: !DesktopSettings.busy && (!!DesktopSettings.wallpapers[displayRow.modelData.name] || !!DesktopSettings.wallpaperFits[displayRow.modelData.name])
                    onClicked: DesktopSettings.request(["wallpaper", "set", displayRow.modelData.name, ""])
                }
            }
        }
    }

    Process {
        id: picker
        command: ["python3", Qt.resolvedUrl("pickfile.py").toString().replace("file://", ""), "--title", I18n.tr("Choose image"), "--filter", "Images=image/png,image/jpeg,image/webp"]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim();
                if (path)
                    DesktopSettings.request(["wallpaper", "set", card.display, path]);
            }
        }
    }
}
