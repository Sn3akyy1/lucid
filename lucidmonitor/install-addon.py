#!/usr/bin/env python3
"""Install only System Monitor into an existing Lucid, keeping its version and preferences."""
import argparse
from datetime import datetime
import json
import os
from pathlib import Path
import shutil
import subprocess
import time


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target", type=Path, default=Path.home() / ".config/quickshell")
    args = parser.parse_args()
    source = Path(__file__).resolve().parent.parent
    target = args.target.expanduser().resolve()
    if target == source:
        parser.error("Target is already the source checkout; run lucidmonitor/monitor --install instead.")
    if not (target / "Theme.qml").is_file() or not (target / "lucidui").is_dir():
        parser.error("Target must be an existing Lucid installation.")
    state = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state"))
    backup = state / "lucid/monitor-backups" / datetime.now().strftime("%Y%m%d-%H%M%S-%f")

    def save(path, relative):
        if not path.exists():
            return
        dest = backup / relative
        dest.parent.mkdir(parents=True, exist_ok=True)
        if path.is_dir():
            shutil.copytree(path, dest, ignore=shutil.ignore_patterns("__pycache__"))
        else:
            shutil.copy2(path, dest)

    # Parse all catalogs before modifying the installed app.
    catalogs = {}
    for patch in (source / "lucidmonitor/translations").glob("*.json"):
        installed = target / "i18n" / patch.name
        if not installed.is_file():
            continue
        catalog = json.loads(installed.read_text())
        for key, value in json.loads(patch.read_text()).items():
            if not catalog.get(key):
                catalog[key] = value
        catalogs[installed] = catalog
    for name in ("monitor.qml", "lucidmonitor"):
        save(target / name, Path(name))
    for path in catalogs:
        save(path, Path("i18n") / path.name)
    desktop = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "applications/lucid.monitor.desktop"
    save(desktop, Path("lucid.monitor.desktop"))
    subprocess.run(["quickshell", "kill", "-p", str(target / "monitor.qml")],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
    for _ in range(40):
        status = subprocess.run(["quickshell", "ipc", "-p", str(target / "monitor.qml"), "call", "monitor", "status"],
                                capture_output=True, text=True, check=False)
        if status.returncode != 0 or not status.stdout.strip().startswith("{"):
            break
        time.sleep(0.1)
    else:
        raise RuntimeError("The old monitor did not exit; installation stopped before copying files.")
    shutil.copy2(source / "monitor.qml", target / "monitor.qml")
    shutil.copytree(source / "lucidmonitor", target / "lucidmonitor", dirs_exist_ok=True,
                    ignore=shutil.ignore_patterns("__pycache__"))
    for path, catalog in catalogs.items():
        temporary = path.with_suffix(".monitor-tmp")
        temporary.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n")
        temporary.replace(path)
    subprocess.run([str(target / "lucidmonitor/monitor"), "--install"], check=True)
    print("Installed System Monitor:", target / "lucidmonitor/monitor")
    print("Lucid version:", (target / "VERSION").read_text().strip())
    print("Backup:", backup)


if __name__ == "__main__":
    main()
