pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "I18nCore.js" as Core

// what every label goes through. the catalogues are i18n/<code>.json keyed by
// the English text, and English itself has none: it is the text in the code.
// tr() reads `strings`, so any binding that calls it is redone when the
// language changes or the file is edited, with no restart
Singleton {
    id: root

    readonly property string envCode: Core.envLocale(Quickshell.env("LC_ALL") || "", Quickshell.env("LC_MESSAGES") || "", Quickshell.env("LANG") || "")
    readonly property string pref: Prefs.language || "auto"
    // [{ code, name, locale }] read from the catalogues' _meta, English first
    property var catalogues: []
    readonly property var available: root.catalogues.map(c => {
        return c.code;
    })
    readonly property string language: Core.resolve(root.pref, root.envCode, root.available)
    readonly property var languages: [
        {
            "code": "en",
            "name": "English"
        }
    ].concat(root.catalogues.map(c => {
        return {
            "code": c.code,
            "name": c.name
        };
    }))
    readonly property string autoName: root.nameOf(Core.resolve("auto", root.envCode, root.available))
    property var strings: ({})
    property var meta: ({})
    // the environment's own region when it speaks the same language (es_MX for
    // es, picked or automatic), else the catalogue's; dates and numbers follow it
    readonly property var locale: Qt.locale(root.envCode !== "" && root.envCode.replace(/-/g, "_").split("_")[0] === root.language.replace(/-/g, "_").split("_")[0] ? root.envCode : (root.language === "en" ? "en_US" : (root.meta.locale || root.language)))

    function tr(text, ...args) {
        return Core.tr(root.strings, text, args);
    }

    function trc(ctx, text, ...args) {
        return Core.trc(root.strings, ctx, text, args);
    }

    function trn(singular, plural, n, ...args) {
        return Core.trn(root.strings, singular, plural, n, args);
    }

    function nameOf(code) {
        var l = root.languages.find(x => {
            return x.code === code;
        });
        return l ? l.name : code;
    }

    function pathOf(code) {
        const c = root.catalogues.find(x => {
            return x.code === code;
        });
        return c ? c.path : "";
    }

    onLanguageChanged: {
        // A pending or invalid next file must not keep the previous language.
        root.strings = {};
        root.meta = {};
    }

    // languages the user added; a file here wins over a shipped one of the same code
    readonly property string userDir: Quickshell.env("HOME") + "/.config/lucid/i18n"
    // what the last import or export said, for the Language page
    property string report: ""
    property bool reportBad: false

    function rescan() {
        scan.running = false;
        scan.running = true;
    }

    // copy a translation file in after checking it is one; code is its file name
    function importFile(path) {
        run.command = ["python3", Quickshell.shellPath("i18n/catalog.py"), "import", path, root.userDir];
        run.running = true;
    }

    // write a catalogue to the home folder: a language as it is, or "template", every text empty
    function exportCatalogue(code) {
        run.command = ["python3", Quickshell.shellPath("i18n/catalog.py"), "export", Quickshell.shellPath("i18n"), root.userDir, code, Quickshell.env("HOME")];
        run.running = true;
    }

    Process {
        id: scan

        running: true
        command: ["python3", Quickshell.shellPath("i18n/catalog.py"), "scan", Quickshell.shellPath("i18n"), root.userDir]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.catalogues = JSON.parse(this.text);
                } catch (e) {
                    console.warn("i18n: could not list the catalogues: " + e);
                }
            }
        }
    }

    Process {
        id: run

        stdout: StdioCollector {
            onStreamFinished: {
                const errors = {
                    "invalid": I18n.tr("Invalid translation file."),
                    "name": I18n.tr("The translation needs a language name."),
                    "code": I18n.tr("Use a language code such as tr or de_DE as the file name."),
                    "placeholders": I18n.tr("Translation placeholders do not match the English source."),
                    "io": I18n.tr("Could not read or write the translation file.")
                };
                try {
                    const reply = JSON.parse(this.text);
                    root.reportBad = reply.ok !== true;
                    root.report = root.reportBad ? (errors[reply.error] || errors.invalid) : reply.value;
                } catch (e) {
                    root.reportBad = true;
                    root.report = errors.invalid;
                }
                root.rescan();
            }
        }
    }

    FileView {
        path: root.pathOf(root.language)
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                var d = JSON.parse(text());
                if (!d || Array.isArray(d) || typeof d._meta !== "object" || !d._meta || Array.isArray(d._meta)
                    || typeof d._meta.name !== "string" || (d._meta.locale !== undefined && typeof d._meta.locale !== "string"))
                    throw new Error("Invalid translation metadata");
                root.meta = d._meta || {};
                delete d._meta;
                root.strings = d;
            } catch (e) {
                // a half-written or broken file keeps what was there
                console.warn("i18n: " + path + ": " + e);
            }
        }
    }
}
