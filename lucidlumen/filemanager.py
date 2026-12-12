"""The standard desktop file-manager interface, routed to Lumen's existing UI."""
import os
import sys
from pathlib import Path
from gi.repository import Gio, GLib

NAME = "org.freedesktop.FileManager1"
PATH = "/org/freedesktop/FileManager1"
XML = '<node><interface name="' + NAME + '">' + ''.join(
    '<method name="' + method + '"><arg name="URIs" type="as" direction="in"/>'
    '<arg name="StartupId" type="s" direction="in"/></method>'
    for method in ("ShowItems", "ShowFolders", "ShowItemProperties")) + '</interface></node>'


def sync_activation(enabled):
    data = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share"))
    service = data / "dbus-1/services/org.freedesktop.FileManager1.service"
    backup = service.with_suffix(service.suffix + ".pre-lucid")
    current = service.read_text() if service.exists() else ""
    marker = "# Managed by Lucid Lumen"
    if enabled:
        launcher = str(Path(__file__).resolve().with_name("lumen")).replace("\\", "\\\\").replace('"', '\\"')
        wanted = marker + '\n[D-BUS Service]\nName=' + NAME + '\nExec="' + launcher + '" --background --filemanager-service\n'
        if current == wanted:
            return
        service.parent.mkdir(parents=True, exist_ok=True)
        if current and marker not in current and not backup.exists():
            backup.write_text(current)
        service.write_text(wanted)
    elif marker in current:
        service.unlink()
        if backup.exists():
            backup.replace(service)
    else:
        return
    connection = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    connection.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
                         "ReloadConfig", None, None, Gio.DBusCallFlags.NONE, 1000, None)


def reveal_groups(uris):
    groups = {}
    for uri in uris:
        item = Gio.File.new_for_uri(uri)
        parent = item.get_parent() or item
        groups.setdefault(parent.get_uri(), []).append(item.get_uri())
    return [{"parent": parent, "uris": list(dict.fromkeys(items))} for parent, items in groups.items()]


class FileManager:
    def __init__(self, send, is_default=None):
        self.send = send
        self.is_default = is_default or self.lumen_is_default
        self.owner = 0
        self.registration = 0
        self.connection = None
        self.interface = Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0]
        self.monitor = Gio.AppInfoMonitor.get()
        self.monitor.connect("changed", lambda *_: self.update())
        self.update()

    @staticmethod
    def lumen_is_default():
        app = Gio.AppInfo.get_default_for_type("inode/directory", False)
        return app is not None and app.get_id() == "lucid.lumen.desktop"

    def update(self):
        wanted = self.is_default()
        try:
            sync_activation(wanted)
        except (OSError, UnicodeError, GLib.Error) as error:
            print("lumen: could not update file-manager activation: %s" % error, file=sys.stderr)
        if wanted:
            if not self.owner:
                self.owner = Gio.bus_own_name(Gio.BusType.SESSION, NAME,
                    Gio.BusNameOwnerFlags.ALLOW_REPLACEMENT | Gio.BusNameOwnerFlags.REPLACE,
                    self.acquired, None, None)
        elif self.owner:
            Gio.bus_unown_name(self.owner)
            self.owner = 0
            if self.connection and self.registration:
                self.connection.unregister_object(self.registration)
            self.connection = None
            self.registration = 0

    def acquired(self, connection, _name):
        self.connection = connection
        self.registration = connection.register_object(PATH, self.interface, self.call, None, None)

    def call(self, _connection, _sender, _path, _interface, method, parameters, invocation):
        uris, startup = parameters.unpack()
        if any(not uri or ":" not in uri or "\n" in uri or "\0" in uri for uri in uris):
            invocation.return_dbus_error("org.freedesktop.DBus.Error.InvalidArgs", "Expected non-empty URIs")
            return
        if uris:
            uris = [Gio.File.new_for_uri(uri).get_uri() for uri in uris]
            event = {"ev": "filemanager", "method": method, "uris": uris, "startupId": startup}
            if method == "ShowItems":
                event["groups"] = reveal_groups(uris)
            self.send(event)
        invocation.return_value(None)
