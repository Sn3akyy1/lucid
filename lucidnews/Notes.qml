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
    readonly property string date: I18n.tr("2 December 2026")
    readonly property bool placeholders: false
    readonly property var heroes: []
    readonly property string intro: "<b>A screen that dozes, an app for your printers, and ten lock screens.</b> When the idle settings turn the screen off, it now dims to an always-on display: the time, the date and what is going on, dim on true black, back the moment you touch anything. <i>Print</i>, a new app of Lucid's own, looks after your printers and your scanner. The notification centre is rebuilt in Material You, the lock screen has four more styles and new widgets, and a new wallpaper brings its colours with it. Calendars you keep elsewhere show beside your reminders, Spotify can wear Lucid's colours, and a quiet desktop is quiet again.<br><br>Four of the pull requests in this one are from <b>Ciro Rivera</b>: Print, subscribed calendars and two fixes, and one from @arturosasan fixes Qt's fonts. Their entries end in the pull request's number. Thank you, and thank you @emuwar-alt, @diamond3500, @MKernt, @singhalsparsh, @mohammedbakri123 and @xherqs, whose reports and requests are answered here."
    readonly property var sections: [
        {
            "level": 1,
            "icon": "bedtime",
            "title": I18n.tr("Always-on display"),
            "intro": "",
            "images": [],
            "items": [
                {
                    "text": "<b>The screen dozes instead of going dark.</b> When <i>Settings → Idle</i> turns the screen off, it now dims to an always-on display: the time in the lock screen's own clock, the date, and a line of what is going on (the weather, the battery, the next alarm, the apps that wrote to you and what is playing), dim on true black, over the desktop and the lock screen alike. Any key, a click or a nudge of the mouse brings it back, and a password typed into the dark goes on into the field. The <i>Always-on display</i> switch under <i>Screen off after</i> turns the screen fully off again. (#135)",
                    "code": ""
                },
                {
                    "text": "<b>Easy on the panel.</b> The backlight only ever goes down with it and comes back with you, everything shifts a few pixels every minute so nothing burns into an OLED, and the lock screen underneath stops drawing. If the shell cannot be reached, the screen simply goes off as before. <code>qs ipc call aod doze</code> shows it on demand, and <code>wake</code>, <code>toggle</code>, <code>on</code>, <code>off</code> and <code>status</code> work from a script or a keybind.",
                    "code": ""
                }
            ]
        },
        {
            "level": 1,
            "icon": "print",
            "title": I18n.tr("Print"),
            "intro": "",
            "images": [
                {
                    "src": "assets/print-options.webp",
                    "alt": I18n.tr("Print's options for a Canon MG2500 printer, in Spanish and a green palette: its name and whether it is used first, then the paper size, colour, quality, the kind of paper, the ink, pages on each sheet, what to do when a page does not fit, last page first and both sides"),
                    "across": 2,
                    "share": 0.4837
                },
                {
                    "src": "assets/print-test-page.webp",
                    "alt": I18n.tr("Lucid's own test page: the logo, Your printer works, swatches of the inks and the theme's colours, a sweep of every hue, greys in tenths, fine lines and text sizes, and the printer, driver, connection and paper it printed on"),
                    "across": 2,
                    "share": 0.5163
                },
                {
                    "src": "assets/print-lamp-guide.webp",
                    "alt": I18n.tr("The lamp guide in Spanish: two orange flashes picked, a drawing of the printer with its lamp lit, and Canon's three steps for no paper in the rear tray, with its support code"),
                    "across": 2,
                    "share": 0.406
                },
                {
                    "src": "assets/print-scan.webp",
                    "alt": I18n.tr("Scanning in Spanish: the page waiting to be scanned, and the scanner's colour, detail and size beside it, above the Scan button"),
                    "across": 2,
                    "share": 0.594
                }
            ],
            "items": [
                {
                    "text": "<b>An app for your printers, and for scanning.</b> <i>Print</i> shows each printer with its state in words (<i>Ready</i>, <i>Printing</i>, <i>Out of paper</i>, <i>A cover is open</i>) and its ink, and beside them the queue: what each one is printing, page by page, with pause and cancel, and what printed lately, to print it again once you let it keep a day's copies.",
                    "code": ""
                },
                {
                    "text": "<b>Adding a printer.</b> <i>Add a printer</i> finds them by USB and on your network and says what each still needs. One that speaks IPP, as nearly every printer from the last ten years does, is added as it is; one that needs a driver gets the one matching its model, and Print installs Gutenprint when there is none. An address can be typed in too.",
                    "code": ""
                },
                {
                    "text": "<b>Your options, and the printer's own.</b> The paper (Letter, Oficio, Legal, A4 or a size of your own in millimetres), colour, quality, the kind of paper, which ink, pages on each sheet, what to do when a page does not fit, last page first and both sides are yours to set, with no password. The printer's own switches (paused, taking new jobs, shared on your network, its name, the one used first, its connection and its driver) ask for the administrator's password in Lucid's own dialog.",
                    "code": ""
                },
                {
                    "text": "<b>When a printer stops.</b> Over USB a printer never tells the computer it ran out of paper or jammed, so a job that has not moved for a minute counts as stopped: the printer's card asks, and a notification's <i>See why</i> opens a guide to its lamps. For the Canon PIXMA MG2500 series it is Canon's own table: count the orange flashes and get the cause, the steps, the support code and Canon's page, with a drawing of the printer in your colours that blinks its lamp as many times. Other printers get the general checks. <i>Tell me when a printer stops</i> keeps it watching from login, with no window.",
                    "code": ""
                },
                {
                    "text": "<b>Scanning.</b> <i>Scan</i> has a tab of its own: colour, detail and size, the page filling in as it scans, corners you drag to crop it, and pages you add, move or leave out. One page saves as a PDF, JPG or PNG and several as one PDF, in <i>Documents/Scans</i>.",
                    "code": ""
                },
                {
                    "text": "<b>A test page of Lucid's own</b>, light on ink and in your language: the inks and your theme's colours, a sweep of every hue, greys in tenths, fine lines and text sizes.",
                    "code": ""
                },
                {
                    "text": "On a computer without CUPS, or without SANE for scanning, Print installs them for you once you give your password. Its icon is one of Gravity's, in your wallpaper's colours. By Ciro Rivera in #146.",
                    "code": ""
                }
            ]
        },
        {
            "level": 1,
            "icon": "notifications",
            "title": I18n.tr("Notifications"),
            "intro": "",
            "images": [
                {
                    "src": "assets/notification-centre.webp",
                    "alt": I18n.tr("The notification centre under the bar: the title with 3 notifications from 2 apps, Do Not Disturb and Settings as round buttons, a new message from Vesktop on the accent colour, a collapsed Instagram stack from Zen under Earlier today with its second card as a single line, and Expand all and Clear all along the bottom"),
                    "across": 2,
                    "share": 0.5251
                },
                {
                    "src": "assets/notification-popup.webp",
                    "alt": I18n.tr("A notification popup under the bar: a message from Vesktop with the sender's picture in the circle and the app's icon on its corner, and a pill for 2 more beneath it"),
                    "across": 2,
                    "share": 0.4749
                }
            ],
            "items": [
                {
                    "text": "<b>A new notification centre.</b> The shade is rebuilt in Material You. Each app's notifications form one connected stack, its cards joined by thin seams. Collapsed, a stack shows its newest card in full and the next two as single lines, with a count that opens it; open, it gets a heading with the app, its count and a button that clears that app alone. Anything from the last few minutes sits on the accent colour, critical ones on the error colour.",
                    "code": ""
                },
                {
                    "text": "<b>Cards that read at a glance.</b> The app's icon sits in a tonal circle, and a picture a chat sends (a face, a photo) fills the circle with the app's icon on its corner. Titles and text are larger, the app's name is in the accent with the time beside it, actions are filled pills, and the close button shows when you point at a card. Popups, the corner cards and the lock screen all use the same card.",
                    "code": ""
                },
                {
                    "text": "<b>A proper header and footer.</b> A large title with a line under it (how many from how many apps, or that Do Not Disturb or quiet hours are holding them), Do Not Disturb and Settings as round buttons, and <i>Expand all</i>, <i>Collapse all</i> and <i>Clear all</i> along the bottom. With nothing waiting, a bell rings once as the shade opens.",
                    "code": ""
                },
                {
                    "text": "<b>Notifications with the bar off.</b> They used to arrive without a popup. Now they pop up in the bottom-right corner as cards like a screenshot's preview, newest by the corner, sliding in from the edge: swipe one right to dismiss it, or rest the pointer on them to keep them up. They stand above a screenshot's card when both are there.",
                    "code": ""
                },
                {
                    "text": "Cards below the first could stay half faded after a notification came in or a stack opened, in the shade and on the lock screen, and with three or more popups up, one could be drawn over another. Both are fixed.",
                    "code": ""
                }
            ]
        },
        {
            "level": 1,
            "icon": "lock",
            "title": I18n.tr("Lock screen"),
            "intro": "",
            "images": [],
            "items": [
                {
                    "text": "<b>Ten styles to start from.</b> Four are new. <i>Island</i> floats a single card in the middle with the time, the sign-in and a slot beneath. <i>Horizon</i> lays the time, the day and the sign-in along one band across the screen, at the middle or the lower third. <i>Gallery</i> leaves the wallpaper to itself, with the time low in one corner and the sign-in in the other, either way round. <i>Columns</i> shows the whole day at once, a column down each side and the time between them. The login screen wears them too.",
                    "code": ""
                },
                {
                    "text": "<b>Two more clock faces.</b> <i>Tiles</i> puts the hour and the minute on a tile each, the digits rolling over as they change; <i>Halo</i> sets the time inside a wavy ring that fills as the hour goes by.",
                    "code": ""
                },
                {
                    "text": "<b>New widgets.</b> <i>Calendar</i> (this month, or this week as a strip, with today marked), <i>Battery</i> (a halo or a meter, hidden on a machine without one), <i>Progress</i> (how much of the day, the week, the month or the year has gone) and, on the lock screen only, <i>Timers</i>: the running timer, focus session or stopwatch, counting. The first three show on the login screen as well.",
                    "code": ""
                },
                {
                    "text": "<b>Styles change in the editor.</b> <i>Settings → Lock screen</i> names the style in use, and <i>Change style</i> opens the editor with every style along its top. Only <i>Apply</i> keeps a new one, and each style keeps its own widgets.",
                    "code": ""
                },
                {
                    "text": "<b>No black flash when locking.</b> The lock decoded the wallpaper as it appeared, which held the screen black for most of a second with a large picture while its entrance played out unseen. The wallpaper is now ready before you lock, and the entrance starts on the first frame you see.",
                    "code": ""
                },
                {
                    "text": "The ring round the song on the lock screen ran at double speed and jumped back every second. It keeps time now.",
                    "code": ""
                }
            ]
        },
        {
            "level": 1,
            "icon": "wallpaper",
            "title": I18n.tr("Wallpaper and colours"),
            "intro": "",
            "images": [],
            "items": [
                {
                    "text": "<b>A new wallpaper brings its colours with it.</b> Its colours used to follow a second or more after the picture, longer still just after another change. Lucid now keeps the palette it works out for each picture, so one you have used before fades in with its colours, and the wallpaper picker works out the rest of its folder ahead of time, quietly; Lumen does the same for a picture as it offers <i>Set as wallpaper</i>. Browsing quickly, an older picture's colours can no longer land over a newer one's. Other apps follow a few seconds later, as before.",
                    "code": ""
                },
                {
                    "text": "<b>Nothing freezes while the colours change.</b> The shell laid a still of itself over the old colours and faded that away, so for a second nothing moved and the wallpaper strip ghosted as you browsed it. Now only the colours fade: the strip keeps sliding, the clock keeps ticking, and everything stays live while the palette changes under it.",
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
                    "text": "<b>Switch the bar off from a keybind.</b> <code>qs ipc call bar toggle</code> flips the Bar switch in Settings on every display, so any key can do it; <code>on</code>, <code>off</code> and <code>isEnabled</code> work from a script. (#143)",
                    "code": ""
                },
                {
                    "text": "<b>The bar slides away instead of vanishing.</b> Switched off, it slides out past the screen's edge and your windows take its room once it has gone; switched on, it slides back. Auto-hide and moving it to the other edge leave the same way, gathering speed as they go instead of darting off and trailing at the edge.",
                    "code": ""
                },
                {
                    "text": "Auto-hide's slide no longer stutters along at less than half speed: the workspace overview was resizing its window on every frame of it.",
                    "code": ""
                }
            ]
        },
        {
            "level": 1,
            "icon": "palette",
            "title": I18n.tr("Look and feel"),
            "intro": "",
            "images": [],
            "items": [
                {
                    "text": "<b>Toasts you notice.</b> A toast for something the machine did on its own (a keyboard layout, a USB drive, the camera, copied text) lands filled with the accent colour, holds a moment, then draws back into the disc behind its icon, its words changing colour as the edge passes them. A warning lands in the error colour with a short shake, a toast that changes in place flashes again, and all of them stay up a little longer. The Wi-Fi toast draws the bar's Wi-Fi icon, with as many bars as the signal has.",
                    "code": ""
                },
                {
                    "text": "<b>Play buttons that answer back.</b> Every play and pause button in the shell (on the lock screen, the media widget and the bar's media, the timers and stopwatch, the Clock app and KDE Connect) squares up while you hold it and springs back as you let go, and play turns into pause, the old symbol shrinking away as the new one pops in, instead of cutting from one to the other.",
                    "code": ""
                }
            ]
        },
        {
            "level": 1,
            "icon": "edit",
            "title": I18n.tr("Edit mode"),
            "intro": "",
            "images": [
                {
                    "src": "assets/edit-mode-wallpaper.webp",
                    "alt": I18n.tr("Edit mode over a wallpaper of a girl with an umbrella on sunlit steps: the Wallpaper sheet on the right with the wallpapers two to a row and the one in use outlined, the edit toolbar above the dock with Wallpaper picked, and the calendar and the weather on the shaded desktop")
                }
            ],
            "items": [
                {
                    "text": "<b>A sheet for the wallpaper.</b> <i>Wallpaper</i> on edit mode's toolbar opens a sheet of its own beside the desktop, like the bar's and the dock's: your wallpapers two to a row with their settings, and <i>Try the picker</i> to see the launcher's picker in the style you chose. <i>Revert</i> and <i>Undo</i> cover it, and <code>qs ipc call edit wallpaper</code> opens it.",
                    "code": ""
                },
                {
                    "text": "<b>Several wallpapers at once.</b> <i>Add wallpaper</i>, here and in <i>Settings → Theme</i>, takes more than one picture or video: one is put on, several are added to choose from.",
                    "code": ""
                },
                {
                    "text": "A sheet's list fades out at its ends while there is more to scroll, instead of stopping flat at the edge.",
                    "code": ""
                }
            ]
        },
        {
            "level": 1,
            "icon": "grid_view",
            "title": I18n.tr("Launcher"),
            "intro": "",
            "images": [],
            "items": [
                {
                    "text": "<b>Choose how many rows it shows.</b> <i>Settings → Launcher → Rows</i> sets how many results the panel shows before its list scrolls, from 4 to 14, starting at 9. It holds for every list in the launcher (applications, themes, commands, emoji, power actions and the clipboard history, which now shows as many entries as the rest). Section headings do not count, and on a short screen the panel stops at the screen's height.",
                    "code": ""
                }
            ]
        },
        {
            "level": 1,
            "icon": "settings",
            "title": I18n.tr("Settings"),
            "intro": "",
            "images": [],
            "items": [
                {
                    "text": "<b>The Bar and Dock pages preview your own setup.</b> Both are drawn on your wallpaper: the bar with your modules where you placed them and joined as you joined them, its clock, song, tray and workspaces showing what they really do, and the dock with your pinned apps and the open ones. Every size, margin, corner and blend on the page shows in them as you change it, a notch runs on into the screen's edge as it does on screen, and turning on auto-hide or changing how panels open plays out for a moment. The widget layouts' thumbnails draw your bar and dock the same way.",
                    "code": ""
                },
                {
                    "text": "The Widgets page no longer has a map of the desktop. A widget is still pinned from its right-click menu, or from its row in the widget panel.",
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
                    "text": "<b>Spotify in Lucid's colours.</b> Lucid has a Spicetify theme of its own: Spotify in Material You, laid out like Lumen, with Material icons, a seek bar that waves while it plays, and Lucid's motion. It changes colour with every wallpaper or theme while Spotify is open. With the Lucid look, the installer brings Spicetify along wherever Spotify is and puts the theme on, unless you already chose another Spicetify theme.",
                    "code": ""
                },
                {
                    "text": "<b>Spotify on Wayland.</b> The Lucid look also runs Spotify as a native Wayland app with smooth scrolling (two lines in <code>~/.config/spotify-flags.conf</code>, for the <code>spotify</code> package), so its pointer follows Lucid's like every other window's instead of keeping the colours it started with.",
                    "code": ""
                },
                {
                    "text": "Spotify's own menus, the <i>...</i> menu among them, no longer get a frosted frame from Hyprland.",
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
                    "text": "<b>A new install starts with a different bar, dock, windows and OSD.</b> The bar sits closer to the top with more room at the sides, and its contents are a touch larger. The clock is on one line with a short date, the tray shows each app's own icon, notifications show as a dot, and the media panel turns the cover like a record. The dock is a notch that tucks away while a window is in the way, with its icons on tiles and no magnification. Volume, brightness and lock-key changes rise out of the bottom edge as a notch too, the dock itself turning into it. Windows sit closer together, without shadows, with a faint border on the ones out of focus; a pinned window's border is in the accent, and a window asking for attention gets no tab or ripple. Settings you have already made stay as they are, and <i>Reset</i> on the Bar, Dock and Windows pages and on <i>OSD style</i> now goes back to these.",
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
                    "text": "<b>The login screen speaks your language.</b> It said <i>Type to sign in</i>, <i>Restart</i> and <i>Shut down</i> in English whatever language Lucid was set to. It now takes the language of the account picked on it and changes as you pick another; an account that has not signed in since this update follows the machine's language. The lock screen, the login screen and the always-on display also write the date the way your language does (<i>jueves, 26 de noviembre</i>), use its AM and PM, and ask <i>¿Reiniciar?</i> before a restart. (#132)",
                    "code": ""
                },
                {
                    "text": "<b>A quiet desktop is quiet again.</b> With nothing happening, the shell kept redrawing the bar dozens of times a second and kept an animation running for the hidden password dialog, which made the pointer feel heavy on high-refresh screens. At rest it now draws about once a second: in testing at 144 Hz its CPU use fell from about 9% to under 1%, and Hyprland's from about 4% to almost none. The colon in the bar's clock blinks now instead of fading. (#141)",
                    "code": ""
                },
                {
                    "text": "<b>Hyprland no longer crashes over the pointer.</b> With <i>Find the pointer</i> on, changing the wallpaper or the theme, quickly above all, could take Hyprland down: its settings were reloaded for the new colours just as the cursor plugin read the recoloured pointer. Every reload Lucid makes now waits for the pointer to finish. (#137, #142) Switching <i>Find the pointer</i> off crashed Hyprland too, and again at every start after, until it fell back to safe mode; it no longer does.",
                    "code": ""
                },
                {
                    "text": "<b>Typing no longer stops after a window goes fullscreen.</b> Going fullscreen or back, or switching from a fullscreen window to another workspace, could leave the keyboard with the desktop's widgets (with a note, a to-do list or GitHub on the desktop) or with the corner notifications, and a window only took typing again once you clicked it. Widgets now take the keyboard when you click them and give it back as soon as a window is focused, and the corner cards take it only while you write a reply. (#145)",
                    "code": ""
                },
                {
                    "text": "<b>Qt apps' text at the right size.</b> A GTK font written the Pango way, with a comma (<i>Noto Sans, 9</i>), reached Qt's settings as a broken font, and Qt and KDE apps came up tiny and thin. The comma is left out now, and the Environment page reads a font an earlier version wrote that way correctly, so applying it again repairs it. By @arturosasan in #148.",
                    "code": ""
                },
                {
                    "text": "<b>Updating keeps your alarms.</b> Installing over an earlier Lucid, or updating from Settings, left the Clock app's alarms behind in the old copy's backup. They come along now, with the running timers and the desktop icons' places.",
                    "code": ""
                },
                {
                    "text": "<b>A closed window no longer haunts its workspace.</b> A window that closed just as the shell read the window list could stay counted as open until the shell restarted: its workspace stayed marked in use on the bar, and it could linger in the dock, the workspace overview and the window switcher.",
                    "code": ""
                },
                {
                    "text": "On NVIDIA's open kernel modules, the default driver on current Arch and CachyOS, Lucid did not recognise the driver and kept the shell's animations at 60 fps. It uses the smoother Vulkan renderer there too now, as it already did with the older driver.",
                    "code": ""
                },
                {
                    "text": "With nothing playing, Lucid asked the sound server about its devices over and over, since each of its own questions counted as a change. It only asks when something changes now. (#138)",
                    "code": ""
                },
                {
                    "text": "A label too long for its share of a row of choices (\"Entre semana\") no longer runs out of its button; the button takes the width it needs. (#139)",
                    "code": ""
                },
                {
                    "text": "\"Tomorrow\" on the lock screen, the Today tab and the control centre counts days on the calendar, so 00:30 the day after tomorrow is no longer \"tomorrow\".",
                    "code": ""
                },
                {
                    "text": "The steps along the top of <i>Settings → Idle</i> (Dim, Lock, Screen off, Suspend) were always in English.",
                    "code": ""
                },
                {
                    "text": "The login screen's account menu keeps its shape as you point at it, and <i>Other account</i> is as round as the accounts above it.",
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
