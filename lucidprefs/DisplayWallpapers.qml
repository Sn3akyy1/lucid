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
            required property var modelData
            title: modelData.name
            description: DesktopSettings.wallpapers[modelData.name] || I18n.tr("Follows the main wallpaper")
            warning: DesktopSettings.error
            M3Button {
                text: I18n.tr("Choose image")
                enabled: !DesktopSettings.busy && !picker.running
                onClicked: {
                    card.display = modelData.name;
                    picker.running = true;
                }
            }
            M3Button {
                text: I18n.tr("Reset")
                enabled: !DesktopSettings.busy && !!DesktopSettings.wallpapers[modelData.name]
                onClicked: DesktopSettings.request(["wallpaper", "set", modelData.name, ""])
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
