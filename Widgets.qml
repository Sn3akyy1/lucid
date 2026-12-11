import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
pragma Singleton

Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    property bool loaded: false
    // set when the file on disk predates the board covering the whole output
    property bool needsLift: false
    property int nextId: 1
    property int topZ: 1
    // the primary layer reports its size here so spawn() can place a card sensibly
    property real canvasW: 1920
    property real canvasH: 1080
    readonly property int count: instances.count
    // one mask slot per widget on each layer, so the desktop holds this many
    readonly property int capacity: 20
    readonly property bool full: instances.count >= root.capacity
    readonly property alias model: instances
    // uid of the widget currently taking keystrokes, if any
    property string editUid: ""
    // uid of the card currently held by the pointer, and of the one showing its menu
    property string dragUid: ""
    property string menuUid: ""
    // the card under a drag or a resize and where it is this moment, before the
    // store hears of it: the desktop icons step out of its way as it goes
    property string liveUid: ""
    property rect liveRect: Qt.rect(0, 0, 0, 0)
    // the desktop's selection box while it is out, {screen, x, y, w, h} in board coords
    property var marquee: null
    // uid -> true for every card the box caught; they drag as one
    property var selection: ({})
    // the preset on the desktop right now, "" once the arrangement is your own
    property string presetId: ""
    // presets saved from your own desktop, in the same shape as the built-in ones
    property var userPresets: []
    // the unsaved arrangement a preset last replaced, so it is one click away
    property var lastLayout: []
    // the interface size the stored positions were laid out at; see fitToScale
    property real laidScale: 1
    // cards a preset took off while they still held something you wrote
    property var stash: []
    // the primary screen's cards as plain entries, for drawing it small
    property var desktopLayout: []
    // the screen the widget panel is open on, "" while it is shut
    property string panelScreen: ""
    readonly property bool panelOpen: root.panelScreen !== ""
    // a card the panel is pointing at, outlined on the desktop
    property string spotUid: ""
    // the card a drop from the panel made, so it settles in place instead of popping up
    property string landingUid: ""
    // the last layout only has somewhere to go back to while something else is showing
    readonly property bool canRestore: root.lastLayout.length > 0 && (root.presetId !== "" || instances.count === 0)

    signal spawned(string uid)

    // the layer covers the whole output, so a card can be dragged under the bar or
    // the dock on purpose. a freshly spawned one should still land clear of them:
    // these mirror the two windows' own exclusive zones
    readonly property real spawnTop: Prefs.barEnabled && !Prefs.barBottom ? Prefs.effectiveBarTopMargin + Theme.dp(Prefs.barHeight) + Prefs.shellGap : 0
    // a dynamic dock has no zone but is up whenever the desktop is
    readonly property real spawnBottom: Math.max((Prefs.dockOn && (!Prefs.dockAutoHide || Prefs.dockDynamicHide)) ? Theme.dp(Prefs.dockIconSize + 20) + Prefs.effectiveDockBottomMargin + Prefs.shellGap : 0, Prefs.barEnabled && Prefs.barBottom ? Prefs.effectiveBarTopMargin + Theme.dp(Prefs.barHeight) + Prefs.shellGap : 0)

    // one entry per category; a variant is another face on the same data, not another widget
    readonly property var catalogue: [{
        "id": "clock",
        "name": I18n.tr("Clock"),
        "blurb": I18n.tr("The time, in as much or as little detail as you want it."),
        "variants": [{
            "id": "digital",
            "name": I18n.tr("Digital"),
            "blurb": I18n.tr("Time over the date, weighted like a headline."),
            "w": 280,
            "h": 148
        }, {
            "id": "stack",
            "name": I18n.tr("Stacked"),
            "blurb": I18n.tr("Hour above minute, the way the bar draws it."),
            "w": 220,
            "h": 236
        }, {
            "id": "analog",
            "name": I18n.tr("Analog"),
            "blurb": I18n.tr("Hands and ticks. Turn on seconds for a sweep."),
            "w": 212,
            "h": 212
        }, {
            "id": "shape",
            "name": I18n.tr("Shape"),
            "blurb": I18n.tr("The time set inside one big expressive shape."),
            "w": 220,
            "h": 220
        }, {
            "id": "minimal",
            "name": I18n.tr("Minimal"),
            "blurb": I18n.tr("One line of time, no container behind it."),
            "w": 260,
            "h": 96
        }, {
            "id": "world",
            "name": I18n.tr("World"),
            "blurb": I18n.tr("Three cities at once, with their offsets."),
            "w": 264,
            "h": 200
        }, {
            "id": "oval",
            "name": I18n.tr("Oval"),
            "blurb": I18n.tr("The time on a band across a round face, the day over it."),
            "w": 220,
            "h": 220
        }, {
            "id": "dial",
            "name": I18n.tr("Dial"),
            "blurb": I18n.tr("Bold hands on a scalloped face, the seconds as a dot."),
            "w": 220,
            "h": 220
        }, {
            "id": "poster",
            "name": I18n.tr("Poster"),
            "blurb": I18n.tr("Hour over minute in huge figures, no container behind it."),
            "w": 216,
            "h": 272
        }],
        "options": [{
            "key": "hourMode",
            "label": I18n.tr("Hours"),
            "type": "choice",
            "def": "auto",
            "choices": [{
                "key": "auto",
                "label": I18n.tr("Shell")
            }, {
                "key": "12",
                "label": "12"
            }, {
                "key": "24",
                "label": "24"
            }]
        }, {
            "key": "seconds",
            "label": I18n.tr("Show seconds"),
            "type": "bool",
            "def": false,
            "variants": ["digital", "stack", "analog", "shape", "minimal", "world", "oval"]
        }, {
            "key": "dot",
            "label": I18n.tr("Seconds dot"),
            "type": "bool",
            "def": true,
            "variants": ["dial"]
        }, {
            "key": "showDate",
            "label": I18n.tr("Show the date"),
            "type": "bool",
            "def": true,
            "variants": ["digital", "stack", "analog", "shape", "minimal", "world", "oval", "dial"]
        }, {
            "key": "shape",
            "label": I18n.tr("Shape"),
            "type": "choice",
            "def": "cookie9",
            "variants": ["shape"],
            "choices": [{
                "key": "cookie9",
                "label": I18n.tr("Cookie")
            }, {
                "key": "sunny",
                "label": I18n.tr("Sunny")
            }, {
                "key": "clover8",
                "label": I18n.tr("Clover")
            }, {
                "key": "pentagon",
                "label": I18n.tr("Pentagon")
            }, {
                "key": "flower",
                "label": I18n.tr("Flower")
            }]
        }, {
            "key": "zones",
            "label": I18n.tr("Cities"),
            "type": "choice",
            "def": "eu",
            "variants": ["world"],
            "choices": [{
                "key": "eu",
                "label": I18n.tr("Europe")
            }, {
                "key": "us",
                "label": I18n.tr("Americas")
            }, {
                "key": "asia",
                "label": I18n.tr("Asia")
            }, {
                "key": "mine",
                "label": I18n.tr("Yours")
            }]
        }]
    }, {
        "id": "calendar",
        "name": I18n.tr("Calendar"),
        "blurb": I18n.tr("Where you are in the month, at a glance."),
        "variants": [{
            "id": "month",
            "name": I18n.tr("Month"),
            "blurb": I18n.tr("The full grid, today marked."),
            "w": 300,
            "h": 306
        }, {
            "id": "week",
            "name": I18n.tr("Week"),
            "blurb": I18n.tr("Seven days on a strip."),
            "w": 300,
            "h": 132
        }, {
            "id": "today",
            "name": I18n.tr("Today"),
            "blurb": I18n.tr("One enormous date and its weekday."),
            "w": 200,
            "h": 200
        }, {
            "id": "agenda",
            "name": I18n.tr("Agenda"),
            "blurb": I18n.tr("Today's date beside your next reminders."),
            "w": 320,
            "h": 200
        }],
        "options": [{
            "key": "showMonthName",
            "label": I18n.tr("Show the month"),
            "type": "bool",
            "def": true
        }]
    }, {
        "id": "progress",
        "name": I18n.tr("Progress"),
        "blurb": I18n.tr("How much of the day, the week, the month and the year has gone."),
        "variants": [{
            "id": "ring",
            "name": I18n.tr("Ring"),
            "blurb": I18n.tr("One wavy ring for the stretch you pick."),
            "w": 204,
            "h": 204
        }, {
            "id": "bars",
            "name": I18n.tr("Bars"),
            "blurb": I18n.tr("Day, week, month and year, a bar each."),
            "w": 300,
            "h": 204
        }, {
            "id": "dots",
            "name": I18n.tr("Year"),
            "blurb": I18n.tr("Every day of the year as a dot, the ones gone filled in."),
            "w": 300,
            "h": 212
        }],
        "options": [{
            "key": "span",
            "label": I18n.tr("Counts"),
            "type": "choice",
            "def": "day",
            "variants": ["ring"],
            "choices": [{
                "key": "day",
                "label": I18n.tr("Day")
            }, {
                "key": "week",
                "label": I18n.tr("Week")
            }, {
                "key": "month",
                "label": I18n.tr("Month")
            }, {
                "key": "year",
                "label": I18n.tr("Year")
            }]
        }]
    }, {
        "id": "system",
        "name": I18n.tr("System"),
        "blurb": I18n.tr("Processor, memory and disk while you work."),
        "variants": [{
            "id": "rings",
            "name": I18n.tr("Rings"),
            "blurb": I18n.tr("A thick ring per reading, its icon inside."),
            "w": 320,
            "h": 150
        }, {
            "id": "bars",
            "name": I18n.tr("Meters"),
            "blurb": I18n.tr("Labelled bars stacked in a column."),
            "w": 300,
            "h": 170
        }, {
            "id": "graph",
            "name": I18n.tr("Graph"),
            "blurb": I18n.tr("Two minutes of the processor, drawn."),
            "w": 320,
            "h": 200
        }, {
            "id": "tiles",
            "name": I18n.tr("Tiles"),
            "blurb": I18n.tr("Each reading in its own tile, filling as it climbs."),
            "w": 280,
            "h": 220
        }, {
            "id": "network",
            "name": I18n.tr("Network"),
            "blurb": I18n.tr("What is coming in and going out, live."),
            "w": 320,
            "h": 170
        }, {
            "id": "compact",
            "name": I18n.tr("Compact"),
            "blurb": I18n.tr("Just the numbers, in a row."),
            "w": 300,
            "h": 80
        }],
        "options": [{
            "key": "showCpu",
            "label": I18n.tr("Processor"),
            "type": "bool",
            "def": true,
            "variants": ["rings", "bars", "graph", "tiles", "compact"]
        }, {
            "key": "showRam",
            "label": I18n.tr("Memory"),
            "type": "bool",
            "def": true,
            "variants": ["rings", "bars", "graph", "tiles", "compact"]
        }, {
            "key": "showDisk",
            "label": I18n.tr("Disk"),
            "type": "bool",
            "def": true,
            "variants": ["rings", "bars", "graph", "tiles", "compact"]
        }, {
            "key": "showTemp",
            "label": I18n.tr("Temperature"),
            "type": "bool",
            "def": false,
            "variants": ["rings", "bars", "graph", "tiles", "compact"]
        }, {
            "key": "showGpu",
            "label": I18n.tr("Graphics, where the card reports it"),
            "type": "bool",
            "def": false,
            "variants": ["rings", "bars", "graph", "tiles", "compact"]
        }, {
            "key": "interval",
            "label": I18n.tr("Refresh"),
            "type": "choice",
            "def": "2",
            "choices": [{
                "key": "1",
                "label": I18n.tr("1s")
            }, {
                "key": "2",
                "label": I18n.tr("2s")
            }, {
                "key": "5",
                "label": I18n.tr("5s")
            }]
        }]
    }, {
        "id": "thermal",
        "name": I18n.tr("Thermals"),
        "blurb": I18n.tr("The graphics card, the fans, and how hot it is all running."),
        "variants": [{
            "id": "detail",
            "name": I18n.tr("Detail"),
            "blurb": I18n.tr("The graphics card in full, each fan, and the power profile."),
            "w": 308,
            "h": 236
        }, {
            "id": "rings",
            "name": I18n.tr("Rings"),
            "blurb": I18n.tr("GPU heat and load, CPU heat and the fans as arc gauges."),
            "w": 316,
            "h": 158
        }, {
            "id": "compact",
            "name": I18n.tr("Compact"),
            "blurb": I18n.tr("Two temperatures and a fan speed, in a row."),
            "w": 236,
            "h": 90
        }],
        "options": [{
            "key": "showFans",
            "label": I18n.tr("Fans"),
            "type": "bool",
            "def": true
        }, {
            "key": "showControls",
            "label": I18n.tr("Power profile and game mode"),
            "type": "bool",
            "def": true,
            "variants": ["detail"]
        }, {
            "key": "interval",
            "label": I18n.tr("Refresh"),
            "type": "choice",
            "def": "2",
            "choices": [{
                "key": "2",
                "label": I18n.tr("2s")
            }, {
                "key": "5",
                "label": I18n.tr("5s")
            }, {
                "key": "10",
                "label": I18n.tr("10s")
            }]
        }]
    }, {
        "id": "network",
        "name": I18n.tr("Network"),
        "blurb": I18n.tr("Which connection you are on, and what is moving over it."),
        "variants": [{
            "id": "graph",
            "name": I18n.tr("Graph"),
            "blurb": I18n.tr("A minute of download and upload, drawn."),
            "w": 308,
            "h": 186
        }, {
            "id": "detail",
            "name": I18n.tr("Detail"),
            "blurb": I18n.tr("Address, signal, VPN and whether the internet answers."),
            "w": 292,
            "h": 204
        }, {
            "id": "compact",
            "name": I18n.tr("Compact"),
            "blurb": I18n.tr("Down and up, as two numbers."),
            "w": 236,
            "h": 90
        }],
        "options": [{
            "key": "units",
            "label": I18n.tr("Units"),
            "type": "choice",
            "def": "bytes",
            "choices": [{
                "key": "bytes",
                "label": I18n.tr("MB/s")
            }, {
                "key": "bits",
                "label": I18n.tr("Mbit/s")
            }]
        }, {
            "key": "showAddress",
            "label": I18n.tr("Show addresses"),
            "type": "bool",
            "def": true,
            "variants": ["detail"]
        }, {
            "key": "interval",
            "label": I18n.tr("Refresh"),
            "type": "choice",
            "def": "1",
            "choices": [{
                "key": "1",
                "label": I18n.tr("1s")
            }, {
                "key": "2",
                "label": I18n.tr("2s")
            }, {
                "key": "5",
                "label": I18n.tr("5s")
            }]
        }]
    }, {
        "id": "battery",
        "name": I18n.tr("Battery"),
        "blurb": I18n.tr("Charge, and how long it has left."),
        "variants": [{
            "id": "ring",
            "name": I18n.tr("Ring"),
            "blurb": I18n.tr("A thick ring, turning a shape while it charges."),
            "w": 180,
            "h": 180
        }, {
            "id": "bar",
            "name": I18n.tr("Bar"),
            "blurb": I18n.tr("The cell itself, filling side on."),
            "w": 260,
            "h": 112
        }, {
            "id": "detail",
            "name": I18n.tr("Detail"),
            "blurb": I18n.tr("Charge, state, time left and draw."),
            "w": 280,
            "h": 170
        }, {
            "id": "devices",
            "name": I18n.tr("Devices"),
            "blurb": I18n.tr("This computer and every wireless battery beside it."),
            "w": 280,
            "h": 176
        }],
        "options": [{
            "key": "showTime",
            "label": I18n.tr("Time remaining"),
            "type": "bool",
            "def": true
        }, {
            "key": "warnLow",
            "label": I18n.tr("Turn red under 20%"),
            "type": "bool",
            "def": true
        }]
    }, {
        "id": "toggles",
        "name": I18n.tr("Quick toggles"),
        "blurb": I18n.tr("Wi-Fi, Bluetooth, Do not disturb and more, a tap away on the desktop."),
        "variants": [{
            "id": "shapes",
            "name": I18n.tr("Shapes"),
            "blurb": I18n.tr("Round switches that turn into shapes as they come on."),
            "w": 228,
            "h": 228
        }, {
            "id": "row",
            "name": I18n.tr("Row"),
            "blurb": I18n.tr("A pill of buttons that square up when on."),
            "w": 300,
            "h": 88
        }, {
            "id": "tiles",
            "name": I18n.tr("Tiles"),
            "blurb": I18n.tr("Quick Settings tiles, with each one's state spelled out."),
            "w": 392,
            "h": 168
        }],
        "options": [{
            "key": "set",
            "label": I18n.tr("Toggles"),
            "type": "choice",
            "def": "connect",
            "choices": [{
                "key": "connect",
                "label": I18n.tr("Radios")
            }, {
                "key": "evening",
                "label": I18n.tr("Evening")
            }, {
                "key": "sound",
                "label": I18n.tr("Sound")
            }]
        }]
    }, {
        "id": "media",
        "name": I18n.tr("Media"),
        "blurb": I18n.tr("Whatever is playing, with its artwork."),
        "variants": [{
            "id": "card",
            "name": I18n.tr("Card"),
            "blurb": I18n.tr("Artwork above the title and controls."),
            "w": 288,
            "h": 435
        }, {
            "id": "row",
            "name": I18n.tr("Row"),
            "blurb": I18n.tr("Artwork beside the title and controls."),
            "w": 330,
            "h": 118
        }, {
            "id": "art",
            "name": I18n.tr("Artwork"),
            "blurb": I18n.tr("The cover edge to edge, the track over it."),
            "w": 244,
            "h": 244
        }, {
            "id": "disc",
            "name": I18n.tr("Disc"),
            "blurb": I18n.tr("The cover as a record that turns while it plays."),
            "w": 220,
            "h": 220
        }, {
            "id": "pill",
            "name": I18n.tr("Pill"),
            "blurb": I18n.tr("A capsule, the cover round at one end with the track's progress circling it."),
            "w": 360,
            "h": 92
        }, {
            "id": "orbit",
            "name": I18n.tr("Orbit"),
            "blurb": I18n.tr("A round face: the cover at its heart, a wavy ring of progress, the controls along its foot."),
            "w": 240,
            "h": 240
        }, {
            "id": "shape",
            "name": I18n.tr("Shape"),
            "blurb": I18n.tr("The cover cut to a shape of its own, a new one easing in with every track."),
            "w": 236,
            "h": 300
        }, {
            "id": "capsule",
            "name": I18n.tr("Capsule"),
            "blurb": I18n.tr("A tall pill: the cover on top, the track turned on its side."),
            "w": 116,
            "h": 380
        }],
        "options": [{
            "key": "artTint",
            "label": I18n.tr("Colours from the artwork"),
            "type": "bool",
            "def": true
        }, {
            "key": "showProgress",
            "label": I18n.tr("Progress bar"),
            "type": "bool",
            "def": true
        }, {
            "key": "scroll",
            "label": I18n.tr("Scroll long titles"),
            "type": "bool",
            "def": true,
            "variants": ["card", "row", "pill", "capsule"]
        }]
    }, {
        "id": "visualiser",
        "name": I18n.tr("Visualiser"),
        "blurb": I18n.tr("Whatever is coming out of your speakers, drawn."),
        "variants": [{
            "id": "bars",
            "name": I18n.tr("Bars"),
            "blurb": I18n.tr("Columns off the baseline. Stretch it the width of the screen."),
            "w": 720,
            "h": 140,
            "resizable": true,
            "minW": 120,
            "minH": 36,
            "maxW": 5120,
            "maxH": 900
        }, {
            "id": "mirror",
            "name": I18n.tr("Mirror"),
            "blurb": I18n.tr("The same bands, opened out from a centre line."),
            "w": 640,
            "h": 160,
            "resizable": true,
            "minW": 120,
            "minH": 40,
            "maxW": 5120,
            "maxH": 900
        }, {
            "id": "wave",
            "name": I18n.tr("Wave"),
            "blurb": I18n.tr("One filled curve instead of separate bars."),
            "w": 560,
            "h": 150,
            "resizable": true,
            "minW": 120,
            "minH": 40,
            "maxW": 5120,
            "maxH": 900
        }],
        "options": [{
            "key": "density",
            "label": I18n.tr("Detail"),
            "type": "choice",
            "def": "normal",
            "choices": [{
                "key": "wide",
                "label": I18n.tr("Coarse")
            }, {
                "key": "normal",
                "label": I18n.tr("Normal")
            }, {
                "key": "fine",
                "label": I18n.tr("Fine")
            }]
        }, {
            "key": "tint",
            "label": I18n.tr("Bar colour"),
            "type": "choice",
            "def": "accent",
            "choices": [{
                "key": "accent",
                "label": I18n.tr("Accent")
            }, {
                "key": "gradient",
                "label": I18n.tr("Gradient")
            }, {
                "key": "mono",
                "label": I18n.tr("White")
            }]
        }, {
            "key": "frost",
            "label": I18n.tr("Frosted bars"),
            "type": "bool",
            "def": true
        }, {
            "key": "rounded",
            "label": I18n.tr("Rounded tips"),
            "type": "bool",
            "def": true,
            "variants": ["bars", "mirror"]
        }, {
            "key": "flip",
            "label": I18n.tr("Hang from the top"),
            "type": "bool",
            "def": false,
            "variants": ["bars", "wave"]
        }, {
            "key": "idleFade",
            "label": I18n.tr("Hide when silent"),
            "type": "bool",
            "def": true
        }]
    }, {
        "id": "lyrics",
        "name": I18n.tr("Lyrics"),
        "blurb": I18n.tr("The words of whatever is playing, in time with it. Looked up on lrclib.net."),
        "variants": [{
            "id": "words",
            "name": I18n.tr("Word by word"),
            "blurb": I18n.tr("Words pop in as they're sung, like video captions."),
            "w": 560,
            "h": 140,
            "resizable": true,
            "minW": 200,
            "minH": 70,
            "maxW": 3840,
            "maxH": 600
        }, {
            "id": "karaoke",
            "name": I18n.tr("Karaoke"),
            "blurb": I18n.tr("The line fills letter by letter as it is sung."),
            "w": 620,
            "h": 150,
            "resizable": true,
            "minW": 240,
            "minH": 80,
            "maxW": 3840,
            "maxH": 600
        }, {
            "id": "classic",
            "name": I18n.tr("Classic"),
            "blurb": I18n.tr("The whole song scrolling by, the sung line lit."),
            "w": 380,
            "h": 320,
            "resizable": true,
            "minW": 200,
            "minH": 140,
            "maxW": 1600,
            "maxH": 2000
        }],
        "options": [{
            "key": "card",
            "label": I18n.tr("Card behind the words"),
            "type": "bool",
            "def": true
        }, {
            "key": "outline",
            "label": I18n.tr("Outline a word now and then"),
            "type": "bool",
            "def": true,
            "variants": ["words"]
        }, {
            "key": "lines",
            "label": I18n.tr("Lines"),
            "type": "choice",
            "def": "two",
            "choices": [{
                "key": "one",
                "label": I18n.tr("One")
            }, {
                "key": "two",
                "label": I18n.tr("Two")
            }],
            "variants": ["words"]
        }, {
            "key": "idleFade",
            "label": I18n.tr("Hide without lyrics"),
            "type": "bool",
            "def": true
        }]
    }, {
        "id": "games",
        "name": I18n.tr("Games"),
        "blurb": I18n.tr("Your installed Steam games, one click from playing."),
        "variants": [{
            "id": "shelf",
            "name": I18n.tr("Shelf"),
            "blurb": I18n.tr("Covers in a row, last played first. Drag an edge to fit more."),
            "w": 452,
            "h": 236,
            "resizable": true,
            "minW": 160,
            "minH": 190,
            "maxW": 3840,
            "maxH": 560
        }, {
            "id": "hero",
            "name": I18n.tr("Last played"),
            "blurb": I18n.tr("The game you played last, over its artwork."),
            "w": 364,
            "h": 172
        }, {
            "id": "list",
            "name": I18n.tr("List"),
            "blurb": I18n.tr("One row per game."),
            "w": 300,
            "h": 280
        }],
        "options": [{
            "key": "order",
            "label": I18n.tr("Order"),
            "type": "choice",
            "def": "recent",
            "variants": ["shelf", "list"],
            "choices": [{
                "key": "recent",
                "label": I18n.tr("Last played")
            }, {
                "key": "name",
                "label": I18n.tr("A–Z")
            }]
        }, {
            "key": "gameModeOnLaunch",
            "label": I18n.tr("Game mode on launch"),
            "type": "bool",
            "def": false
        }]
    }, {
        "id": "shortcuts",
        "name": I18n.tr("Shortcuts"),
        "blurb": I18n.tr("Your dock's apps on shapes of their own, one tap from open."),
        "variants": [{
            "id": "shapes",
            "name": I18n.tr("Shapes"),
            "blurb": I18n.tr("Four apps on four shapes, straight on the wallpaper."),
            "w": 228,
            "h": 228
        }, {
            "id": "row",
            "name": I18n.tr("Row"),
            "blurb": I18n.tr("A pill of apps that bloom under the pointer."),
            "w": 300,
            "h": 88
        }, {
            "id": "folder",
            "name": I18n.tr("Folder"),
            "blurb": I18n.tr("Four apps with their names, like a folder on a phone."),
            "w": 252,
            "h": 236
        }],
        "options": [{
            "key": "start",
            "label": I18n.tr("Dock apps"),
            "type": "choice",
            "def": "0",
            "choices": [{
                "key": "0",
                "label": "1–4"
            }, {
                "key": "4",
                "label": "5–8"
            }, {
                "key": "8",
                "label": "9–12"
            }]
        }]
    }, {
        "id": "search",
        "name": I18n.tr("Search"),
        "blurb": I18n.tr("The launcher's search, kept on the desktop."),
        "variants": [{
            "id": "pill",
            "name": I18n.tr("Pill"),
            "blurb": I18n.tr("A search bar like a phone's, emoji and the clipboard at its end."),
            "w": 440,
            "h": 72
        }, {
            "id": "bar",
            "name": I18n.tr("With modes"),
            "blurb": I18n.tr("The search bar over the launcher's modes, each on a shape."),
            "w": 440,
            "h": 172
        }],
        "options": []
    }, {
        "id": "github",
        "name": "GitHub",
        "blurb": I18n.tr("Your contributions, the way your profile draws them."),
        "variants": [{
            "id": "year",
            "name": I18n.tr("Year"),
            "blurb": I18n.tr("The contribution graph. Drag an edge to fit more weeks."),
            "w": 452,
            "h": 176,
            "resizable": true,
            "minW": 200,
            "minH": 150,
            "maxW": 3840,
            "maxH": 320
        }, {
            "id": "streak",
            "name": I18n.tr("Streak"),
            "blurb": I18n.tr("Days in a row, today and the year, over the last few days."),
            "w": 300,
            "h": 168
        }],
        "options": [{
            "key": "months",
            "label": I18n.tr("Month names"),
            "type": "bool",
            "def": true,
            "variants": ["year"]
        }, {
            "key": "user",
            "label": "",
            "type": "hidden",
            "def": ""
        }]
    }, {
        "id": "weather",
        "name": I18n.tr("Weather"),
        "blurb": I18n.tr("Conditions now and over the next few days."),
        "variants": [{
            "id": "current",
            "name": I18n.tr("Current"),
            "blurb": I18n.tr("Temperature, condition and the feel of it."),
            "w": 264,
            "h": 168
        }, {
            "id": "forecast",
            "name": I18n.tr("Forecast"),
            "blurb": I18n.tr("Today plus the next three days."),
            "w": 320,
            "h": 232
        }, {
            "id": "compact",
            "name": I18n.tr("Compact"),
            "blurb": I18n.tr("An icon and a number."),
            "w": 196,
            "h": 96
        }, {
            "id": "hourly",
            "name": I18n.tr("Hourly"),
            "blurb": I18n.tr("The next twelve hours as a temperature curve."),
            "w": 360,
            "h": 188
        }, {
            "id": "detail",
            "name": I18n.tr("Details"),
            "blurb": I18n.tr("Feels like, high and low, rain, humidity and wind beside the reading."),
            "w": 340,
            "h": 204
        }],
        "options": []
    }, {
        "id": "sun",
        "name": I18n.tr("Sun"),
        "blurb": I18n.tr("Sunrise, sunset and the daylight left, worked out where you are."),
        "variants": [{
            "id": "arc",
            "name": I18n.tr("Arc"),
            "blurb": I18n.tr("The sun on its road across the sky, both ends of the day under it."),
            "w": 300,
            "h": 184
        }, {
            "id": "times",
            "name": I18n.tr("Times"),
            "blurb": I18n.tr("Sunrise over sunset, a wave between them."),
            "w": 264,
            "h": 176
        }, {
            "id": "compact",
            "name": I18n.tr("Compact"),
            "blurb": I18n.tr("Whichever comes next, and when."),
            "w": 248,
            "h": 88
        }],
        "options": []
    }, {
        "id": "notes",
        "name": I18n.tr("Notes"),
        "blurb": I18n.tr("A scrap of paper that survives a reboot."),
        "variants": [{
            "id": "sticky",
            "name": I18n.tr("Sticky"),
            "blurb": I18n.tr("A tinted square in soft, round type."),
            "w": 244,
            "h": 244
        }, {
            "id": "lined",
            "name": I18n.tr("Lined"),
            "blurb": I18n.tr("A ruled sheet that counts your words."),
            "w": 308,
            "h": 240
        }, {
            "id": "headline",
            "name": I18n.tr("Headline"),
            "blurb": I18n.tr("One line in display type, sized to fill the card."),
            "w": 320,
            "h": 150
        }],
        "options": [{
            "key": "tint",
            "label": "",
            "type": "hidden",
            "def": ""
        }, {
            "key": "edited",
            "label": "",
            "type": "hidden",
            "def": 0
        }, {
            "key": "text",
            "label": "",
            "type": "hidden",
            "def": ""
        }]
    }, {
        "id": "todo",
        "name": "To-do",
        "blurb": I18n.tr("A short list you can tick off."),
        "variants": [{
            "id": "list",
            "name": I18n.tr("List"),
            "blurb": I18n.tr("Everything, with a checkbox each."),
            "w": 290,
            "h": 300
        }, {
            "id": "focus",
            "name": I18n.tr("Focus"),
            "blurb": I18n.tr("The next thing, big, with done and later."),
            "w": 280,
            "h": 220
        }],
        "options": [{
            "key": "hideDone",
            "label": I18n.tr("Hide finished items"),
            "type": "bool",
            "def": false
        }, {
            "key": "items",
            "label": "",
            "type": "hidden",
            "def": "[]"
        }]
    }, {
        "id": "palette",
        "name": I18n.tr("Palette"),
        "blurb": I18n.tr("The colours the shell is currently built from."),
        "variants": [{
            "id": "swatches",
            "name": I18n.tr("Roles"),
            "blurb": I18n.tr("Six roles, each in its own shape. Click to copy."),
            "w": 300,
            "h": 232
        }, {
            "id": "ramp",
            "name": I18n.tr("Ramp"),
            "blurb": I18n.tr("The accent walked down its tonal scale."),
            "w": 300,
            "h": 140
        }, {
            "id": "scheme",
            "name": I18n.tr("Scheme"),
            "blurb": I18n.tr("Four key colours, each a column of tones."),
            "w": 300,
            "h": 220
        }],
        "options": [{
            "key": "showHex",
            "label": I18n.tr("Show hex values"),
            "type": "bool",
            "def": true
        }]
    }, {
        "id": "kdeconnect",
        "name": I18n.tr("Phone"),
        "blurb": I18n.tr("Phone status, battery, signal and quick controls via KDE Connect."),
        "variants": [{
            "id": "card",
            "name": I18n.tr("Card"),
            "blurb": I18n.tr("Battery, signal and a row of quick actions."),
            "w": 290,
            "h": 150
        }, {
            "id": "compact",
            "name": I18n.tr("Compact"),
            "blurb": I18n.tr("One row: the phone, its charge, a ring button."),
            "w": 260,
            "h": 80
        }, {
            "id": "remote",
            "name": I18n.tr("Remote"),
            "blurb": I18n.tr("What the phone is playing, and the quick actions."),
            "w": 300,
            "h": 214
        }],
        "options": [{
            "key": "showShare",
            "label": I18n.tr("Send file button"),
            "type": "bool",
            "def": true
        }, {
            "key": "showRing",
            "label": I18n.tr("Ring button"),
            "type": "bool",
            "def": true
        }, {
            "key": "showClipboard",
            "label": I18n.tr("Clipboard button"),
            "type": "bool",
            "def": true
        }, {
            "key": "showBrowse",
            "label": I18n.tr("Browse files button"),
            "type": "bool",
            "def": true,
            "variants": ["card", "remote"]
        }, {
            "key": "deviceId",
            "label": "",
            "type": "hidden",
            "def": ""
        }]
    }, {
        "id": "timer",
        "name": I18n.tr("Timer"),
        "blurb": I18n.tr("Countdowns, a pomodoro and a stopwatch, shared with the bar's clock."),
        "variants": [{
            "id": "ring",
            "name": I18n.tr("Countdown"),
            "blurb": I18n.tr("The nearest timer in a ring, or one-tap lengths to start one."),
            "w": 220,
            "h": 250
        }, {
            "id": "pomodoro",
            "name": I18n.tr("Pomodoro"),
            "blurb": I18n.tr("Focus and break phases, a dot for every round."),
            "w": 230,
            "h": 280
        }, {
            "id": "stopwatch",
            "name": I18n.tr("Stopwatch"),
            "blurb": I18n.tr("Hundredths in the accent, lap and reset beside it."),
            "w": 280,
            "h": 170
        }],
        "options": [{
            "key": "presets",
            "label": I18n.tr("Quick lengths"),
            "type": "choice",
            "def": "1,5,10,25",
            "variants": ["ring"],
            "choices": [{
                "key": "1,5,10,25",
                "label": I18n.tr("Short")
            }, {
                "key": "5,15,30,60",
                "label": I18n.tr("Long")
            }, {
                "key": "3,4,8,12",
                "label": I18n.tr("Kitchen")
            }]
        }]
    }, {
        "id": "glance",
        "name": I18n.tr("At a Glance"),
        "blurb": I18n.tr("The date and weather, and the one thing worth knowing now."),
        "variants": [{
            "id": "line",
            "name": I18n.tr("On the wallpaper"),
            "blurb": I18n.tr("White type straight on the wallpaper, no card."),
            "w": 460,
            "h": 96
        }, {
            "id": "card",
            "name": I18n.tr("Card"),
            "blurb": I18n.tr("The same two lines on a tonal card."),
            "w": 440,
            "h": 110
        }],
        "options": []
    }, {
        "id": "photo",
        "name": I18n.tr("Photo"),
        "blurb": I18n.tr("A frame that turns over your pictures on its own."),
        "variants": [{
            "id": "frame",
            "name": I18n.tr("Frame"),
            "blurb": I18n.tr("The photo filling the card, its date on a chip."),
            "w": 300,
            "h": 220
        }, {
            "id": "shape",
            "name": I18n.tr("Shape"),
            "blurb": I18n.tr("Cut to an expressive shape, straight on the wallpaper."),
            "w": 220,
            "h": 220
        }, {
            "id": "polaroid",
            "name": I18n.tr("Print"),
            "blurb": I18n.tr("A print with the day it was taken written under it."),
            "w": 230,
            "h": 270
        }],
        "options": [{
            "key": "source",
            "label": I18n.tr("Pictures from"),
            "type": "choice",
            "def": "pictures",
            "choices": [{
                "key": "pictures",
                "label": I18n.tr("Pictures")
            }, {
                "key": "wallpapers",
                "label": I18n.tr("Wallpapers")
            }, {
                "key": "screenshots",
                "label": I18n.tr("Screenshots")
            }]
        }, {
            "key": "every",
            "label": I18n.tr("Change every"),
            "type": "choice",
            "def": "15",
            "choices": [{
                "key": "0",
                "label": I18n.tr("Never")
            }, {
                "key": "5",
                "label": I18n.tr("5 min")
            }, {
                "key": "15",
                "label": I18n.tr("15 min")
            }, {
                "key": "60",
                "label": I18n.tr("Hour")
            }]
        }, {
            "key": "shape",
            "label": I18n.tr("Shape"),
            "type": "choice",
            "def": "cookie12",
            "variants": ["shape"],
            "choices": [{
                "key": "cookie12",
                "label": I18n.tr("Cookie")
            }, {
                "key": "clover4",
                "label": I18n.tr("Clover")
            }, {
                "key": "arch",
                "label": I18n.tr("Arch")
            }, {
                "key": "circle",
                "label": I18n.tr("Circle")
            }]
        }, {
            "key": "showDate",
            "label": I18n.tr("Show the date"),
            "type": "bool",
            "def": true,
            "variants": ["frame"]
        }]
    }, {
        "id": "fetch",
        "name": I18n.tr("Fetch"),
        "blurb": I18n.tr("Your machine, the way a fetch script prints it."),
        "variants": [{
            "id": "card",
            "name": I18n.tr("Card"),
            "blurb": I18n.tr("The Lucida mark, who you are, and a labelled list."),
            "w": 330,
            "h": 344
        }, {
            "id": "terminal",
            "name": I18n.tr("Terminal"),
            "blurb": I18n.tr("A prompt and the fetch printed under it in mono."),
            "w": 380,
            "h": 318
        }],
        "options": []
    }]

    // the full-width bars every preset stands on. listed first in each, so the cards
    // after them sit on top wherever a peak reaches up behind one
    readonly property var footBars: ({ "type": "visualiser", "variant": "bars", "at": "bl", "x": 0, "y": 940, "w": 1920, "h": 140, "stretch": true, "pinned": true, "opts": { "density": "fine" } })

    // laid out on a 1920x1080 screen at interface size 1. "at" pins a card to an edge,
    // t/m/b then l/c/r, so a cluster holds together at any other size, and it grows or
    // shrinks about that corner; "stretch" pins both sides. the grid: 40 in from the
    // sides, the top row at y 100 under the bar, 16 between cards, and nothing below
    // y 924, clear of the bars. a column shares one width, zoomed to it where it must
    readonly property var presets: [{
        "id": "collage",
        "name": I18n.tr("Collage"),
        "blurb": I18n.tr("Notes, cover art, the time and your charge, stacked on the right."),
        "cards": [
            root.footBars,
            { "type": "notes", "variant": "sticky", "at": "tr", "x": 1636, "y": 100 },
            { "type": "media", "variant": "art", "at": "tr", "x": 1376, "y": 172 },
            { "type": "battery", "variant": "ring", "at": "tr", "x": 1637, "y": 360, "zoom": 1.35 },
            { "type": "clock", "variant": "stack", "at": "tr", "x": 1376, "y": 432, "zoom": 1.11 }
        ]
    }, {
        "id": "bookends",
        "name": I18n.tr("Bookends"),
        "blurb": I18n.tr("Date and weather on the left, the time and your music on the right."),
        "cards": [
            root.footBars,
            { "type": "calendar", "variant": "month", "at": "tl", "x": 40, "y": 100 },
            { "type": "weather", "variant": "compact", "at": "tl", "x": 40, "y": 422, "zoom": 1.53 },
            { "type": "clock", "variant": "stack", "at": "br", "x": 1592, "y": 164, "zoom": 1.31 },
            { "type": "media", "variant": "card", "at": "br", "x": 1592, "y": 489 }
        ]
    }, {
        "id": "dashboard",
        "name": I18n.tr("Dashboard"),
        "blurb": I18n.tr("The day down the left, the machine and your list down the right."),
        "cards": [
            root.footBars,
            { "type": "clock", "variant": "stack", "at": "bl", "x": 40, "y": 281, "zoom": 1.36 },
            { "type": "media", "variant": "card", "at": "bl", "x": 356, "y": 281, "zoom": 1.09 },
            { "type": "calendar", "variant": "month", "at": "bl", "x": 40, "y": 618 },
            { "type": "weather", "variant": "compact", "at": "bl", "x": 356, "y": 771, "zoom": 1.6 },
            { "type": "battery", "variant": "bar", "at": "tr", "x": 1581, "y": 100, "zoom": 1.15 },
            { "type": "system", "variant": "rings", "at": "tr", "x": 1579, "y": 245, "zoom": 0.94 },
            { "type": "system", "variant": "graph", "at": "tr", "x": 1579, "y": 402, "zoom": 0.94 },
            { "type": "todo", "variant": "list", "at": "tr", "x": 1581, "y": 606, "zoom": 1.03 }
        ]
    }, {
        "id": "minimal",
        "name": I18n.tr("Minimal"),
        "blurb": I18n.tr("Just the time on the wallpaper, and the music along the bottom."),
        "cards": [
            root.footBars,
            { "type": "clock", "variant": "minimal", "at": "bl", "x": 40, "y": 756, "zoom": 1.75 }
        ]
    }, {
        "id": "focus",
        "name": I18n.tr("Focus"),
        "blurb": I18n.tr("The time and what is left to do, front and centre."),
        "cards": [
            root.footBars,
            { "type": "clock", "variant": "analog", "at": "tc", "x": 639, "y": 100, "zoom": 1.3 },
            { "type": "todo", "variant": "focus", "at": "tc", "x": 931, "y": 100, "zoom": 1.25 }
        ]
    }, {
        "id": "planner",
        "name": I18n.tr("Planner"),
        "blurb": I18n.tr("The hour, the month, a list and a notepad, in reading order."),
        "cards": [
            root.footBars,
            { "type": "clock", "variant": "digital", "at": "tl", "x": 40, "y": 100, "zoom": 1.07 },
            { "type": "todo", "variant": "list", "at": "tl", "x": 356, "y": 100, "zoom": 1.06 },
            { "type": "calendar", "variant": "month", "at": "tl", "x": 40, "y": 274 },
            { "type": "notes", "variant": "lined", "at": "tl", "x": 356, "y": 434 }
        ]
    }, {
        "id": "studio",
        "name": I18n.tr("Studio"),
        "blurb": I18n.tr("Big cover art, and the sound as one flowing wave beside it."),
        "cards": [
            { "type": "visualiser", "variant": "wave", "at": "bl", "x": 422, "y": 930, "w": 1498, "h": 150, "stretch": true, "pinned": true, "opts": { "tint": "gradient" } },
            { "type": "media", "variant": "art", "at": "bl", "x": 40, "y": 674, "zoom": 1.5 }
        ]
    }, {
        "id": "moodboard",
        "name": I18n.tr("Moodboard"),
        "blurb": I18n.tr("Your palette beside the cover art, and a note for ideas."),
        "cards": [
            root.footBars,
            { "type": "media", "variant": "art", "at": "tl", "x": 40, "y": 100 },
            { "type": "palette", "variant": "swatches", "at": "tl", "x": 300, "y": 100 },
            { "type": "palette", "variant": "ramp", "at": "tl", "x": 300, "y": 348 },
            { "type": "notes", "variant": "sticky", "at": "tl", "x": 40, "y": 360, "opts": { "tint": "tertiary" } }
        ]
    }, {
        "id": "briefing",
        "name": I18n.tr("Briefing"),
        "blurb": I18n.tr("The day across the top, a timer and a photo under it."),
        "cards": [
            root.footBars,
            { "type": "glance", "variant": "line", "at": "tl", "x": 40, "y": 100 },
            { "type": "timer", "variant": "ring", "at": "tl", "x": 40, "y": 212, "zoom": 1.01 },
            { "type": "photo", "variant": "shape", "at": "tl", "x": 278, "y": 212, "zoom": 1.01 },
            { "type": "calendar", "variant": "agenda", "at": "tr", "x": 1499, "y": 100, "zoom": 1.19 },
            { "type": "fetch", "variant": "terminal", "at": "tr", "x": 1500, "y": 354 }
        ]
    }, {
        "id": "traveller",
        "name": I18n.tr("Traveller"),
        "blurb": I18n.tr("Three cities, the forecast and the week ahead."),
        "cards": [
            root.footBars,
            { "type": "clock", "variant": "world", "at": "tr", "x": 1561, "y": 100, "zoom": 1.21 },
            { "type": "weather", "variant": "forecast", "at": "tr", "x": 1560, "y": 358 },
            { "type": "calendar", "variant": "week", "at": "tr", "x": 1559, "y": 606, "zoom": 1.07 }
        ]
    }, {
        "id": "monitor",
        "name": I18n.tr("Monitor"),
        "blurb": I18n.tr("Load, memory, disk and charge, tucked into a corner."),
        "cards": [
            root.footBars,
            { "type": "system", "variant": "rings", "at": "br", "x": 1244, "y": 558 },
            { "type": "battery", "variant": "detail", "at": "br", "x": 1580, "y": 556, "zoom": 1.07 },
            { "type": "system", "variant": "bars", "at": "br", "x": 1580, "y": 754 },
            { "type": "system", "variant": "graph", "at": "br", "x": 1244, "y": 724 }
        ]
    }, {
        "id": "corners",
        "name": I18n.tr("Corners"),
        "blurb": I18n.tr("One card in each corner and nothing in the middle."),
        "cards": [
            root.footBars,
            { "type": "clock", "variant": "digital", "at": "tl", "x": 40, "y": 100 },
            { "type": "weather", "variant": "current", "at": "tr", "x": 1616, "y": 100 },
            { "type": "media", "variant": "row", "at": "bl", "x": 40, "y": 806 },
            { "type": "battery", "variant": "bar", "at": "br", "x": 1620, "y": 812 }
        ]
    }, {
        "id": "expressive",
        "name": I18n.tr("Expressive"),
        "blurb": I18n.tr("Shaped toggles and apps, the sun and the day's progress, in Material You's shapes."),
        "cards": [
            root.footBars,
            { "type": "clock", "variant": "dial", "at": "tl", "x": 40, "y": 100, "zoom": 1.04 },
            { "type": "toggles", "variant": "shapes", "at": "tl", "x": 284, "y": 100 },
            { "type": "progress", "variant": "ring", "at": "tl", "x": 40, "y": 345, "zoom": 1.12 },
            { "type": "sun", "variant": "times", "at": "tl", "x": 284, "y": 371 },
            { "type": "search", "variant": "pill", "at": "tr", "x": 1440, "y": 100 },
            { "type": "weather", "variant": "detail", "at": "tr", "x": 1540, "y": 188 },
            { "type": "shortcuts", "variant": "shapes", "at": "tr", "x": 1652, "y": 408 }
        ]
    }]

    // every way the store finishes loading, an empty or missing file included
    onLoadedChanged: root.fitToScale()

    function typeAt(typeId) {
        for (var i = 0; i < root.catalogue.length; i++) {
            if (root.catalogue[i].id === typeId)
                return root.catalogue[i];

        }
        return null;
    }

    function variantAt(typeId, variantId) {
        var t = root.typeAt(typeId);
        if (!t)
            return null;

        for (var i = 0; i < t.variants.length; i++) {
            if (t.variants[i].id === variantId)
                return t.variants[i];

        }
        return t.variants[0];
    }

    // a variant that carries its own size instead of taking the catalogue's
    function resizable(typeId, variantId) {
        var v = root.variantAt(typeId, variantId);
        return v !== null && v.resizable === true;
    }

    // what a card's stored size is drawn at: a catalogue size follows the interface
    // size, a card that was dragged to its own size keeps it. `at` defaults to now
    function sizeScale(typeId, variantId, at) {
        if (root.resizable(typeId, variantId))
            return 1;

        return at !== undefined ? at : Prefs.interfaceScale;
    }

    // a new card's stored size: the catalogue's as authored, or for a card that keeps
    // its own size, the catalogue's at the interface size it is born at
    function freshSize(typeId, v) {
        if (v.resizable !== true)
            return ({
                "w": v.w,
                "h": v.h
            });

        var lim = root.sizeLimits(typeId, v.id);
        var k = Prefs.interfaceScale;
        return ({
            "w": Math.round(Math.max(lim.minW, Math.min(lim.maxW, v.w * k))),
            "h": Math.round(Math.max(lim.minH, Math.min(lim.maxH, v.h * k)))
        });
    }

    function sizeLimits(typeId, variantId) {
        var v = root.variantAt(typeId, variantId);
        return ({
            "minW": (v && v.minW) ? v.minW : 120,
            "minH": (v && v.minH) ? v.minH : 60,
            "maxW": (v && v.maxW) ? v.maxW : 5120,
            "maxH": (v && v.maxH) ? v.maxH : 2160
        });
    }

    // every card can sit on any of the m3 containers
    readonly property var toneOption: ({
        "key": "tone",
        "label": I18n.tr("Colour"),
        "type": "choice",
        "def": "auto",
        "choices": [{
            "key": "auto",
            "label": I18n.tr("Auto")
        }, {
            "key": "surface",
            "label": I18n.tr("Surface")
        }, {
            "key": "primary",
            "label": I18n.tr("Primary")
        }, {
            "key": "secondary",
            "label": I18n.tr("Secondary")
        }, {
            "key": "tertiary",
            "label": I18n.tr("Tertiary")
        }]
    })

    function allOptions(t) {
        return t.options.concat([root.toneOption]);
    }

    // options the given variant actually honours
    function optionsFor(typeId, variantId) {
        var t = root.typeAt(typeId);
        if (!t)
            return [];

        return root.allOptions(t).filter((o) => {
            return o.type !== "hidden" && (!o.variants || o.variants.indexOf(variantId) >= 0);
        });
    }

    function defaultOptions(typeId) {
        var t = root.typeAt(typeId);
        var out = {};
        if (!t)
            return out;

        var all = root.allOptions(t);
        for (var i = 0; i < all.length; i++) out[all[i].key] = all[i].def
        return out;
    }

    function indexOf(uid) {
        for (var i = 0; i < instances.count; i++) {
            if (instances.get(i).uid === uid)
                return i;

        }
        return -1;
    }

    function countOfType(typeId) {
        var n = 0;
        for (var i = 0; i < instances.count; i++) {
            if (instances.get(i).wtype === typeId)
                n++;

        }
        return n;
    }

    function countOfVariant(typeId, variantId) {
        var n = 0;
        for (var i = 0; i < instances.count; i++) {
            var e = instances.get(i);
            if (e.wtype === typeId && e.wvariant === variantId)
                n++;

        }
        return n;
    }

    // walks a coarse grid for the first slot that clears everything already placed.
    // `where` is optional: {screen, w, h, avoid}, for a screen other than the main one
    // and a rect, such as the widget panel, that a fresh card should not land under
    function freeSpot(w, h, where) {
        var o = where || ({});
        var W = o.w || root.canvasW;
        var H = o.h || root.canvasH;
        var pad = 28;
        var step = 24;
        var top = root.spawnTop + pad;
        var maxX = Math.max(pad, W - w - pad);
        var maxY = Math.max(top, H - root.spawnBottom - h - pad);
        var taken = [];
        for (var i = 0; i < instances.count; i++) {
            var e = instances.get(i);
            if (!e.closing && (o.screen === undefined || root.isOnScreen(e, o.screen)))
                taken.push({
                "x": e.wx,
                "y": e.wy,
                "w": e.bw * e.zoom * root.sizeScale(e.wtype, e.wvariant),
                "h": e.bh * e.zoom * root.sizeScale(e.wtype, e.wvariant)
            });

        }
        if (o.avoid)
            taken.push(o.avoid);

        // on the icons' screen, twice: clear of the icons too if it can be, then
        // of the other cards alone (icons step aside for a card, never the reverse)
        var iconScreen = DesktopIcons.live && DesktopIcons.screen && (o.screen === undefined || o.screen === DesktopIcons.screen.name);
        for (var pass = iconScreen ? 0 : 1; pass < 2; pass++) {
            for (var y = top; y <= maxY; y += step) {
                for (var x = pad; x <= maxX; x += step) {
                    var clear = pass === 1 || !DesktopIcons.overlapsIcons(x, y, w, h);
                    for (var k = 0; k < taken.length && clear; k++) {
                        var t = taken[k];
                        if (x < t.x + t.w + 18 && x + w + 18 > t.x && y < t.y + t.h + 18 && y + h + 18 > t.y)
                            clear = false;

                    }
                    if (clear)
                        return ({
                            "x": x,
                            "y": y
                        });

                }
            }
        }
        var n = instances.count;
        var left = o.avoid ? Math.min(maxX, o.avoid.x + o.avoid.w + pad) : pad;
        return ({
            "x": Math.min(maxX, left + (n % 8) * 34),
            "y": Math.min(maxY, top + (n % 8) * 34)
        });
    }

    function setLive(uid, x, y, w, h) {
        root.liveRect = Qt.rect(x, y, w, h);
        root.liveUid = uid;
    }

    // a card kept to one workspace goes wherever that workspace is open. a card
    // with no screen of its own follows the main one
    function isOnScreen(e, name) {
        var held = root.workspaceScreen(e.workspace);
        if (held !== "")
            return held === name;

        if (e.screenName !== "")
            return e.screenName === name;

        var scr = root.primaryScreen();
        return scr !== null && scr.name === name;
    }

    // the output a workspace is open on, "" when it is not open anywhere
    function workspaceScreen(name) {
        if (!name)
            return "";

        var all = Hyprland.workspaces.values;
        for (var i = 0; i < all.length; i++) {
            if (all[i].name === name)
                return all[i].monitor ? all[i].monitor.name : "";

        }
        return "";
    }

    function showWorkspace(name) {
        var target = /^\d+$/.test(name) ? name : "'name:" + String(name).replace(/\\/g, "\\\\").replace(/'/g, "\\'") + "'";
        Hyprland.dispatch("hl.dsp.focus({workspace=" + target + "})");
    }

    // where a card dragged to nx, ny settles: the screen's edges and centre lines and
    // the other cards' edges, centres and a gap beside them. `others` are items with
    // x, y, width, height. gx/gy are the guide lines to draw, -1 for none
    function snapBox(W, H, w, h, nx, ny, others) {
        var pad = 20;
        var gap = 16;
        var xs = [{
            "v": pad,
            "g": pad
        }, {
            "v": W - pad - w,
            "g": W - pad
        }, {
            "v": (W - w) / 2,
            "g": W / 2
        }];
        var ys = [{
            "v": pad,
            "g": pad
        }, {
            "v": H - pad - h,
            "g": H - pad
        }, {
            "v": (H - h) / 2,
            "g": H / 2
        }];
        for (var i = 0; i < others.length; i++) {
            var f = others[i];
            xs.push({
                "v": f.x,
                "g": f.x
            }, {
                "v": f.x + f.width - w,
                "g": f.x + f.width
            }, {
                "v": f.x + (f.width - w) / 2,
                "g": f.x + f.width / 2
            }, {
                "v": f.x + f.width + gap,
                "g": -1
            }, {
                "v": f.x - gap - w,
                "g": -1
            });
            ys.push({
                "v": f.y,
                "g": f.y
            }, {
                "v": f.y + f.height - h,
                "g": f.y + f.height
            }, {
                "v": f.y + (f.height - h) / 2,
                "g": f.y + f.height / 2
            }, {
                "v": f.y + f.height + gap,
                "g": -1
            }, {
                "v": f.y - gap - h,
                "g": -1
            });
        }
        var sx = root.nearestSnap(nx, xs);
        var sy = root.nearestSnap(ny, ys);
        return ({
            "x": sx ? sx.v : nx,
            "y": sy ? sy.v : ny,
            "gx": sx ? sx.g : -1,
            "gy": sy ? sy.g : -1
        });
    }

    // v is where the edge would land, g is the line to draw when it does
    function nearestSnap(pos, cands) {
        var best = null;
        var bd = 9;
        for (var i = 0; i < cands.length; i++) {
            var d = Math.abs(pos - cands[i].v);
            if (d < bd) {
                bd = d;
                best = cands[i];
            }
        }
        return best;
    }

    function spawn(typeId, variantId) {
        var v = root.variantAt(typeId, variantId);
        if (!v || root.full)
            return "";

        var size = root.freshSize(typeId, v);
        var k = root.sizeScale(typeId, v.id);
        var spot = root.freeSpot(size.w * k, size.h * k);
        return root.spawnAt(typeId, v.id, spot.x, spot.y, "", false);
    }

    // a card at a given spot; `landed` is a drop from the panel, already in place
    function spawnAt(typeId, variantId, x, y, screenName, landed) {
        var v = root.variantAt(typeId, variantId);
        if (!v || root.full)
            return "";

        var uid = "w" + root.nextId;
        root.nextId += 1;
        root.topZ += 1;
        if (landed === true)
            root.landingUid = uid;

        var size = root.freshSize(typeId, v);
        instances.append({
            "uid": uid,
            "wtype": typeId,
            "wvariant": v.id,
            "wx": Math.round(x),
            "wy": Math.round(y),
            "bw": size.w,
            "bh": size.h,
            "pinned": false,
            "zoom": 1,
            "zOrder": root.topZ,
            "screenName": screenName || "",
            "workspace": "",
            "optsJson": JSON.stringify(root.defaultOptions(typeId)),
            "closing": false,
            "born": true
        });
        root.edited();
        root.save();
        root.spawned(uid);
        return uid;
    }

    function openPanel(screenName) {
        var name = screenName || "";
        if (name === "") {
            var scr = Monitors.focusedScreen || root.primaryScreen();
            name = scr ? scr.name : "";
        }
        if (name === "")
            return ;

        // the panel is part of edit mode, so asking for it from anywhere starts that
        if (!Edit.active)
            Edit.enter(name);

        // the panel is where widgets are put out, so they come back with it
        Prefs.widgetsEnabled = true;
        root.menuUid = "";
        root.editUid = "";
        root.clearSelection();
        root.panelScreen = name;
    }

    function closePanel() {
        root.panelScreen = "";
        root.spotUid = "";
    }

    function togglePanel(screenName) {
        if (root.panelOpen)
            root.closePanel();
        else
            root.openPanel(screenName);
    }

    function close(uid) {
        var i = root.indexOf(uid);
        if (i < 0)
            return ;

        instances.setProperty(i, "closing", true);
        root.edited();
        purgeTimer.restart();
    }

    function purge() {
        for (var i = instances.count - 1; i >= 0; i--) {
            if (instances.get(i).closing)
                instances.remove(i);

        }
        root.touched();
        root.save();
    }

    // an unsaved layout is set aside before it is cleared away, so it can come back
    function closeAll() {
        if (root.presetId === "" && root.liveCount() > 0)
            root.lastLayout = root.snapshot(true);

        for (var i = 0; i < instances.count; i++) instances.setProperty(i, "closing", true)
        root.edited();
        purgeTimer.restart();
    }

    function closeType(typeId) {
        for (var i = 0; i < instances.count; i++) {
            if (instances.get(i).wtype === typeId)
                instances.setProperty(i, "closing", true);

        }
        root.edited();
        purgeTimer.restart();
    }

    // a press without travel still lands here, so only a real move counts as an edit
    function setPos(uid, x, y) {
        var i = root.indexOf(uid);
        if (i < 0)
            return ;

        var e = instances.get(i);
        if (e.wx === Math.round(x) && e.wy === Math.round(y))
            return ;

        instances.setProperty(i, "wx", Math.round(x));
        instances.setProperty(i, "wy", Math.round(y));
        root.edited();
        root.save();
    }

    function setPinned(uid, v) {
        var i = root.indexOf(uid);
        if (i < 0)
            return ;

        instances.setProperty(i, "pinned", v);
        root.save();
    }

    function togglePinned(uid) {
        var i = root.indexOf(uid);
        if (i >= 0)
            root.setPinned(uid, !instances.get(i).pinned);

    }

    function setVariant(uid, variantId) {
        var i = root.indexOf(uid);
        if (i < 0)
            return ;

        var e = instances.get(i);
        var v = root.variantAt(e.wtype, variantId);
        if (!v)
            return ;

        // a size you dragged survives a style swap, as long as the new style owns
        // its size too
        var keep = v.resizable === true && root.resizable(e.wtype, e.wvariant);
        var lim = root.sizeLimits(e.wtype, v.id);
        var size = root.freshSize(e.wtype, v);
        instances.setProperty(i, "wvariant", v.id);
        instances.setProperty(i, "bw", keep ? Math.max(lim.minW, Math.min(lim.maxW, e.bw)) : size.w);
        instances.setProperty(i, "bh", keep ? Math.max(lim.minH, Math.min(lim.maxH, e.bh)) : size.h);
        root.edited();
        root.save();
    }

    function cycleVariant(uid) {
        var i = root.indexOf(uid);
        if (i < 0)
            return ;

        var e = instances.get(i);
        var t = root.typeAt(e.wtype);
        if (!t)
            return ;

        for (var k = 0; k < t.variants.length; k++) {
            if (t.variants[k].id === e.wvariant) {
                root.setVariant(uid, t.variants[(k + 1) % t.variants.length].id);
                return ;
            }
        }
    }

    function setSize(uid, w, h) {
        var i = root.indexOf(uid);
        if (i < 0)
            return ;

        var e = instances.get(i);
        var lim = root.sizeLimits(e.wtype, e.wvariant);
        var nw = Math.round(Math.max(lim.minW, Math.min(lim.maxW, w)));
        var nh = Math.round(Math.max(lim.minH, Math.min(lim.maxH, h)));
        if (e.bw === nw && e.bh === nh)
            return ;

        instances.setProperty(i, "bw", nw);
        instances.setProperty(i, "bh", nh);
        root.edited();
        root.save();
    }

    function resetSize(uid) {
        var i = root.indexOf(uid);
        if (i < 0)
            return ;

        var e = instances.get(i);
        var v = root.variantAt(e.wtype, e.wvariant);
        if (v) {
            var size = root.freshSize(e.wtype, v);
            root.setSize(uid, size.w, size.h);
        }

    }

    function setScale(uid, v) {
        var i = root.indexOf(uid);
        if (i < 0)
            return ;

        instances.setProperty(i, "zoom", Math.max(0.75, Math.min(1.75, v)));
        root.edited();
        root.save();
    }

    function setScreen(uid, name) {
        var i = root.indexOf(uid);
        if (i < 0)
            return ;

        instances.setProperty(i, "screenName", name);
        root.edited();
        root.save();
    }

    // "" puts the card on every workspace again
    function setWorkspace(uid, name) {
        var i = root.indexOf(uid);
        if (i < 0 || instances.get(i).workspace === name)
            return ;

        instances.setProperty(i, "workspace", name);
        root.edited();
        root.save();
    }

    function setOption(uid, key, value) {
        var i = root.indexOf(uid);
        if (i < 0)
            return ;

        var opts = JSON.parse(instances.get(i).optsJson);
        if (opts[key] === value)
            return ;

        opts[key] = value;
        instances.setProperty(i, "optsJson", JSON.stringify(opts));
        root.save();
    }

    function setOptions(uid, changes) {
        var i = root.indexOf(uid);
        if (i < 0)
            return ;

        var opts = JSON.parse(instances.get(i).optsJson);
        var dirty = false;
        for (var k in changes) {
            if (opts[k] !== changes[k]) {
                opts[k] = changes[k];
                dirty = true;
            }
        }
        if (!dirty)
            return ;

        instances.setProperty(i, "optsJson", JSON.stringify(opts));
        root.save();
    }

    // a fresh object each time, or the var never signals
    function select(uid, on) {
        if ((root.selection[uid] === true) === on)
            return ;

        var next = Object.assign({}, root.selection);
        if (on)
            next[uid] = true;
        else
            delete next[uid];
        root.selection = next;
    }

    function clearSelection() {
        if (Object.keys(root.selection).length > 0)
            root.selection = ({});

    }

    function raise(uid) {
        var i = root.indexOf(uid);
        if (i < 0 || instances.get(i).zOrder === root.topZ)
            return ;

        root.topZ += 1;
        instances.setProperty(i, "zOrder", root.topZ);
        root.save();
    }

    function readOption(optsJson, typeId, key) {
        var d = root.defaultOptions(typeId);
        try {
            var o = JSON.parse(optsJson);
            return o[key] !== undefined ? o[key] : d[key];
        } catch (e) {
            return d[key];
        }
    }

    // anything done by hand to what is placed or where
    function edited() {
        root.presetId = "";
        root.touched();
    }

    function touched() {
        Qt.callLater(root.refreshDesktop);
    }

    function refreshDesktop() {
        var next = root.snapshot(true);
        if (JSON.stringify(next) !== JSON.stringify(root.desktopLayout))
            root.desktopLayout = next;

    }

    // the main display is wherever the shell sits, the first one otherwise
    function primaryScreen() {
        return Monitors.mainScreen;
    }

    function onPrimary(e) {
        var scr = root.primaryScreen();
        var held = root.workspaceScreen(e.workspace);
        if (held !== "")
            return scr !== null && held === scr.name;

        return e.screenName === "" || (scr !== null && e.screenName === scr.name);
    }

    // presets only ever arrange the cards every workspace shares on the primary
    // screen; the other screens' and the ones kept to one workspace are left alone
    function inLayout(e) {
        return !e.workspace && root.onPrimary(e);
    }

    function liveCount() {
        var n = 0;
        for (var i = 0; i < instances.count; i++) {
            var e = instances.get(i);
            if (!e.closing && root.inLayout(e))
                n++;

        }
        return n;
    }

    // one card in the shape widgets.json, a layout and the stash all share
    function entryOf(e) {
        return ({
            "uid": e.uid,
            "type": e.wtype,
            "variant": e.wvariant,
            "wx": e.wx,
            "wy": e.wy,
            "bw": e.bw,
            "bh": e.bh,
            "pinned": e.pinned,
            "zoom": e.zoom,
            "zOrder": e.zOrder,
            "screenName": e.screenName,
            "workspace": e.workspace,
            "opts": JSON.parse(e.optsJson)
        });
    }

    function snapshot(primaryOnly) {
        var out = [];
        for (var i = 0; i < instances.count; i++) {
            var e = instances.get(i);
            if (!e.closing && (primaryOnly !== true || root.inLayout(e)))
                out.push(root.entryOf(e));

        }
        return out;
    }

    // built-ins first, so a built-in tile never re-reads when a saved preset changes
    function presetAt(id) {
        for (var i = 0; i < root.presets.length; i++) {
            if (root.presets[i].id === id)
                return root.presets[i];

        }
        for (var j = 0; j < root.userPresets.length; j++) {
            if (root.userPresets[j].id === id)
                return root.userPresets[j];

        }
        return null;
    }

    function userPresetNamed(name) {
        var key = String(name).trim().toLowerCase();
        for (var i = 0; i < root.userPresets.length; i++) {
            if (String(root.userPresets[i].name).toLowerCase() === key)
                return root.userPresets[i];

        }
        return null;
    }

    function presetLayout(id) {
        return root.layoutOf(root.presetAt(id));
    }

    // a preset's cards placed on the primary screen. a preset remembers the screen it
    // was laid out on, and the whole arrangement scales from that one to this one
    function layoutOf(p) {
        if (!p || !Array.isArray(p.cards))
            return [];

        var scr = root.primaryScreen();
        var W = scr ? scr.width : root.canvasW;
        var H = scr ? scr.height : root.canvasH;
        var RW = p.refW || 1920;
        var RH = p.refH || 1080;
        // the interface size the preset's cards were drawn at when it was made
        var r = p.refScale || 1;
        var s = Math.max(0.6, Math.min(1.6, Math.min(W / RW, H / RH)));
        var out = [];
        // each placed card's "at" and whether it runs out to both sides, alongside out
        var pins = [];
        var stretched = [];
        for (var i = 0; i < p.cards.length; i++) {
            var c = p.cards[i];
            var v = root.variantAt(c.type, c.variant);
            if (!v)
                continue;

            var z0 = c.zoom || 1;
            var zoom = Math.round(z0 * s * 100) / 100;
            var bw = (v.resizable === true && c.w) ? c.w : v.w;
            var bh = (v.resizable === true && c.h) ? c.h : v.h;
            var kr = root.sizeScale(c.type, v.id, r);
            var refW = bw * z0 * kr;
            var refH = bh * z0 * kr;
            var at = c.at || "tl";
            var x = c.x * s;
            if (c.stretch === true)
                bw = (W - (RW - c.x - refW) * s - x) / zoom;
            else if (at.charAt(1) === "r")
                x = W - (RW - c.x - refW) * s - bw * zoom * kr;
            else if (at.charAt(1) === "c")
                x = W / 2 + (c.x + refW / 2 - RW / 2) * s - bw * zoom * kr / 2;
            var y = c.y * s;
            if (at.charAt(0) === "b")
                y = H - (RH - c.y - refH) * s - bh * zoom * kr;
            else if (at.charAt(0) === "m")
                y = H / 2 + (c.y + refH / 2 - RH / 2) * s - bh * zoom * kr / 2;
            if (v.resizable === true) {
                var lim = root.sizeLimits(c.type, v.id);
                bw = Math.max(lim.minW, Math.min(lim.maxW, bw));
                bh = Math.max(lim.minH, Math.min(lim.maxH, bh));
            }
            var entry = {
                "type": c.type,
                "variant": v.id,
                "wx": Math.round(Math.max(0, Math.min(W - bw * zoom * kr, x))),
                "wy": Math.round(Math.max(0, Math.min(H - bh * zoom * kr, y))),
                "bw": Math.round(bw),
                "bh": Math.round(bh),
                "zoom": zoom,
                "pinned": c.pinned === true,
                "screenName": "",
                "opts": c.opts || ({})
            };
            // a saved preset knows which cards it was made from
            if (c.uid !== undefined)
                entry.uid = c.uid;

            out.push(entry);
            pins.push(at);
            stretched.push(c.stretch === true);
        }
        var now = Prefs.interfaceScale;
        if (Math.abs(now - r) >= 0.001) {
            // each cluster grows or shrinks about the corner the preset pins it to
            var pos = root.rescaled(out, W, H, r, now, pins);
            var span = (e, k) => {
                return e.bw * e.zoom * root.sizeScale(e.type, e.variant, k);
            };
            var tall = (e, k) => {
                return e.bh * e.zoom * root.sizeScale(e.type, e.variant, k);
            };
            // a stretched card that starts beside a card keeps its gap to it as that card
            // grows or shrinks, and its far side where it was
            for (var a = 0; a < out.length; a++) {
                if (!stretched[a] || out[a].wx <= 0)
                    continue;

                var e = out[a];
                var next = -1;
                var gap = 49;
                for (var b = 0; b < out.length; b++) {
                    var o = out[b];
                    var g = e.wx - (o.wx + span(o, r));
                    if (!stretched[b] && !root.resizable(o.type, o.variant) && g >= 0 && g < gap && o.wy < e.wy + tall(e, r) && e.wy < o.wy + tall(o, r)) {
                        next = b;
                        gap = g;
                    }
                }
                if (next < 0)
                    continue;

                var lim2 = root.sizeLimits(e.type, e.variant);
                var nx = pos[next].x + span(out[next], now) + gap * now / r;
                e.bw = Math.round(Math.max(lim2.minW, Math.min(lim2.maxW, (e.wx + e.bw * e.zoom - nx) / e.zoom)));
                pos[a].x = Math.round(nx);
            }
            for (var j = 0; j < out.length; j++) {
                out[j].wx = pos[j].x;
                out[j].wy = pos[j].y;
            }
        }
        return out;
    }

    // for each box, the extent of the cluster it is part of: boxes within a hand's
    // width of each other, among the ones `linked` lets join up
    function clusterExtents(box, linked) {
        var group = box.map((b, i) => {
            return i;
        });
        var find = (i) => {
            while (group[i] !== i)
                i = group[i];
            return i;
        };
        var near = 48;
        for (var i = 0; i < box.length; i++) {
            for (var j = i + 1; j < box.length; j++) {
                var a = box[i];
                var b = box[j];
                if (linked(i) && linked(j) && a.x - near < b.x + b.w && b.x - near < a.x + a.w && a.y - near < b.y + b.h && b.y - near < a.y + a.h)
                    group[find(i)] = find(j);

            }
        }
        var ext = {};
        for (var k = 0; k < box.length; k++) {
            var g = find(k);
            var r = ext[g] || ({
                "x0": Infinity,
                "y0": Infinity,
                "x1": -Infinity,
                "y1": -Infinity
            });
            r.x0 = Math.min(r.x0, box[k].x);
            r.y0 = Math.min(r.y0, box[k].y);
            r.x1 = Math.max(r.x1, box[k].x + box[k].w);
            r.y1 = Math.max(r.y1, box[k].y + box[k].h);
            ext[g] = r;
        }
        return box.map((b, n) => {
            return ext[find(n)];
        });
    }

    // where cards laid out at interface size `from` sit at `to`: each cluster is scaled
    // about the edge or corner of the screen it is nearest, so a cluster in a corner
    // stays in that corner and closes up rather than drifting to the top left. a card
    // that keeps its own size stays put. cards: {type, variant, wx, wy, bw, bh, zoom}.
    // pins, when given, is each card's preset "at": a cluster then scales about the
    // corner its first pinned card names, not whichever third of the screen it is in,
    // so a tall column pinned to the top keeps its top edge
    function rescaled(cards, W, H, from, to, pins) {
        var f = to / from;
        var box = cards.map((c) => {
            var k = root.sizeScale(c.type, c.variant, from);
            return ({
                "x": c.wx,
                "y": c.wy,
                "w": c.bw * (c.zoom || 1) * k,
                "h": c.bh * (c.zoom || 1) * k,
                "fixed": !root.resizable(c.type, c.variant)
            });
        });
        var ext = root.clusterExtents(box, (i) => {
            return box[i].fixed;
        });
        return box.map((b, i) => {
            if (!b.fixed)
                return ({
                "x": b.x,
                "y": b.y
            });

            var e = ext[i];
            var cx = (e.x0 + e.x1) / 2;
            var cy = (e.y0 + e.y1) / 2;
            var ax = cx < W / 3 ? e.x0 : (cx > W * 2 / 3 ? e.x1 : cx);
            var ay = cy < H / 3 ? e.y0 : (cy > H * 2 / 3 ? e.y1 : cy);
            var pin = "";
            for (var j = 0; pins && pin === "" && j < box.length; j++) {
                if (ext[j] === e && box[j].fixed && pins[j])
                    pin = pins[j];

            }
            if (pin !== "") {
                ax = pin.charAt(1) === "l" ? e.x0 : (pin.charAt(1) === "r" ? e.x1 : cx);
                ay = pin.charAt(0) === "t" ? e.y0 : (pin.charAt(0) === "b" ? e.y1 : cy);
            }
            return ({
                "x": Math.round(Math.max(0, Math.min(W - b.w * f, ax + (b.x - ax) * f))),
                "y": Math.round(Math.max(0, Math.min(H - b.h * f, ay + (b.y - ay) * f)))
            });
        });
    }

    function screenNamed(name) {
        if (name === "")
            return root.primaryScreen();

        for (var i = 0; i < Quickshell.screens.length; i++) {
            if (Quickshell.screens[i].name === name)
                return Quickshell.screens[i];

        }
        return null;
    }

    // stored positions belong to the interface size they were laid out at. when that
    // changes, every screen's clusters are regrouped once and the new size written
    // down. waits for Prefs, whose defaults would otherwise pass for the user's size
    function fitToScale() {
        if (!root.loaded || !Prefs.loaded)
            return ;

        var from = root.laidScale;
        var to = Prefs.interfaceScale;
        if (Math.abs(to - from) < 0.001)
            return ;

        root.laidScale = to;
        var screens = {};
        for (var i = 0; i < instances.count; i++) {
            var e = instances.get(i);
            var scr = e.closing ? null : root.screenNamed(e.screenName);
            // a card on a screen that is not connected keeps its place
            if (scr === null)
                continue;

            if (!screens[scr.name])
                screens[scr.name] = {
                "scr": scr,
                "at": [],
                "cards": []
            };

            screens[scr.name].at.push(i);
            screens[scr.name].cards.push({
                "type": e.wtype,
                "variant": e.wvariant,
                "wx": e.wx,
                "wy": e.wy,
                "bw": e.bw,
                "bh": e.bh,
                "zoom": e.zoom
            });
        }
        for (var name in screens) {
            var g = screens[name];
            var pos = root.rescaled(g.cards, g.scr.width, g.scr.height, from, to);
            for (var n = 0; n < g.at.length; n++) {
                instances.setProperty(g.at[n], "wx", pos[n].x);
                instances.setProperty(g.at[n], "wy", pos[n].y);
            }
        }
        // the layout a preset replaced comes back at the size everything else is
        var main = root.primaryScreen();
        if (main && root.lastLayout.length > 0) {
            var back = root.rescaled(root.lastLayout, main.width, main.height, from, to);
            root.lastLayout = root.lastLayout.map((c, m) => {
                return Object.assign({}, c, {
                    "wx": back[m].x,
                    "wy": back[m].y
                });
            });
        }
        root.touched();
        root.save();
    }

    // the desktop written down as a preset: each cluster pinned to the edge it sits
    // nearest, so the arrangement still hugs its corners on a screen of another size
    function presetFromDesktop(id, name) {
        var scr = root.primaryScreen();
        var W = scr ? scr.width : root.canvasW;
        var H = scr ? scr.height : root.canvasH;
        var cards = root.snapshot(true);
        var box = cards.map((c) => {
            var w = c.bw * c.zoom * root.sizeScale(c.type, c.variant);
            var h = c.bh * c.zoom * root.sizeScale(c.type, c.variant);
            return ({
                "x": Math.max(0, Math.min(W - w, c.wx)),
                "y": Math.max(0, Math.min(H - h, c.wy)),
                "w": w,
                "h": h
            });
        });
        // a resizable card run out to a screen edge keeps both of its sides pinned
        var stretch = cards.map((c, i) => {
            return root.resizable(c.type, c.variant) && box[i].w >= W / 2 && (box[i].x <= 4 || box[i].x + box[i].w >= W - 4);
        });
        // cards within a hand's width of each other move as one
        var ext = root.clusterExtents(box, (i) => {
            return !stretch[i];
        });
        var out = [];
        for (var n = 0; n < cards.length; n++) {
            var c = cards[n];
            var e = ext[n];
            var cx = (e.x0 + e.x1) / 2;
            var cy = (e.y0 + e.y1) / 2;
            out.push({
                "uid": c.uid,
                "type": c.type,
                "variant": c.variant,
                "at": (cy < H / 3 ? "t" : (cy > H * 2 / 3 ? "b" : "m")) + (cx < W / 3 ? "l" : (cx > W * 2 / 3 ? "r" : "c")),
                "x": Math.round(box[n].x),
                "y": Math.round(box[n].y),
                "w": c.bw,
                "h": c.bh,
                "zoom": c.zoom,
                "stretch": stretch[n],
                "pinned": c.pinned === true,
                "opts": c.opts
            });
        }
        return ({
            "id": id,
            "name": name,
            "refW": W,
            "refH": H,
            "refScale": Prefs.interfaceScale,
            "saved": Date.now(),
            "cards": out
        });
    }

    // keeps the primary screen as a preset of your own; a name already in use is
    // updated where it stands rather than doubled
    function savePreset(name) {
        var clean = String(name).trim().substring(0, 32);
        if (clean === "" || root.liveCount() === 0)
            return "";

        var old = root.userPresetNamed(clean);
        var id = old !== null ? old.id : "user-" + Date.now().toString(36);
        var p = root.presetFromDesktop(id, old !== null ? old.name : clean);
        var list = root.userPresets.slice();
        var at = -1;
        for (var i = 0; i < list.length; i++) {
            if (list[i].id === id)
                at = i;

        }
        if (at >= 0)
            list[at] = p;
        else
            list.unshift(p);
        root.userPresets = list;
        root.presetId = id;
        root.save();
        return id;
    }

    // the widgets on the desktop stay where they are; only the preset goes
    function deletePreset(id) {
        var list = root.userPresets.filter((q) => {
            return q.id !== id;
        });
        if (list.length === root.userPresets.length)
            return false;

        root.userPresets = list;
        if (root.presetId === id)
            root.presetId = "";

        root.save();
        return true;
    }

    // the options nobody picks from a menu: the text of a note, the items of a list
    function isContentKey(typeId, key) {
        var t = root.typeAt(typeId);
        if (!t)
            return false;

        for (var i = 0; i < t.options.length; i++) {
            if (t.options[i].key === key)
                return t.options[i].type === "hidden";

        }
        return false;
    }

    function holdsContent(typeId, opts) {
        var d = root.defaultOptions(typeId);
        for (var k in opts) {
            if (root.isContentKey(typeId, k) && opts[k] !== undefined && opts[k] !== d[k])
                return true;

        }
        return false;
    }

    // incoming options win, except anything you wrote, which stays with its card
    function mergeOpts(typeId, current, incoming) {
        var d = root.defaultOptions(typeId);
        var out = {};
        for (var k in d) out[k] = d[k]
        for (var k1 in current) out[k1] = current[k1]
        for (var k2 in incoming) {
            if (root.isContentKey(typeId, k2) && out[k2] !== undefined && out[k2] !== d[k2])
                continue;

            out[k2] = incoming[k2];
        }
        return out;
    }

    // moves what is already out onto a new layout instead of rebuilding it, so a card
    // that stays slides to its new spot and keeps whatever you wrote in it
    function arrange(plan) {
        root.menuUid = "";
        root.editUid = "";
        root.clearSelection();
        var live = [];
        for (var i = 0; i < instances.count; i++) {
            var r = instances.get(i);
            if (!r.closing && root.inLayout(r))
                live.push({
                "uid": r.uid,
                "wtype": r.wtype,
                "wvariant": r.wvariant,
                "wx": r.wx,
                "wy": r.wy
            });

        }
        // reading order, so the upper of two alike cards takes the upper slot
        live.sort((a, b) => {
            return a.wy !== b.wy ? a.wy - b.wy : a.wx - b.wx;
        });
        var stash = root.stash.slice();
        var taken = {};
        var pick = plan.map(() => {
            return null;
        });
        var fromLive = (e, test) => {
            for (var j = 0; j < live.length; j++) {
                if (!taken[live[j].uid] && test(e, live[j])) {
                    taken[live[j].uid] = true;
                    return ({
                        "live": true,
                        "uid": live[j].uid
                    });
                }
            }
            return null;
        };
        var fromStash = (e, test) => {
            for (var j = 0; j < stash.length; j++) {
                if (test(e, stash[j]))
                    return ({
                    "live": false,
                    "entry": stash.splice(j, 1)[0]
                });

            }
            return null;
        };
        // the same card, then one parked earlier, then the same look, then the same kind
        var passes = [(e) => {
            return fromLive(e, (a, m) => {
                return a.uid !== undefined && a.uid === m.uid;
            });
        }, (e) => {
            return fromStash(e, (a, s) => {
                return a.uid !== undefined && a.uid === s.uid;
            });
        }, (e) => {
            return fromLive(e, (a, m) => {
                return a.type === m.wtype && a.variant === m.wvariant;
            });
        }, (e) => {
            return fromLive(e, (a, m) => {
                return a.type === m.wtype;
            });
        }, (e) => {
            return fromStash(e, (a, s) => {
                return a.type === s.type;
            });
        }];
        for (var q = 0; q < passes.length; q++) {
            for (var p = 0; p < plan.length; p++) {
                if (pick[p] === null)
                    pick[p] = passes[q](plan[p]);

            }
        }
        for (var n = 0; n < plan.length; n++) {
            var e = plan[n];
            var v = root.variantAt(e.type, e.variant);
            if (!v)
                continue;

            var got = pick[n];
            var place = {
                "wvariant": v.id,
                "wx": e.wx,
                "wy": e.wy,
                "bw": v.resizable === true ? e.bw : v.w,
                "bh": v.resizable === true ? e.bh : v.h,
                "pinned": e.pinned === true,
                "zoom": e.zoom || 1,
                "zOrder": ++root.topZ,
                "screenName": e.screenName || "",
                "workspace": e.workspace || ""
            };
            if (got !== null && got.live) {
                var k = root.indexOf(got.uid);
                place.optsJson = JSON.stringify(root.mergeOpts(e.type, JSON.parse(instances.get(k).optsJson), e.opts || {}));
                instances.set(k, place);
                continue;
            }
            var base = got !== null ? got.entry : null;
            var uid = base !== null ? base.uid : (e.uid !== undefined ? e.uid : "w" + root.nextId++);
            place.optsJson = JSON.stringify(root.mergeOpts(e.type, base !== null ? (base.opts || {}) : {}, e.opts || {}));
            place.closing = false;
            place.born = true;
            // a card still fading out from a moment ago turns round instead of doubling up
            var fading = root.indexOf(uid);
            taken[uid] = true;
            if (fading >= 0) {
                instances.set(fading, place);
            } else {
                place.uid = uid;
                place.wtype = e.type;
                instances.append(place);
            }
        }
        for (var g = 0; g < live.length; g++) {
            if (taken[live[g].uid])
                continue;

            var at = root.indexOf(live[g].uid);
            var gone = instances.get(at);
            if (root.holdsContent(gone.wtype, JSON.parse(gone.optsJson)))
                stash.push(root.entryOf(gone));

            instances.setProperty(at, "closing", true);
        }
        root.stash = stash.slice(-12);
        purgeTimer.restart();
        root.touched();
        root.save();
    }

    function applyPreset(id) {
        var plan = root.presetLayout(id);
        if (plan.length === 0)
            return false;

        // an arrangement nobody saved is set aside first, so a preset never costs you one
        if (root.presetId === "" && root.liveCount() > 0)
            root.lastLayout = root.snapshot(true);

        root.arrange(plan);
        root.presetId = id;
        return true;
    }

    function restoreLast() {
        if (!root.canRestore)
            return false;

        root.arrange(root.lastLayout);
        root.presetId = "";
        return true;
    }

    // widgets used to live on a layer the bar had already pushed down, so every
    // coordinate in an older file is short by the strip it reserved. the shift is
    // read off Prefs, so this has to wait for it: before that the answer would be
    // whatever the JsonAdapter defaults say rather than what the bar is doing
    function liftOntoFullBoard() {
        if (!root.needsLift || !Prefs.loaded)
            return ;

        root.needsLift = false;
        var dy = root.spawnTop;
        if (dy > 0) {
            for (var i = 0; i < instances.count; i++) instances.setProperty(i, "wy", instances.get(i).wy + dy)
        }
        root.touched();
        root.save();
    }

    function save() {
        saveDebounce.restart();
    }

    function serialise() {
        return JSON.stringify({
            "nextId": root.nextId,
            "boardFull": true,
            "laidScale": root.laidScale,
            "preset": root.presetId,
            "saved": root.userPresets,
            "last": root.lastLayout,
            "stash": root.stash,
            "instances": root.snapshot(false)
        }, null, 2);
    }

    function restore(raw) {
        var data = null;
        try {
            data = JSON.parse(raw);
        } catch (e) {
            data = null;
        }
        instances.clear();
        root.laidScale = (data && typeof data.laidScale === "number") ? data.laidScale : 1;
        if (!data || !data.instances) {
            root.loaded = true;
            return ;
        }
        for (var i = 0; i < data.instances.length; i++) {
            var e = data.instances[i];
            var v = root.variantAt(e.type, e.variant);
            if (!v)
                continue;

            var opts = root.defaultOptions(e.type);
            for (var k in (e.opts || {})) opts[k] = e.opts[k]
            root.topZ = Math.max(root.topZ, e.zOrder || 1);
            instances.append({
                "uid": e.uid,
                "wtype": e.type,
                "wvariant": v.id,
                "wx": typeof e.wx === "number" ? e.wx : 40,
                "wy": typeof e.wy === "number" ? e.wy : 40,
                "bw": (v.resizable === true && e.bw) ? e.bw : v.w,
                "bh": (v.resizable === true && e.bh) ? e.bh : v.h,
                "pinned": e.pinned === true,
                "zoom": e.zoom || 1,
                "zOrder": e.zOrder || 1,
                "screenName": e.screenName || "",
                "workspace": typeof e.workspace === "string" ? e.workspace : "",
                "optsJson": JSON.stringify(opts),
                "closing": false,
                "born": false
            });
        }
        root.nextId = Math.max(data.nextId || 1, instances.count + 1);
        root.userPresets = Array.isArray(data.saved) ? data.saved.filter((p) => {
            return p && typeof p.id === "string" && typeof p.name === "string" && Array.isArray(p.cards);
        }) : [];
        root.presetId = (typeof data.preset === "string" && root.presetAt(data.preset) !== null) ? data.preset : "";
        root.lastLayout = Array.isArray(data.last) ? data.last : [];
        root.stash = Array.isArray(data.stash) ? data.stash : [];
        root.needsLift = data.boardFull !== true;
        root.loaded = true;
        root.refreshDesktop();
        root.liftOntoFullBoard();
        root.fitToScale();
    }

    Connections {
        function onLoadedChanged() {
            root.liftOntoFullBoard();
            root.fitToScale();
        }

        function onInterfaceScaleChanged() {
            root.fitToScale();
        }

        target: Prefs
    }

    // and it goes when edit mode ends
    Connections {
        function onActiveChanged() {
            if (!Edit.active)
                root.closePanel();

        }

        target: Edit
    }

    ListModel {
        id: instances
    }

    // long enough that the card has finished fading out before it is destroyed,
    // at whatever animation speed the user has chosen
    Timer {
        id: purgeTimer

        interval: Math.max(60, Math.round(340 * Theme.motionScale))
        onTriggered: root.purge()
    }

    Timer {
        id: saveDebounce

        interval: 220
        onTriggered: {
            if (root.loaded)
                stateFile.setText(root.serialise());

        }
    }

    FileView {
        id: stateFile

        path: root.home + "/.config/quickshell/lucidwidgets/widgets.json"
        blockLoading: true
        printErrors: false
        onLoaded: {
            if (!root.loaded)
                root.restore(text());

        }
        onLoadFailed: root.loaded = true
    }

}
