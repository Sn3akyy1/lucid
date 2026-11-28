import QtQuick
import qs

// what the What's new sheet says about this release: the version's own section
// of CHANGELOG.md, written out by support/whatsnew/build-notes.py so the two
// never disagree. edit the changelog, then run that again, rather than this file.
// pictures are paths under assets/; one that is not there yet keeps its place
// while `placeholders` is on, and folds away once it is off
QtObject {
    // the sheet opens by itself once, on the first start of a shell whose
    // VERSION file says this
    readonly property string version: "1.21.2"
    readonly property string name: I18n.tr("Always on")
    readonly property string date: I18n.tr("28 November 2026")
    readonly property bool placeholders: false
    readonly property var heroes: []
    readonly property string intro: "<b>A screen that dozes, and notifications made over.</b> When the idle settings turn the screen off, it now dims to an always-on display instead: the time, the date and what is going on, dim on true black, back the moment you touch anything. The notification centre is rebuilt in Material You, with each app's notifications as one connected stack, and with the bar off they pop up in the corner. Calendars you keep elsewhere show beside your reminders, edit mode has a sheet for the wallpaper, Spotify can wear Lucid's colours, and a quiet desktop is quiet again.<br><br>Three of the pull requests in this one are from <b>Ciro Rivera</b>: subscribed calendars and two fixes. Their entries end in the pull request's number. Thank you, and thank you @emuwar-alt, @diamond3500, @MKernt, @singhalsparsh and @mohammedbakri123, whose reports and requests are answered here."
    readonly property var sections: [
        {
            "level": 1,
            "icon": "bedtime",
            "title": I18n.tr("Always-on display"),
            "intro": "",
            "images": [],
            "items": [
                {
                    "text": "<b>The screen dozes instead of going dark.</b> When <i>Settings → Idle</i> turns the screen off, it now dims to an always-on display instead: the time in the lock screen's own clock, the date, and a line of what is going on (the weather, the battery, the next alarm, the apps that wrote to you and what is playing), dim on true black, over the desktop and the lock screen alike. Any key, a click or a nudge of the mouse brings it straight back, and a password typed into the dark goes on into the field. The <i>Always-on display</i> switch under <i>Screen off after</i> puts the dark screen back. (#135)",
                    "code": ""
                },
                {
                    "text": "<b>Easy on the panel.</b> The backlight sinks with it, never up, and comes back with you; everything shifts a few pixels every minute so nothing burns into an OLED, and the lock screen underneath stops drawing altogether. If the shell cannot be reached, the screen simply goes off as before. <code>qs ipc call aod doze</code> shows it on demand, and <code>wake</code>, <code>toggle</code>, <code>on</code>, <code>off</code> and <code>status</code> work from a script or a keybind.",
                    "code": ""
                }
            ]
        },
        {
            "level": 1,
            "icon": "toolbar",
            "title": I18n.tr("Bar"),
            "intro": "",
            "images": [],
            "items": [
                {
                    "text": "<b>Switch the bar off from a keybind.</b> <code>qs ipc call bar toggle</code> flips the Bar switch in Settings, on every display, so you can bind it to any key; <code>on</code>, <code>off</code> and <code>isEnabled</code> work from a script. (#143)",
                    "code": ""
                },
                {
                    "text": "<b>The bar slides away instead of vanishing.</b> Switched off, it slides out past the screen edge, and your windows take its room once it has gone; switched on, it slides back in. Auto-hide and moving the bar to the other edge leave the same way, picking up speed as they go rather than darting off and trailing at the edge.",
                    "code": ""
                },
                {
                    "text": "<b>No more stutter when the bar slides.</b> Auto-hide's slide stuttered and ran at less than half speed, because the workspace overview resized its window on every frame of it. It now runs smoothly and on time.",
                    "code": ""
                },
                {
                    "text": "<b>Notifications with the bar off.</b> With the bar switched off, notifications used to arrive without a popup. They now pop up in the bottom-right corner as cards like the screenshot preview's, newest by the corner, sliding in from the edge; swipe one right to dismiss it, rest the pointer on them to keep them up. They stand above a screenshot's card when both are there.",
                    "code": ""
                }
            ]
        },
        {
            "level": 1,
            "icon": "notifications",
            "title": I18n.tr("Notifications"),
            "intro": "",
            "images": [],
            "items": [
                {
                    "text": "<b>A new notification centre.</b> The shade is rebuilt in Material You. Each app's notifications are one connected stack: cards joined by thin seams, round at the ends and tight where they meet. A collapsed stack shows the newest card in full with the next two as single lines under it, and a count pill that opens it; open, the stack gets a heading with the app, its count and a button that clears just that app. What came in during the last few minutes sits on the accent colour, critical ones on the error colour.",
                    "code": ""
                },
                {
                    "text": "<b>Cards that read at a glance.</b> The app's icon sits in a tonal circle, and a picture a chat sends (a face, a photo) fills the circle with the app's icon on its corner. Titles and text are larger, the app's name is in the accent with how long ago beside it, actions are filled pills, and the close button shows when you point at a card. Popups, the corner cards and the lock screen use the same card.",
                    "code": ""
                },
                {
                    "text": "<b>A proper header and footer.</b> A large title with what is going on under it (how many from how many apps, or that Do Not Disturb or quiet hours are holding them), Do Not Disturb and Settings as round buttons, the section names in the accent, and <i>Expand all</i>/<i>Collapse all</i> and <i>Clear all</i> as pills along the bottom. With nothing waiting, a bell rings once as the shade opens.",
                    "code": ""
                },
                {
                    "text": "<b>Fixed: cards stuck half faded.</b> The shade and the lock screen's list could leave every card below the first one half transparent after a notification came in or a stack opened. They always finish fading in now.",
                    "code": ""
                },
                {
                    "text": "<b>Fixed: popups landing on top of each other.</b> When three or more popups were up, a card could grow after it arrived and the next one was drawn over it. Each card now makes its own room and glides into place.",
                    "code": ""
                }
            ]
        },
        {
            "level": 1,
            "icon": "toast",
            "title": I18n.tr("Toasts"),
            "intro": "",
            "images": [],
            "items": [
                {
                    "text": "<b>Toasts you notice.</b> A toast for something the machine did on its own (a keyboard layout, a USB drive, the camera, copied text) now lands filled with the accent colour, holds a moment, then draws back into the disc behind its icon, its words changing colour as the edge passes them. A warning lands in the error colour with a short shake, a toast that changes in place flashes again, and they stay up a little longer.",
                    "code": ""
                },
                {
                    "text": "The Wi-Fi toast draws the bar's Wi-Fi icon, with as many bars as the signal has.",
                    "code": ""
                }
            ]
        },
        {
            "level": 1,
            "icon": "edit",
            "title": I18n.tr("Edit mode"),
            "intro": "",
            "images": [],
            "items": [
                {
                    "text": "<b>A sheet for the wallpaper.</b> <i>Wallpaper</i> on edit mode's toolbar now opens a sheet of its own beside the desktop, like the bar's and the dock's: your wallpapers two to a row with the settings for them, and <i>Try the picker</i> to open the launcher's picker and see it in the style you set. <i>Revert</i> and <i>Undo</i> cover its settings. <code>qs ipc call edit wallpaper</code> opens it.",
                    "code": ""
                },
                {
                    "text": "<b>Add several wallpapers at once.</b> <i>Add wallpaper</i>, here and in <i>Settings → Theme</i>, takes more than one picture or video: one is put on, several are added to choose from.",
                    "code": ""
                },
                {
                    "text": "A sheet's list fades out at its ends while there is more to scroll, instead of being cut off flat at the edge.",
                    "code": ""
                }
            ]
        },
        {
            "level": 1,
            "icon": "restart_alt",
            "title": I18n.tr("New defaults"),
            "intro": "",
            "images": [],
            "items": [
                {
                    "text": "<b>A new install starts with a different bar, dock, windows and OSD.</b> The bar sits closer to the top with more room at the sides, and its contents are a touch larger. The clock is on one line with a short date, the tray shows each app's icon, notifications show as a dot, and the media panel turns the cover as a record. The dock is a notch that tucks away while a window is in the way, with its icons on tiles and no magnification. Volume, brightness and lock-key changes rise out of the bottom edge as a notch as well, the dock itself turning into it. Windows sit closer together, without shadows, with a faint border on the ones out of focus; a pinned window's border is in the accent, and a window asking for attention gets no tab or ripple. Settings you have already made stay as they are, and <i>Reset</i> on the Bar, Dock and Windows pages and on <i>OSD style</i> now goes back to these.",
                    "code": ""
                }
            ]
        },
        {
            "level": 1,
            "icon": "calendar_month",
            "title": I18n.tr("Calendars"),
            "intro": "",
            "images": [],
            "items": [
                {
                    "text": "<b>Your other calendars, beside your reminders.</b> <i>Settings → Date &amp; time → Calendars</i> takes a calendar's private iCal link (Google, Outlook, iCloud, Proton, Nextcloud and most others give one), and its events show in the bar's calendar, the Today tab, the lock screen, the control centre and the widgets, all-day ones first. They update every 30 minutes, stay put while you are offline, and are read-only: they never ring, and you change them where they come from. A button beside the day in the bar's calendar opens the card. By Ciro Rivera in #140.",
                    "code": ""
                }
            ]
        },
        {
            "level": 1,
            "icon": "music_note",
            "title": I18n.tr("Spotify"),
            "intro": "",
            "images": [],
            "items": [
                {
                    "text": "<b>Spotify in Lucid's colours.</b> Lucid has a Spicetify theme of its own: Spotify in Material You, laid out like Lumen, with Material icons, a seek bar that waves while it plays, and Lucid's motion. It recolours with every wallpaper or theme change while Spotify is open. With the Lucid look, the installer brings Spicetify along wherever Spotify is and switches Spotify to the theme, unless you already chose another Spicetify theme.",
                    "code": ""
                },
                {
                    "text": "<b>Spotify on Wayland.</b> The Lucid look also has Spotify run as a native Wayland app with smooth scrolling (two lines in <code>~/.config/spotify-flags.conf</code>, for the <code>spotify</code> package), so its pointer follows Lucid's like every other window's instead of keeping the colours it started with.",
                    "code": ""
                },
                {
                    "text": "Spotify's own menus (the <i>...</i> menu among them) lost the frosted frame Hyprland drew round them.",
                    "code": ""
                }
            ]
        },
        {
            "level": 1,
            "icon": "build",
            "title": I18n.tr("Fixes"),
            "intro": "",
            "images": [],
            "items": [
                {
                    "text": "The steps along the top of <i>Settings → Idle</i> (Dim, Lock, Screen off, Suspend) were always shown in English.",
                    "code": ""
                },
                {
                    "text": "<b>The login screen speaks your language.</b> It said <i>Type to sign in</i>, <i>Restart</i> and <i>Shut down</i> in English whatever language Lucid was set to. It now uses the language of the account picked on it and changes when you pick another; an account that has not signed in since this update follows the machine's language. The lock screen, the login screen and the always-on display also write the date the way your language does (<i>jueves, 26 de noviembre</i>), use its AM/PM, and ask <i>¿Reiniciar?</i> before a restart. The login screen picks this up from the installer's SDDM step, or <code>sudo bash support/sddm/install-theme.sh</code> on its own. (#132)",
                    "code": ""
                },
                {
                    "text": "<b>A quiet desktop is quiet again.</b> With nothing happening, the shell kept redrawing the bar dozens of times a second and kept an animation running for the hidden password dialog, which made the pointer feel heavy on high-refresh screens. It now draws about once a second at rest: in testing at 144 Hz its CPU use went from about 9% to under 1%, and Hyprland's from about 4% to almost none. The colon in the bar clock now blinks instead of fading. (#141)",
                    "code": ""
                },
                {
                    "text": "On NVIDIA's open kernel modules (the default driver on current Arch and CachyOS), Lucid did not recognise the driver and kept the shell's animations at 60 fps. It now uses the smoother Vulkan renderer there too, as it already did with the older driver.",
                    "code": ""
                },
                {
                    "text": "<b>Changing the wallpaper no longer crashes Hyprland.</b> With <i>Find the pointer</i> on, Hyprland could go down a moment after a wallpaper or theme change, more often when you changed them quickly one after another. Lucid reloads Hyprland's settings for the new colours while it recolours the pointer, and the two could meet at the moment the cursor plugin reads the pointer theme. Every reload Lucid makes (the wallpaper, Settings, Super+R) now waits for the pointer to finish. (#137, #142)",
                    "code": ""
                },
                {
                    "text": "With nothing playing, Lucid asked the sound server about its devices over and over, since each of its own questions counted as a change. It now only asks when something changes. (#138)",
                    "code": ""
                },
                {
                    "text": "A label too long for its share of a row of choices (\"Entre semana\") no longer runs out of its button; the button takes the width it needs. (#139)",
                    "code": ""
                },
                {
                    "text": "\"Tomorrow\" on the lock screen, the Today tab and the control centre now counts days on the calendar, so 00:30 the day after tomorrow is no longer \"tomorrow\".",
                    "code": ""
                },
                {
                    "text": "Lumen keeps each tab's place: switching tabs no longer throws a folder back to the top.",
                    "code": ""
                },
                {
                    "text": "The desktop's right-click menu grows out of the click without a wobble.",
                    "code": ""
                }
            ]
        }
    ]
    // the whole history, every version
    readonly property string fullUrl: "https://github.com/Sn3akyy1/lucid/blob/main/CHANGELOG.md"
}
