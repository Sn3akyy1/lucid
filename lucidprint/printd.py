#!/usr/bin/env python3
# printd: print's helper, json lines over stdin and stdout. it reads cups with
# pycups, changes what a user may change on their own (their default printer
# and options, their own jobs) with lpoptions and pycups, and asks
# cups-pk-helper over d-bus for what needs an admin (adding, renaming, removing
# a printer), so lucid's polkit agent asks for the password. a request is
# {op, id, ...}; the reply carries the same id, and events carry "ev" instead
import json
import os
import re
import subprocess
import sys
import threading
import time

sys.dont_write_bytecode = True

try:
    import cups
except ImportError:
    cups = None

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

out_lock = threading.Lock()


def emit(msg):
    with out_lock:
        sys.stdout.write(json.dumps(msg) + "\n")
        sys.stdout.flush()


def conn():
    return cups.Connection()


# ---- reading

PRINTER_ATTRS = [
    "printer-state", "printer-state-reasons", "printer-state-message",
    "printer-info", "printer-location", "printer-make-and-model", "device-uri",
    "marker-names", "marker-levels", "marker-colors", "marker-types",
    "media-supported", "media-default", "print-color-mode-supported",
    "print-quality-supported", "sides-supported",
]

# the reasons worth telling someone, most pressing first. the rest (none,
# paused, connecting...) are said by the state itself
REASONS = [
    "media-jam", "media-empty", "media-needed", "door-open", "cover-open",
    "marker-supply-empty", "toner-empty", "offline", "marker-supply-low",
    "toner-low", "media-low",
]


def reason_of(reasons):
    for want in REASONS:
        for r in reasons or []:
            if r.split("-report")[0].split("-warning")[0].split("-error")[0] == want:
                return want
    return ""


# the named sizes the window offers; any other size is a custom one
PAPERS = ["na_letter_8.5x11in", "na_legal_8.5x14in", "na_oficio_8.5x13.4in", "iso_a4_210x297mm"]


def mm_of(media):
    # "custom_max_215.9x676.28mm" or "na_letter_8.5x11in" -> [w, h] in mm
    m = re.search(r"_([\d.]+)x([\d.]+)(mm|in)$", media or "")
    if not m:
        return None
    k = 25.4 if m.group(3) == "in" else 1
    return [round(float(m.group(1)) * k, 1), round(float(m.group(2)) * k, 1)]


def kind_of(uri):
    scheme = uri.split(":", 1)[0]
    if scheme == "usb":
        return "usb"
    if scheme in ("ipp", "ipps", "http", "https", "socket", "lpd", "dnssd", "smb"):
        return "network"
    return "other"


def host_of(uri):
    m = re.match(r"^[a-z]+://([^/:]+)", uri)
    return m.group(1) if m else ""


def dests_options():
    # the options as this user's apps see them: the printer's own merged with
    # ~/.cups/lpoptions
    got = {}
    try:
        for (name, inst), d in conn().getDests().items():
            if name and inst is None:
                got[name] = {"options": dict(d.options), "default": bool(d.is_default)}
    except cups.IPPError:
        pass
    return got


def printers():
    c = conn()
    found = c.getPrinters()
    dests = dests_options()
    listed = []
    for name, p in found.items():
        try:
            a = c.getPrinterAttributes(name, requested_attributes=PRINTER_ATTRS)
        except cups.IPPError:
            a = {}
        a = {**p, **a}
        d = dests.get(name, {"options": {}, "default": False})
        opts = d["options"]
        markers = []
        levels = a.get("marker-levels") or []
        names = a.get("marker-names") or []
        colors = a.get("marker-colors") or []
        for i, lvl in enumerate(levels):
            if isinstance(lvl, int) and lvl >= 0:  # -1 / -2 / -3 = unknown
                markers.append({
                    "name": names[i] if i < len(names) else "",
                    "level": lvl,
                    # "#00FFFF", or "#00FFFF#FF00FF" for a cartridge of several
                    "colors": ["#" + x for x in (colors[i] if i < len(colors) else "").split("#") if x],
                })
        media = [m for m in a.get("media-supported") or [] if isinstance(m, str)]
        lo, hi = mm_of(next((m for m in media if m.startswith("custom_min_")), "")), mm_of(next((m for m in media if m.startswith("custom_max_")), ""))
        uri = a.get("device-uri", "")
        listed.append({
            "name": name,
            "info": a.get("printer-info") or name,
            "location": a.get("printer-location") or "",
            "model": a.get("printer-make-and-model") or "",
            "uri": uri,
            "kind": kind_of(uri),
            "host": host_of(uri),
            "state": {3: "idle", 4: "printing", 5: "stopped"}.get(a.get("printer-state"), "idle"),
            "reason": reason_of(a.get("printer-state-reasons")),
            "message": a.get("printer-state-message") or "",
            "isDefault": d["default"],
            "markers": markers,
            "media": opts.get("media") or a.get("media-default") or "",
            "mediaSupported": [m for m in media if m in PAPERS],
            # the custom sizes it takes, in mm, or null if it takes none
            "customMin": lo,
            "customMax": hi,
            "color": opts.get("print-color-mode") or "",
            "colorSupported": [x for x in a.get("print-color-mode-supported") or [] if isinstance(x, str)],
            "quality": str(opts.get("print-quality") or ""),
            "qualitySupported": [int(x) for x in a.get("print-quality-supported") or [] if isinstance(x, int)],
            "sides": opts.get("sides") or "one-sided",
            "sidesSupported": [x for x in a.get("sides-supported") or [] if isinstance(x, str)],
        })
    listed.sort(key=lambda p: (not p["isDefault"], p["info"].lower()))
    return listed


JOB_ATTRS = [
    "job-id", "job-name", "job-printer-uri", "job-state", "job-state-reasons",
    "job-media-sheets-completed", "job-impressions", "job-impressions-completed",
    "job-originating-user-name", "time-at-creation", "job-printer-state-message",
]

# a page takes the MG2500 about 46 s; a job with nothing new for longer is
# almost surely waiting on the printer (no paper, a jam): cups never hears of
# it over usb, so this is the only sign there is
STALL = 60
_since = {}  # job id -> (what it last looked like, since when)


def jobs():
    c = conn()
    listed = []
    now = time.time()
    got = c.getJobs(which_jobs="not-completed", requested_attributes=JOB_ATTRS)
    for jid in list(_since):
        if jid not in got:
            del _since[jid]
    for jid, j in got.items():
        uri = j.get("job-printer-uri", "")
        look = (j.get("job-state"), j.get("job-impressions-completed"), j.get("job-printer-state-message"))
        if _since.get(jid, (None,))[0] != look:
            _since[jid] = (look, now)
        still = int(now - _since[jid][1]) if j.get("job-state") == 5 else 0
        listed.append({
            "id": jid,
            "title": j.get("job-name") or "",
            "printer": uri.rsplit("/", 1)[-1],
            # 3 pending, 4 held, 5 processing, 6 stopped
            "state": {3: "waiting", 4: "held", 5: "printing", 6: "stopped"}.get(j.get("job-state"), "waiting"),
            "pages": j.get("job-impressions") or 0,
            "done": j.get("job-impressions-completed") or j.get("job-media-sheets-completed") or 0,
            "user": j.get("job-originating-user-name") or "",
            "at": j.get("time-at-creation") or 0,
            "stalled": still >= STALL,
        })
    listed.sort(key=lambda j: j["id"])
    return listed


def snapshot():
    if cups is None:
        return {"ev": "state", "ok": False, "error": "nopycups", "printers": [], "jobs": []}
    try:
        listed, queue = printers(), jobs()
        for p in listed:
            p["stalled"] = any(j["stalled"] and j["printer"] == p["name"] for j in queue)
        return {"ev": "state", "ok": True, "printers": listed, "jobs": queue,
                "background": os.path.exists(AUTOSTART)}
    except (RuntimeError, cups.IPPError) as e:
        # cups is not running, or refused
        return {"ev": "state", "ok": False, "error": "nocups", "detail": str(e), "printers": [], "jobs": []}


# ---- the admin side, through cups-pk-helper and the polkit agent

_bus = None


def pk(method, sig, *args):
    global _bus
    if _bus is None:
        _bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
    res = _bus.call_sync(
        "org.opensuse.CupsPkHelper.Mechanism", "/",
        "org.opensuse.CupsPkHelper.Mechanism", method,
        GLib.Variant(sig, args) if sig else None, None,
        Gio.DBusCallFlags.ALLOW_INTERACTIVE_AUTHORIZATION, 120000, None,
    ).unpack()
    if res and isinstance(res[0], str) and res[0]:
        raise RuntimeError(res[0])
    return res


def queue_name(text):
    # cups wants letters, digits, - and _ ; nothing else, no spaces
    name = re.sub(r"[^A-Za-z0-9_-]+", "_", text).strip("_")
    return name[:127] or "Printer"


def drivers_for(device_id, make_model):
    c = conn()
    found = {}
    if device_id:
        try:
            found = c.getPPDs(ppd_device_id=device_id)
        except cups.IPPError:
            found = {}
    if not found and make_model and make_model != "Unknown":
        try:
            found = c.getPPDs(ppd_make_and_model=make_model)
        except cups.IPPError:
            found = {}
    if not found:
        # "MG2500 series" from the printer, "Canon PIXMA MG2500" in gutenprint:
        # the model number is what both agree on
        make = re.search(r"(?:MFG|MANUFACTURER):([^;]+)", device_id or "")
        make = make.group(1).strip() if make else (make_model or "").split(" ")[0]
        marks = model_marks(model_of(device_id) or make_model)
        if make and marks:
            try:
                every = c.getPPDs(ppd_make=make)
            except cups.IPPError:
                every = {}
            found = {k: v for k, v in every.items() if any(m in model_marks(v.get("ppd-make-and-model", "")) for m in marks)}
    listed = [{"ppd": k, "label": v.get("ppd-make-and-model", k)} for k, v in found.items()]
    # gutenprint's "Simplified" asks less of the dialog than its expert one
    listed.sort(key=lambda d: (".expert" in d["ppd"], "Simplified" not in d["label"], d["label"]))
    return listed


def model_marks(text):
    # the model numbers in a name: "MG2500", "L3150", "XP-4100" -> "XP4100"
    return {m.replace("-", "") for m in re.findall(r"\b[A-Z]{1,5}-?\d{2,5}[A-Z]{0,3}\b", (text or "").upper())}


def model_of(device_id):
    m = re.search(r"(?:MDL|MODEL):([^;]+)", device_id or "")
    return m.group(1).strip() if m else ""


def devices():
    c = conn()
    taken = {p.get("device-uri") for p in c.getPrinters().values()}
    found = c.getDevices(timeout=6, exclude_schemes=["beh", "cups-pdf"])
    listed = []
    for uri, d in found.items():
        if "://" not in uri or uri in taken:
            continue  # a bare scheme is a backend to type an address into, not a device
        scheme = uri.split(":", 1)[0]
        did = d.get("device-id", "")
        name = d.get("device-make-and-model") or d.get("device-info") or uri
        if name == "Unknown":
            name = d.get("device-info") or uri
        driverless = scheme in ("ipp", "ipps", "dnssd") or "IPP Everywhere" in d.get("device-info", "")
        drivers = [] if driverless else drivers_for(did, d.get("device-make-and-model", ""))
        listed.append({
            "uri": uri,
            "name": name,
            "kind": kind_of(uri),
            "deviceId": did,
            "driverless": driverless,
            "drivers": drivers,
        })
    listed.sort(key=lambda d: (d["kind"] != "usb", d["name"].lower()))
    return listed


# ---- requests

def op_refresh(req):
    emit(snapshot())
    return {}


def op_test(req):
    name = req["printer"]
    p = next((x for x in printers() if x["name"] == name), None)
    path = None
    try:
        import tempfile
        import testpage
        size = mm_of(p["media"] if p else "") or [215.9, 279.4]
        how = {"usb": "USB"}.get(p["kind"], p["host"] or p["uri"].split(":")[0]) if p else ""
        fd, path = tempfile.mkstemp(prefix="lucid-testpage-", suffix=".pdf")
        os.close(fd)
        testpage.render(path, size, req.get("words") or {}, [tuple(x) for x in req.get("theme") or []], {
            "printer": p["info"] if p else name,
            "driver": p["model"] if p else "",
            "connection": how,
            "paper": req.get("paper") or "",
            "when": req.get("when") or "",
        })
        jid = conn().printFile(name, path, req.get("title") or "Lucid test page", {})
    except Exception as e:  # noqa: BLE001 - cups's own page still tells whether it prints
        print(f"test page: {e}; printing cups's own", file=sys.stderr)
        jid = conn().printTestPage(name)
    finally:
        if path:
            # cups has its own copy once printFile returns
            os.unlink(path)
    return {"job": jid}


def op_cancel(req):
    try:
        conn().cancelJob(int(req["job"]))
    except cups.IPPError:
        pk("JobCancelPurge", "(ib)", int(req["job"]), False)
    return {}


def op_hold(req):
    until = "indefinite" if req.get("hold") else "no-hold"
    try:
        conn().setJobHoldUntil(int(req["job"]), until)
    except cups.IPPError:
        pk("JobSetHoldUntil", "(is)", int(req["job"]), until)
    return {}


def op_default(req):
    subprocess.run(["lpoptions", "-d", req["printer"]], check=True, capture_output=True)
    return {}


ALLOWED_OPTIONS = {"media", "print-color-mode", "print-quality", "sides"}


def op_option(req):
    key, value = req["key"], str(req["value"])
    if key not in ALLOWED_OPTIONS or not re.fullmatch(r"[A-Za-z0-9_.\-]+", value):
        raise ValueError("option")
    subprocess.run(["lpoptions", "-p", req["printer"], "-o", f"{key}={value}"], check=True, capture_output=True)
    return {}


def op_rename(req):
    pk("PrinterSetInfo", "(ss)", req["printer"], req["info"])
    return {}


def op_remove(req):
    pk("PrinterDelete", "(s)", req["printer"])
    return {}


def op_devices(req):
    return {"devices": devices()}


def op_add(req):
    uri = req["uri"]
    driver = req.get("driver") or "everywhere"
    info = req.get("info") or ""
    name = queue_name(req.get("name") or info or model_of(req.get("deviceId", "")) or host_of(uri))
    taken = conn().getPrinters()
    base, n = name, 2
    while name in taken:
        name = f"{base}_{n}"
        n += 1
    pk("PrinterAdd", "(sssss)", name, uri, driver, info or name, "")
    # added stopped by some cups versions: enable it and let it take jobs
    try:
        c = conn()
        c.enablePrinter(name)
        c.acceptJobs(name)
    except cups.IPPError:
        pass
    if not taken:
        subprocess.run(["lpoptions", "-d", name], capture_output=True)
    return {"printer": name}


def op_drivers(req):
    return {"drivers": drivers_for(req.get("deviceId", ""), req.get("model", ""))}


def op_install_driver(req):
    # shortcut: arch only (lucid's installer is pacman too); other package
    # managers would need their own line here
    pkg = req.get("package", "gutenprint")
    if pkg not in ("gutenprint",):
        raise ValueError("package")
    r = subprocess.run(["pkexec", "pacman", "-S", "--needed", "--noconfirm", pkg], capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError("install:" + (r.stderr.strip().splitlines() or [""])[-1])
    return {}


def op_start_cups(req):
    r = subprocess.run(["pkexec", "systemctl", "enable", "--now", "cups.socket", "cups.service"], capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError((r.stderr.strip().splitlines() or ["cups"])[-1])
    return {}


# ---- notices, while the app runs (in the background from login, if chosen)

HERE = os.path.dirname(os.path.abspath(__file__))
AUTOSTART = os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config"), "autostart", "lucid.print-watch.desktop")
words = {}  # the notices' text, sent translated by the window
_told = set()  # jobs already noticed as stalled


def op_words(req):
    words.update(req.get("words") or {})
    return {}


def op_background(req):
    if req.get("on"):
        os.makedirs(os.path.dirname(AUTOSTART), exist_ok=True)
        with open(AUTOSTART, "w") as f:
            f.write("[Desktop Entry]\nType=Application\nName=Print (notices)\n"
                    f"Exec=\"{os.path.join(HERE, 'print')}\" --background\n"
                    "NoDisplay=true\nX-GNOME-Autostart-enabled=true\n")
    elif os.path.exists(AUTOSTART):
        os.unlink(AUTOSTART)
    return {}


def notify(title, body, actions, then):
    # notify-send waits for a choice; the name of the one taken comes back
    def run():
        cmd = ["notify-send", "-a", words.get("app", "Print"), "-i", os.path.join(HERE, "print.svg")]
        cmd += [f"--action={k}={v}" for k, v in actions]
        r = subprocess.run(cmd + [title, body], capture_output=True, text=True)
        then(r.stdout.strip())
    threading.Thread(target=run, daemon=True).start()


def open_window(page):
    subprocess.Popen([os.path.join(HERE, "print"), page], start_new_session=True,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def notice(snap):
    if not snap.get("ok") or not words:
        return
    names = {p["name"]: p["info"] for p in snap["printers"]}
    for j in snap["jobs"]:
        if j["stalled"] and j["id"] not in _told:
            _told.add(j["id"])
            name = j["printer"]
            notify(words.get("stuckTitle", "%1 stopped").replace("%1", names.get(name, name)),
                   words.get("stuckBody", ""), [("look", words.get("look", "See why"))],
                   lambda chosen, name=name: chosen == "look" and open_window("lamp:" + name))


OPS = {
    "refresh": op_refresh, "test": op_test, "cancel": op_cancel, "hold": op_hold,
    "default": op_default, "option": op_option, "rename": op_rename,
    "remove": op_remove, "devices": op_devices, "add": op_add,
    "drivers": op_drivers, "installDriver": op_install_driver,
    "startCups": op_start_cups, "words": op_words, "background": op_background,
}


def handle(req):
    rid = req.get("id")
    try:
        got = OPS[req["op"]](req)
        emit({"id": rid, "ok": True, **got})
    except GLib.Error as e:
        # the password dialog closed, or polkit said no
        denied = "NotAuthorized" in str(e) or "Dismissed" in str(e) or "not authorized" in str(e).lower()
        emit({"id": rid, "ok": False, "error": "denied" if denied else "bus", "detail": str(e)})
    except Exception as e:  # noqa: BLE001 - every failure goes back to the window, none kills the helper
        emit({"id": rid, "ok": False, "error": type(e).__name__, "detail": str(e)})
    if req.get("op") not in ("refresh", "devices", "drivers", "words"):
        emit(snapshot())


# shortcut: polls cups every 2 s while the app runs; a cups dbus subscription
# would be quieter, worth it if this ever stays running in the background
def poll():
    last = None
    while True:
        snap = snapshot()
        text = json.dumps(snap, sort_keys=True)
        if text != last:
            emit(snap)
            last = text
        notice(snap)
        time.sleep(2)


def selftest():
    assert queue_name("Canon MG2500 series") == "Canon_MG2500_series"
    assert queue_name("  ") == "Printer"
    assert model_of("MFG:Canon;MDL:MG2500 series;CMD:BJL;") == "MG2500 series"
    assert model_marks("MG2500 series") == {"MG2500"}
    assert "MG2500" in model_marks("Canon PIXMA MG2500 - CUPS+Gutenprint v5.3.5")
    assert "T510W" in model_marks("Brother DCP-T510W")
    assert kind_of("usb://Canon/MG2500%20series?serial=1") == "usb"
    assert kind_of("ipp://100.127.171.54:631/printers/x") == "network"
    assert host_of("ipp://100.127.171.54:631/printers/x") == "100.127.171.54"
    assert mm_of("custom_max_215.9x676.28mm") == [215.9, 676.3]
    assert mm_of("na_letter_8.5x11in") == [215.9, 279.4]
    assert mm_of("iso_a4_210x297mm_x") is None
    assert reason_of(["none"]) == ""
    assert reason_of(["marker-supply-low-warning", "media-empty-error"]) == "media-empty"
    print("ok")


def main():
    if "--test" in sys.argv:
        selftest()
        return
    threading.Thread(target=poll, daemon=True).start()
    emit({"ev": "ready"})
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            req = json.loads(line)
        except ValueError:
            continue
        # one at a time would freeze the queue behind a password dialog
        threading.Thread(target=handle, args=(req,), daemon=True).start()


if __name__ == "__main__":
    main()
