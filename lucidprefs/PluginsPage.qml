import QtQuick
import Quickshell
import qs

Column {
    id: page
    spacing: Theme.dp(26)
    Component.onCompleted: DesktopSettings.request(["plugins", "list"])
    SettingCard {
        title: I18n.tr("EXTENSIONS")
        SettingRow {
            title: I18n.tr("Local plugins")
            description: I18n.tr("Plugins run code with your account's permissions. Enable only plugins you trust.")
            warning: DesktopSettings.error
            M3Button {
                text: I18n.tr("Refresh")
                enabled: !DesktopSettings.busy
                onClicked: DesktopSettings.request(["plugins", "list"])
            }
        }
        SettingRow {
            title: I18n.tr("Plugin folder")
            description: String("~/.config/lucid/plugins")
            M3Button {
                text: I18n.tr("Open folder")
                onClicked: Quickshell.execDetached(["python3", Qt.resolvedUrl("desktoptools.py").toString().replace("file://", ""), "plugins", "open"])
            }
        }
        SettingRow {
            visible: DesktopSettings.plugins.length === 0
            title: I18n.tr("No plugins installed")
            description: I18n.tr("Place a plugin directory here, then refresh the list.")
            showDivider: false
        }
        Repeater {
            model: DesktopSettings.plugins
            Column {
                required property var modelData
                width: parent.width
                SettingRow {
                    title: modelData.name
                    description: modelData.description || ""
                    warning: modelData.error || ""
                    M3Switch {
                        checked: modelData.enabled
                        enabled: !DesktopSettings.busy && !modelData.error
                        onToggled: value => DesktopSettings.request(["plugins", "set", modelData.id, value ? "true" : "false"])
                    }
                }
                Loader {
                    width: parent.width
                    active: modelData.enabled && !!modelData.settings
                    source: active ? modelData.settings : ""
                }
            }
        }
    }
}
