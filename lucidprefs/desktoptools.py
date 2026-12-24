#!/usr/bin/env python3
"""Small, argument-based helpers for desktop settings. No shell evaluation."""
import json
import os
from pathlib import Path
import re
import tempfile
import sys


CONFIG = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "lucid"
ROLES = {
    "browser": ["x-scheme-handler/http", "x-scheme-handler/https", "text/html"],
    "files": ["inode/directory"],
    "text": ["text/plain"],
    "pdf": ["application/pdf"],
    "images": ["image/png", "image/jpeg", "image/webp"],
    "video": ["video/mp4", "video/webm", "video/x-matroska"],
    "audio": ["audio/mpeg", "audio/flac", "audio/ogg"],
}


def atomic(path, text):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(prefix="." + path.name, dir=path.parent)
    try:
        with os.fdopen(fd, "w") as stream:
            stream.write(text)
        os.replace(tmp, path)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)


def read_json(path, default):
    try:
        return json.loads(Path(path).read_text())
    except FileNotFoundError:
        return default


def wallpaper(action, output=None, image=None):
    path = CONFIG / "wallpaper-displays.json"
    fit_path = CONFIG / "wallpaper-layouts.json"
    rules = read_json(path, {})
    fits = read_json(fit_path, {})
    if action not in ("list", "set", "fit"):
        raise ValueError("Unknown wallpaper action")
    if action in ("set", "fit"):
        if not output or not re.fullmatch(r"[A-Za-z0-9_.:-]+", output):
            raise ValueError("Invalid display name")
        if action == "fit":
            if image not in ("crop", "fit"):
                raise ValueError("Invalid wallpaper placement")
            fits[output] = image
        elif image:
            picture = Path(image).expanduser().resolve(strict=True)
            if not picture.is_file():
                raise ValueError("Choose an image file")
            rules[output] = str(picture)
        else:
            rules.pop(output, None)
            fits.pop(output, None)
        atomic(path, json.dumps(rules, ensure_ascii=False, indent=2) + "\n")
        atomic(fit_path, json.dumps(fits, ensure_ascii=False, indent=2) + "\n")
        # Reapply the main wallpaper so reset and overrides share its transition.
        import subprocess
        current = Path.home() / ".cache/current_wallpaper"
        live = Path.home() / ".cache/current_live_wallpaper"
        script = Path.home() / ".config/hypr/scripts/wallpaper/set-wallpaper.sh"
        if script.is_file() and current.is_file():
            lines = current.read_text().splitlines()
            main = lines[0] if lines else ""
            if live.is_file():
                lines = live.read_text().splitlines()
                video = Path(lines[0]).expanduser() if lines and lines[0] else None
                if video and video.is_file() and video.suffix.lower() in (".mp4", ".webm", ".mkv", ".mov", ".m4v"):
                    main = str(video)
            if main:
                subprocess.run([str(script), main], check=True, timeout=120, stdout=subprocess.DEVNULL)
    return {"rules": rules, "fits": fits}


def applications(action, role=None, desktop=None):
    import gi
    gi.require_version("Gio", "2.0")
    from gi.repository import Gio
    if action == "set":
        if role not in ROLES:
            raise ValueError("Unknown application role")
        app = Gio.DesktopAppInfo.new(desktop)
        if app is None:
            raise ValueError("Application is no longer installed")
        for mime in ROLES[role]:
            if not app.set_as_default_for_type(mime):
                raise RuntimeError("Could not change the default application")
    rows = []
    for key, types in ROLES.items():
        default = Gio.AppInfo.get_default_for_type(types[0], False)
        choices = {a.get_id(): a for mime in types for a in Gio.AppInfo.get_all_for_type(mime) if a.get_id() and a.should_show()}
        if default and default.get_id():
            choices[default.get_id()] = default
        rows.append({"id": key, "current": default.get_id() if default else "", "choices": sorted([
            {"key": ident, "label": a.get_display_name()} for ident, a in choices.items()
        ], key=lambda a: a["label"].casefold())})
    return {"roles": rows}


def plugin_catalog():
    """Local plugins are code: listing never executes them; activation is explicit."""
    base = CONFIG / "plugins"
    enabled = read_json(CONFIG / "plugins-enabled.json", [])
    rows = []
    if not base.exists():
        return {"plugins": []}
    for folder in sorted(base.iterdir()):
        if not folder.is_dir():
            continue
        try:
            manifest = read_json(folder / "plugin.json", {})
            if not isinstance(manifest, dict):
                raise ValueError("Plugin manifest must be an object")
            if not re.fullmatch(r"[a-z0-9][a-z0-9._-]{0,79}", folder.name):
                raise ValueError("Invalid plugin identifier")
            if manifest.get("apiVersion") != 1:
                raise ValueError("Unsupported plugin API version")
            row = {"id": folder.name, "name": str(manifest.get("name", folder.name)), "description": str(manifest.get("description", "")), "enabled": folder.name in enabled, "entry": "", "bar": "", "settings": "", "commands": []}
            for key in ("entry", "bar", "settings"):
                if manifest.get(key):
                    file = (folder / manifest[key]).resolve(strict=True)
                    if not file.is_relative_to(folder.resolve()) or file.suffix != ".qml":
                        raise ValueError("Plugin QML must be inside its directory")
                    row[key] = file.as_uri()
            for command in manifest.get("commands", []):
                argv = command.get("argv")
                if not isinstance(argv, list) or not argv or not all(isinstance(a, str) and "\0" not in a for a in argv):
                    raise ValueError("Plugin command requires an argument array")
                ident = str(command.get("id", ""))
                if not re.fullmatch(r"[a-z0-9._-]+", ident):
                    raise ValueError("Invalid command identifier")
                row["commands"].append({"id": "plugin:" + folder.name + ":" + ident, "name": str(command.get("name", ident)), "desc": str(command.get("description", "")), "glyph": str(command.get("icon", "extension")), "argv": argv})
            rows.append(row)
        except (OSError, ValueError, TypeError, KeyError, AttributeError) as error:
            rows.append({"id": folder.name, "name": folder.name, "enabled": False, "error": str(error), "commands": []})
    return {"plugins": rows}


def plugins(action, ident=None, state=None):
    if action == "open":
        import subprocess
        folder = CONFIG / "plugins"
        folder.mkdir(parents=True, exist_ok=True)
        subprocess.Popen(["xdg-open", str(folder)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return {"plugins": plugin_catalog()["plugins"]}
    if action == "set":
        row = next((r for r in plugin_catalog()["plugins"] if r["id"] == ident), None)
        if row is None or row.get("error"):
            raise ValueError("Plugin is missing or invalid")
        enabled = read_json(CONFIG / "plugins-enabled.json", [])
        enabled = [i for i in enabled if i != ident]
        if state == "true":
            enabled.append(ident)
        atomic(CONFIG / "plugins-enabled.json", json.dumps(enabled) + "\n")
    return plugin_catalog()


def main():
    group, *args = sys.argv[1:]
    result = {"wallpaper": wallpaper, "applications": applications, "plugins": plugins}[group](*args)
    print(json.dumps({"ok": True, **result}, ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print(json.dumps({"ok": False, "error": str(error)}))
        sys.exit(1)
