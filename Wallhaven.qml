pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// wallhaven search for the launcher's Wallhaven tab: results come back as a
// normalised list the picker reads like the local wallpaper rows. thumbs stay
// remote; choosing one downloads the full picture into the wallpaper folder,
// where the usual scanner picks it up like any other file
Singleton {
    id: root

    property string query: ""
    property bool loading: false
    property bool appending: false
    property bool downloading: false
    property int page: 1
    property int totalPages: 0
    property string lastError: ""
    // wallhaven's random sort needs one seed for the whole result set
    property string seed: ""
    property var results: []

    signal fetched()
    signal fetchError(string message)
    // fires before a fresh result set replaces the rows, so the picker can
    // seat its index first: delegates laid out around a stale index stay
    // stacked however the index is corrected afterwards
    signal resultsReset()
    // the full picture is in the wallpaper folder now; path is local
    signal wallpaperDownloaded(string path)
    signal downloadFailed(string message)

    // the list the picker reads; roles match the local wallpaper rows. the
    // alias is what the dock and the picker see - an inner id stays private
    ListModel {
        id: resultsList
    }

    property alias resultsModel: resultsList

    readonly property string apiKey: Prefs.wallhavenApiKey
    property bool hasSearched: false

    function fetch(q) {
        // the setting gates the feature: a direct >wallhaven prefix while it
        // is off must not hit the network
        if (!Prefs.wallhavenWallpapers)
            return ;

        var text = q === undefined ? root.query : String(q);
        // the same ask again is not a new search
        if (text === root.query && root.results.length > 0 && !root.loading)
            return ;

        // one request at a time: a newer ask queues behind the one in flight,
        // so a reply can never land in a model built for another query
        if (root.loading) {
            root.queuedQuery = text;
            return ;
        }

        root.query = text;
        root.hasSearched = true;
        _resetForNewSearch();
        // the old cards stay up until the new ones land: _merge swaps the
        // model in one turn, so the strip never empties and re-creates 24
        // delegates in the open
        _doFetch();
    }

    function _resetForNewSearch() {
        root.page = 1;
        root.seed = "";
        root.appending = false;
        root.lastError = "";
        root.results = [];
        root.resultsGen += 1;
        thumbQueue = [];
    }

    function nextPage() {
        if (!Prefs.wallhavenWallpapers || root.loading || root.results.length === 0)
            return ;

        if (root.totalPages > 0 && root.page >= root.totalPages)
            return ;

        root.appending = true;
        root.page += 1;
        _doFetch();
    }

    // a key edit re-runs the search the picker actually made
    function _refetch() {
        if (!root.hasSearched)
            return ;

        // same one-at-a-time rule as fetch: the re-run waits out the request
        // in flight rather than overwriting its command mid-air
        if (root.loading) {
            root.queuedRefetch = true;
            return ;
        }

        root._resetForNewSearch();
        _doFetch();
    }

    function _doFetch() {
        root.loading = true;
        var res = "1920x1080";
        var apikey = root.apiKey !== "" ? "&apikey=" + encodeURIComponent(root.apiKey) : "";
        var q = root.query !== "" ? "&q=" + encodeURIComponent(root.query) : "";
        var seedParam = root.seed !== "" ? "&seed=" + encodeURIComponent(root.seed) : "";
        var url = "https://wallhaven.cc/api/v1/search?sorting=random&purity=100&categories=100&ratios=16x9&atleast=" + res + "&page=" + root.page + seedParam + q + apikey;

        root.fetchGen += 1;
        root.procGen = root.fetchGen;
        fetchProc.command = ["curl", "-sfL", "--max-time", "20", url];
        fetchProc.running = true;
    }

    function _parse(jsonStr) {
        try {
            var data = JSON.parse(jsonStr);
            if (data.meta && data.meta.seed && root.seed === "")
                root.seed = data.meta.seed;

            root.totalPages = data.meta && data.meta.last_page ? data.meta.last_page : 0;
            var list = data.data || [];
            var newItems = [];
            for (var i = 0; i < list.length; i++) {
                var item = list[i];
                newItems.push({
                    "id": String(item.id),
                    "thumb": item.thumbs && item.thumbs.large ? item.thumbs.large : "",
                    "full": item.path || "",
                    "width": item.dimension_x || 0,
                    "height": item.dimension_y || 0
                });
            }
            _merge(newItems);
        } catch (e) {
            root.loading = false;
            root.lastError = I18n.tr("Could not read the reply: %1", String(e));
            root.fetchError(root.lastError);
        }
    }

    function _merge(newItems) {
        root.results = root.appending ? root.results.concat(newItems) : newItems;
        // a fresh set replaces the rows in the same turn they arrive, so the
        // picker swaps once instead of emptying while the request is out
        if (!root.appending) {
            root.resultsReset();
            resultsModel.clear();
        }

        var base = resultsModel.count;
        for (var i = 0; i < newItems.length; i++) {
            var it = newItems[i];
            resultsModel.append({
                "id": it.id,
                "path": it.full,
                "name": "wallhaven " + it.id,
                "thumb": "",
                "temp": false,
                "remote": true,
                "imgWidth": it.width,
                "imgHeight": it.height
            });
            if (it.thumb !== "")
                thumbQueue.push({
                    "row": base + i,
                    "gen": root.resultsGen,
                    "file": root._cacheFile(it.id),
                    "url": it.thumb
                });
        }
        root.loading = false;
        root.fetched();
        root._pumpThumbs();
    }

    // the chosen picture lands in the wallpaper folder under a stable name, so
    // setting it twice does not pile up copies
    function download(item) {
        if (!Prefs.wallhavenWallpapers || root.downloading || !item || !item.path)
            return ;

        var dir = Prefs.wallpaperDir;
        // the id names the file; the extension comes from the url when it has
        // one (wallhaven serves png and jpg), jpg otherwise
        var ext = (String(item.path).split("?")[0].match(/\.([A-Za-z0-9]{2,5})$/) || ["", "jpg"])[1].toLowerCase();
        var base = "wallhaven_" + String(item.id || "wallpaper").replace(/[^A-Za-z0-9_-]/g, "_") + "." + ext;

        root.pendingTarget = dir + "/" + base;
        root.downloading = true;
        root.lastError = "";
        // mkdir first: the folder exists for any real install, but a fresh
        // theme's folder may not have been created yet
        // an earlier pick already pulled it: applying again costs no download
        downloadProc.command = ["sh", "-c", "mkdir -p \"$1\" && { [ -s \"$2\" ] || curl -sfL --retry 2 --max-time 60 -o \"$2\" \"$3\"; }", "sh", dir, root.pendingTarget, item.path];
        downloadProc.running = true;
    }

    property string pendingTarget: ""
    // a query that arrived while a request was out runs when it lands
    property string queuedQuery: ""
    // an API-key re-run that arrived mid-flight, same idea
    property bool queuedRefetch: false
    // bumped per request; a reply from an older one is dropped
    property int fetchGen: 0
    property int procGen: -1
    // bumped whenever the list is cleared, so a thumb landing late cannot
    // write into a row that now belongs to a different search
    property int resultsGen: 0

    // thumbnails never reach the Image element as urls: Qt's http client has
    // been taking the shell down mid-session (see Mpris.qml), so each thumb is
    // pulled into the cache first and the row points at the local file
    readonly property string thumbDir: Quickshell.env("HOME") + "/.cache/lucid/wallhaven"
    property var thumbQueue: []
    property int thumbRow: -1
    property int thumbGen: -1
    property string thumbFile: ""

    function _cacheFile(id) {
        return root.thumbDir + "/" + String(id).replace(/[^A-Za-z0-9_-]/g, "_") + ".img";
    }

    function _pumpThumbs() {
        if (thumbProc.running || thumbQueue.length === 0)
            return ;

        var job = thumbQueue[0];
        thumbQueue = thumbQueue.slice(1);
        thumbRow = job.row;
        thumbGen = job.gen;
        thumbFile = job.file;
        thumbProc.command = ["sh", "-c", "f=\"$1\"; d=\"$(dirname \"$f\")\"; mkdir -p \"$d\"; find \"$d\" -name '*.img' -mtime +14 -delete 2>/dev/null; [ -s \"$f\" ] || { t=\"$f.$$\"; curl -sfL --max-time 15 -o \"$t\" \"$2\" && mv \"$t\" \"$f\" || rm -f \"$t\"; }; [ -s \"$f\" ]", "sh", job.file, job.url];
        thumbProc.running = true;
    }

    Process {
        id: fetchProc

        stdout: StdioCollector {
            id: answer

            onStreamFinished: {
                // a reply for a request that was superseded is not this query's
                if (!root.loading || root.procGen !== root.fetchGen)
                    return ;

                if (answer.text.trim() === "") {
                    root.loading = false;
                    root.lastError = I18n.tr("The request failed - check your connection");
                    root.fetchError(root.lastError);
                    return ;
                }
                root._parse(answer.text);
            }
        }

        // curl -f exits non-zero on http errors before the body is even read;
        // the message still has to reach the picker
        onExited: (exitCode) => {
            if (exitCode !== 0 && root.loading) {
                root.loading = false;
                root.lastError = I18n.tr("The request failed (curl exit %1)", exitCode);
                root.fetchError(root.lastError);
            }

            // the asks that waited out the request in flight run now; the
            // re-run goes first so a queued query still lands on the new key
            if (root.queuedRefetch) {
                root.queuedRefetch = false;
                root._refetch();
                return ;
            }
            if (root.queuedQuery !== "") {
                var q = root.queuedQuery;
                root.queuedQuery = "";
                root.fetch(q);
            }
        }
    }

    Process {
        id: thumbProc

        onExited: (exitCode) => {
            if (exitCode === 0 && root.thumbGen === root.resultsGen && root.thumbRow >= 0)
                resultsModel.setProperty(root.thumbRow, "thumb", root.thumbFile);

            root.thumbRow = -1;
            root.thumbGen = -1;
            root.thumbFile = "";
            root._pumpThumbs();
        }
    }

    Process {
        id: downloadProc

        onExited: (exitCode) => {
            root.downloading = false;
            if (exitCode !== 0) {
                root.lastError = I18n.tr("The download failed (curl exit %1)", exitCode);
                root.downloadFailed(root.lastError);
                return ;
            }

            var target = root.pendingTarget;
            root.pendingTarget = "";
            root.wallpaperDownloaded(target);
        }
    }

    Connections {
        function onWallhavenApiKeyChanged() { _refetch(); }
        target: Prefs
    }
}
