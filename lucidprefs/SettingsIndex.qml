import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "../I18nCore.js" as Core

// what Settings search looks through: every page's rows, read out of the page
// files themselves so a row added to a page is found without anyone listing it.
// only rows whose title is a plain string are kept; the ones built from live
// state (a network's name, a device's battery) are not settings to look for
Item {
    id: index

    // Settings' own page list, and the file each page loads
    property var pages: []
    property var fileOf: (key) => {
        return "";
    }
    property bool wanted: false
    // words people search for that a page never uses itself
    property var keywords: ({
        "users": "password avatar picture login sign in",
        "general": "accent animation motion jelly wobble wobbly bounce bouncy springy elastic squish rounding corners size scale zoom smaller bigger larger compact density desktop icons files folders trash recycle bin drives osd pop-up popup caps lock num lock on-screen display",
        "glass": "blur transparency transparent opacity translucent frosted",
        "theme": "palette wallpaper background dark light matugen",
        "environment": "gtk qt cursor pointer mouse arrow tilt tilting lean shake find legacy icon theme font",
        "bar": "panel status tray top bottom position edge style mode island islands notch notches full flush",
        "dock": "taskbar pinned style mode island islands notch notches split flush",
        "launcher": "app menu start",
        "widgets": "desktop cards",
        "workspaces": "scratchpad special",
        "language": "idioma translation translate locale español spanish json import export",
        "startup": "autostart login boot launch run open env variable variables environment export",
        "keybinds": "shortcuts hotkeys keys keyboard desktop icons copy cut paste undo rename delete",
        "capture": "print screen snip snipping grab lucidshot ocr qr code colour color picker eyedropper hex record recording video gif pin markup annotate draw arrow redact",
        "displays": "monitor monitors screen resolution refresh scale hdmi",
        "sound": "audio volume speakers headphones microphone system sounds chime beep usb charger camera",
        "network": "internet ethernet wired wireless",
        "bluetooth": "pair headphones airpods",
        "kdeconnect": "kde connect android",
        "notifications": "dnd popups toast usb camera",
        "idle": "lock suspend screen off timeout hypridle aod always on ambient standby burn-in",
        "datetime": "clock timezone time zone units metric imperial celsius fahrenheit mph km/h calendar calendars ical ics webcal subscribe google outlook icloud events",
        "storage": "disk space full free clean cleanup cache trash duplicates large files drive ssd health smart trim mount usb",
        "about": "version update",
        "systeminfo": "system about device hardware software os operating kernel architecture cpu processor gpu graphics memory ram storage disk packages uptime host hostname session desktop compositor quickshell"
    })
    // { key, card, title, description }, in page order
    property var rows: []

    // read the pages the first time someone searches, not on every open
    function ensure() {
        index.wanted = true;
    }

    function collect() {
        var out = [];
        for (var i = 0; i < files.count; i++) {
            var f = files.objectAt(i);
            if (!f || !f.ready)
                return ;

            out = out.concat(index.parse(f.key, f.text()));
        }
        index.rows = out;
    }

    // a quoted string and nothing else, as JSON reads it; anything else is live
    // a plain string, or the English inside I18n.tr("…") with nothing handed to
    // it: a title filled in from live state is not a setting to look for
    function literal(v) {
        var t = /^I18n\.tr\(("(?:[^"\\]|\\.)*")\)$/.exec(v);
        if (t)
            v = t[1];

        if (v.charAt(0) !== "\"" || v.charAt(v.length - 1) !== "\"")
            return null;

        try {
            var s = JSON.parse(v);
            return typeof s === "string" ? s : null;
        } catch (e) {
            return null;
        }
    }

    // the files are qmlformat's: a row's own properties sit one step in from its
    // opening line, and its closing brace lines up with it
    function parse(key, text) {
        var lines = text.split("\n");
        var cards = [];
        var out = [];
        for (var i = 0; i < lines.length; i++) {
            var m = /^( *)Setting(Card|Row) \{$/.exec(lines[i]);
            if (!m)
                continue;

            var pad = m[1];
            var inner = pad + "    ";
            var props = {
            };
            var end = i + 1;
            for (; end < lines.length; end++) {
                if (lines[end] === pad + "}")
                    break;

                if (lines[end].indexOf(inner) !== 0 || lines[end].charAt(inner.length) === " ")
                    continue;

                var p = /^(title|description): (.*)$/.exec(lines[end].substring(inner.length));
                if (p && props[p[1]] === undefined)
                    props[p[1]] = index.literal(p[2]);

            }
            if (m[2] === "Card") {
                cards.push({
                    "from": i,
                    "to": end,
                    "title": props.title || ""
                });
                continue;
            }
            if (!props.title)
                continue;

            var card = "";
            for (var c = cards.length - 1; c >= 0; c--) {
                if (cards[c].from < i && cards[c].to > i) {
                    card = cards[c].title;
                    break;
                }
            }
            out.push({
                "key": key,
                "card": card,
                "title": props.title,
                "description": props.description || ""
            });
        }
        return out;
    }

    // lower case; "wi-fi" and "wifi" read the same, and so do "colour" and "color"
    function norm(s) {
        return Core.searchKey(s).replace(/[-_.·'’]/g, "").replace(/colour/g, "color").replace(/behaviour/g, "behavior").replace(/favourite/g, "favorite").replace(/centre/g, "center").replace(/grey/g, "gray");
    }

    // how well one field answers one word: a word that starts there beats one
    // buried inside, and a single letter only counts at the start of a word
    function hit(field, word) {
        var f = index.norm(field);
        var at = f.indexOf(word);
        // Turkish suffixes soften k to ğ/g: ışık -> ışığı, renk -> rengi.
        if (at === -1 && I18n.language.indexOf("tr") === 0 && word.endsWith("k")) {
            var softened = word.slice(0, -1) + "g";
            var candidate = f.indexOf(softened);
            if (candidate >= 0 && /[aeiou]/.test(f.charAt(candidate + softened.length)))
                at = candidate;
        }
        if (at === -1)
            return 0;

        if (at === 0 || /[\s(/]/.test(f.charAt(at - 1)))
            return 2;

        return word.length > 1 ? 1 : 0;
    }

    // every word has to land somewhere, and at least one of them on a field
    // that is the entry's own (`own` fields come first); the title counts most
    function score(fields, words, own) {
        var total = 0;
        var mine = false;
        for (var w = 0; w < words.length; w++) {
            var best = 0;
            for (var f = 0; f < fields.length; f++) {
                var h = index.hit(fields[f].text, words[w]);
                if (h > 0 && fields[f].weight * (h === 2 ? 1 : 0.7) > best) {
                    best = fields[f].weight * (h === 2 ? 1 : 0.7);
                    mine = mine || f < own;
                }
            }
            if (best === 0)
                return 0;

            total += best;
        }
        return mine ? total : 0;
    }

    // one flat list for the results page: each page with a hit, then its rows
    function find(query) {
        var words = index.norm(query).split(/\s+/).filter((w) => {
            return w !== "";
        });
        if (words.length === 0)
            return [];

        var whole = index.norm(query.trim());
        var groups = [];
        var byKey = {
        };
        for (var i = 0; i < index.pages.length; i++) {
            var pg = index.pages[i];
            if (pg.key === "search")
                continue;

            // naming the page outranks naming a row on it
            var s = index.score([{
                "text": pg.title + " " + pg.label,
                "weight": 200
            }, {
                "text": index.keywords[pg.key] || "",
                "weight": 60
            }, {
                "text": pg.blurb,
                "weight": 20
            }], words, 3);
            var g = {
                "key": pg.key,
                "title": pg.title,
                "order": i,
                "score": s,
                "best": s,
                "rows": []
            };
            groups.push(g);
            byKey[pg.key] = g;
        }
        var rows = index.rows;
        for (var r = 0; r < rows.length; r++) {
            var row = rows[r];
            var grp = byKey[row.key];
            if (!grp)
                continue;

            // the rows are indexed in English and shown in the shell's language;
            // a word from either finds them
            var title = I18n.tr(row.title); // i18n-dynamic
            var card = row.card !== "" ? I18n.tr(row.card) : ""; // i18n-dynamic
            var desc = row.description !== "" ? I18n.tr(row.description) : ""; // i18n-dynamic
            // the page's name helps a row that matched on its own, but does not
            // list every row of a page that is already a result by itself
            var rs = index.score([{
                "text": index.both(title, row.title),
                "weight": 100
            }, {
                "text": index.both(card, row.card),
                "weight": 40
            }, {
                "text": index.both(desc, row.description),
                "weight": 20
            }, {
                "text": grp.title,
                "weight": 30
            }], words, 3);
            if (rs === 0)
                continue;

            if (index.norm(title).indexOf(whole) === 0 || index.norm(row.title).indexOf(whole) === 0)
                rs += 50;

            // Settings finds the row on its page by these, as the page shows them
            grp.rows.push({
                "kind": "row",
                "key": row.key,
                "card": card,
                "cardLabel": index.pretty(card),
                "title": title,
                "description": desc,
                "score": rs,
                "order": r
            });
            grp.best = Math.max(grp.best, rs);
        }
        groups = groups.filter((g) => {
            return g.score > 0 || g.rows.length > 0;
        });
        groups.sort((a, b) => {
            return b.best - a.best || a.order - b.order;
        });
        var out = [];
        for (var k = 0; k < groups.length && out.length < 80; k++) {
            var gr = groups[k];
            out.push({
                "kind": "page",
                "key": gr.key,
                "title": gr.title,
                // named by the search, not only brushed by its blurb
                "matched": gr.score >= 60
            });
            gr.rows.sort((a, b) => {
                return b.score - a.score || a.order - b.order;
            });
            out = out.concat(gr.rows.slice(0, 12));
        }
        return out;
    }

    function both(shown, english) {
        return shown === english ? shown : shown + " " + english;
    }

    // a card's title the way SettingCard prints it
    function pretty(title) {
        if (title === "" || title !== Core.upper(title, I18n.language))
            return title;

        var keep = {
            "VPN": "VPN",
            "WI-FI": "Wi-Fi",
            "KDE": "KDE",
            "DNS": "DNS",
            "IP": "IP",
            "IPV4": "IPv4",
            "IPV6": "IPv6",
            "MAC": "MAC",
            "OSD": "OSD"
        };
        return title.split(" ").map((w, i) => {
            if (keep[w] !== undefined)
                return keep[w];

            var lower = Core.lower(w, I18n.language);
            return i === 0 ? Core.upper(lower.charAt(0), I18n.language) + lower.slice(1) : lower;
        }).join(" ");
    }

    Instantiator {
        id: files

        model: index.wanted ? index.pages.filter((p) => {
            return p.key !== "search" && index.fileOf(p.key) !== "";
        }) : []

        delegate: FileView {
            required property var modelData
            readonly property string key: modelData.key
            property bool ready: false

            path: Quickshell.shellPath("lucidprefs/" + index.fileOf(modelData.key))
            onLoaded: {
                ready = true;
                index.collect();
            }
            onLoadFailed: {
                ready = true;
                index.collect();
            }
        }

    }

}
