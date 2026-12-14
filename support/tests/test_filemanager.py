"""Validate FileManager1 on a private D-Bus session; no desktop windows are opened."""
import importlib.util
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


@unittest.skipUnless(shutil.which("dbus-run-session") and importlib.util.find_spec("gi"), "GIO and a private D-Bus session are required")
class FileManagerBus(unittest.TestCase):
    def test_standard_methods_empty_requests_and_invalid_arguments(self):
        code = r'''
import importlib.util,json,sys
from gi.repository import Gio,GLib
spec=importlib.util.spec_from_file_location("filemanager",sys.argv[1]);module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
events=[];selected=[True]
manager=module.FileManager(events.append,is_default=lambda:selected[0])
connection=Gio.bus_get_sync(Gio.BusType.SESSION,None)
loop=GLib.MainLoop();errors=[];completed=[];started=[False]
calls=[('ShowItems',['file:///tmp/a%20b','file:///tmp/second','file:///elsewhere/third','file:///tmp/a%20b']),('ShowFolders',['file://localhost/tmp']),('ShowItemProperties',['file:///tmp/a%20b']),('ShowItems',[]),('ShowItems',['not-a-uri'])]
def next_call():
    if not calls:
        selected[0]=False;manager.update();loop.quit();return
    method,uris=calls.pop(0)
    def done(conn,result,*_):
        try:
            conn.call_finish(result);completed.append('ok')
        except GLib.Error as error:
            if 'InvalidArgs' in error.message:completed.append('invalid')
            else:errors.append(str(error))
        next_call()
    connection.call(module.NAME,module.PATH,module.NAME,method,GLib.Variant('(ass)',(uris,'')),None,Gio.DBusCallFlags.NONE,2000,None,done)
def ready():
    owned=connection.call_sync('org.freedesktop.DBus','/org/freedesktop/DBus','org.freedesktop.DBus','NameHasOwner',GLib.Variant('(s)',(module.NAME,)),None,Gio.DBusCallFlags.NONE,1000,None).unpack()[0]
    if not owned:return True
    next_call();return False
def expired():
    errors.append('timeout');loop.quit();return False
GLib.timeout_add(20,ready);GLib.timeout_add(5000,expired);loop.run()
print(json.dumps({'events':events,'completed':completed,'errors':errors,'ownerAfterDefaultChange':manager.owner}))
'''
        with tempfile.TemporaryDirectory() as tmp:
            environment = dict(os.environ, XDG_DATA_HOME=tmp)
            result = subprocess.run(["dbus-run-session", "--", "python3", "-c", code,
                                     str(ROOT / "lucidlumen/filemanager.py")],
                                    capture_output=True, text=True, timeout=10, check=True, env=environment)
            self.assertFalse((Path(tmp) / "dbus-1/services/org.freedesktop.FileManager1.service").exists())
        reply = json.loads(result.stdout)
        self.assertEqual(reply["errors"], [], result.stderr)
        self.assertEqual(reply["completed"], ["ok", "ok", "ok", "ok", "invalid"])
        self.assertEqual([x["method"] for x in reply["events"]], ["ShowItems", "ShowFolders", "ShowItemProperties"])
        self.assertEqual(reply["events"][1]["uris"], ["file:///tmp"])
        self.assertEqual(reply["events"][0]["groups"], [
            {"parent": "file:///tmp", "uris": ["file:///tmp/a%20b", "file:///tmp/second"]},
            {"parent": "file:///elsewhere", "uris": ["file:///elsewhere/third"]}])
        self.assertEqual(reply["ownerAfterDefaultChange"], 0)


class LauncherAndPins(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.bin = self.root / "bin"; self.bin.mkdir()
        for name in ("busctl", "update-desktop-database"):
            path = self.bin / name; path.write_text("#!/bin/sh\nexit 0\n"); path.chmod(0o755)
        mime = self.bin / "xdg-mime"
        mime.write_text("#!/bin/sh\n[ \"$1\" != query ] || echo lucid.lumen.desktop\nexit 0\n")
        mime.chmod(0o755)
        self.env = dict(os.environ, XDG_DATA_HOME=str(self.root / "data"),
                        XDG_CONFIG_HOME=str(self.root / "config"), PATH=str(self.bin) + ":" + os.environ["PATH"])

    def install(self, directory, app="lumen"):
        directory.mkdir(parents=True)
        launcher = directory / app; shutil.copy2(ROOT / ("lucid" + app) / app, launcher)
        subprocess.run(["bash", str(launcher), "--install"], env=self.env, capture_output=True, check=True)
        entry = self.root / ("data/applications/lucid." + app + ".desktop")
        return launcher, entry

    def test_all_desktop_launchers_avoid_unnecessary_quotes_in_safe_paths(self):
        for app in ("lumen", "lens", "clock", "print", "monitor"):
            with self.subTest(app=app):
                launcher, entry = self.install(self.root / ("shell/lucid" + app), app)
                commands = [line[5:] for line in entry.read_text().splitlines() if line.startswith("Exec=")]
                self.assertTrue(commands)
                for command in commands:
                    self.assertEqual(command.split()[0], str(launcher))

    @unittest.skipUnless(Path("/usr/bin/xdg-open").is_file(), "The installed xdg-open parser is required")
    def test_desktop_entry_is_accepted_by_old_xdg_open_without_launching_an_app(self):
        launcher, entry = self.install(self.root / "shell/lucidlumen")
        source = Path("/usr/bin/xdg-open").read_text()
        functions = []
        for name in ("first_word", "last_word", "get_key", "search_desktop_file"):
            functions.append(re.search(r"^" + name + r"\(\)\n\{.*?^\}", source, re.M | re.S).group())
        # Intercept the launch itself; the real desktop parser still resolves every argument.
        script = "\n".join(functions) + '\nenv() { printf "%s\\n" "$@"; }\nexit_success() { exit 0; }\nsearch_desktop_file "$1" "$2" "$3" "$4"\n'
        uri = "file:///tmp/folder%20with%20spaces"
        result = subprocess.run(["sh", "-c", script, "sh", entry.name, str(entry.parent),
                                 "/tmp/folder with spaces", uri], capture_output=True, text=True, check=True)
        self.assertEqual(result.stdout.splitlines(), [str(launcher), uri])

    def test_whitespace_paths_stay_quoted_for_standard_desktop_parsers(self):
        launcher, entry = self.install(self.root / "shell with spaces/lucidlumen")
        command = next(x[5:] for x in entry.read_text().splitlines() if x.startswith("Exec="))
        self.assertEqual(shlex.split(command), [str(launcher), "%U"])

    def test_filemanager_service_is_managed_and_removed_without_changing_the_portal(self):
        launcher, _entry = self.install(self.root / "shell/lucidlumen")
        service = self.root / "data/dbus-1/services/org.freedesktop.FileManager1.service"
        self.assertIn('Name=org.freedesktop.FileManager1', service.read_text())
        subprocess.run(["bash", str(launcher), "--filemanager-off"], env=self.env, capture_output=True, check=True)
        self.assertFalse(service.exists())

    def test_existing_service_is_backed_up_and_restored(self):
        service = self.root / "data/dbus-1/services/org.freedesktop.FileManager1.service"
        service.parent.mkdir(parents=True)
        service.write_text("[D-BUS Service]\nName=org.freedesktop.FileManager1\nExec=custom-manager\n")
        original = service.read_text()
        launcher, _entry = self.install(self.root / "shell/lucidlumen")
        subprocess.run(["bash", str(launcher), "--filemanager-off"], env=self.env, capture_output=True, check=True)
        self.assertEqual(service.read_text(), original)

    def test_dbus_activation_waits_for_the_filemanager_name_after_qs_is_ready(self):
        launcher, _entry = self.install(self.root / "shell/lucidlumen")
        qs = self.bin / "qs"; qs.write_text("#!/bin/sh\nexit 0\n"); qs.chmod(0o755)
        counter = self.root / "ready-count"
        bus = self.bin / "busctl"
        bus.write_text("#!/bin/sh\ncount_file=" + shlex.quote(str(counter)) + "\nn=$(cat \"$count_file\" 2>/dev/null || echo 0)\nn=$((n+1))\necho \"$n\" > \"$count_file\"\nif [ \"$n\" -lt 3 ]; then echo 'b false'; else echo 'b true'; fi\n")
        bus.chmod(0o755)
        environment = dict(self.env, XDG_RUNTIME_DIR=str(self.root))
        subprocess.run(["bash", str(launcher), "--background", "--filemanager-service"],
                       env=environment, capture_output=True, check=True, timeout=5)
        self.assertEqual(counter.read_text().strip(), "3")

    def test_legacy_files_pin_is_migrated_and_custom_browser_pin_is_preserved(self):
        source = (ROOT / "install.sh").read_text().split("migrate_files_pin() {", 1)[1]
        code = source.split("<<'PY' || return 0\n", 1)[1].split("\nPY\n", 1)[0]
        _launcher, entry = self.install(self.root / "shell/lucidlumen")
        browser = {"appId": "firefox", "appKey": "custom-browser", "command": "firefox --private-window", "name": "Firefox"}
        pins = self.root / "pins.json"
        pins.write_text(json.dumps({"pinnedApps": [{"appId": "files", "appKey": "files", "command": "xdg-open /home/user"}, browser]}))
        subprocess.run(["python3", "-c", code, str(pins), str(entry)], check=True)
        apps = json.loads(pins.read_text())["pinnedApps"]
        self.assertEqual(apps[0]["appId"], "lucid.lumen")
        self.assertEqual(apps[1], browser)
