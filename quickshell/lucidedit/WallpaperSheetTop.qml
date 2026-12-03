import QtQuick
import qs
import qs.lucidprefs

// the top of the wallpaper's sheet: the launcher's picker opened out of it, to see
// it with the style set below
SettingCard {
    SettingRow {
        title: I18n.tr("Try the picker")
        description: I18n.tr("Opens the launcher's wallpaper picker, so you can see it with the style set below.")
        showDivider: false

        M3Button {
            text: I18n.tr("Open")
            variant: "tonal"
            onClicked: Prefs.desktopActionRequested("wallpaper")
        }

    }

}
