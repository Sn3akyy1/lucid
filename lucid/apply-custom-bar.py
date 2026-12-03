#!/usr/bin/env python3
"""Idempotently re-apply custom Lucid bar pills and fixes after a Lucid update."""

import json
import shutil
from pathlib import Path

QS = Path.home() / ".config/quickshell"
CUSTOM = Path.home() / ".config/lucid/custom-bar"


def patch_file(path: Path, replacements: list[tuple[str, str]]) -> bool:
    text = path.read_text()
    changed = False
    for old, new in replacements:
        if new in text:
            continue
        if old in text:
            text = text.replace(old, new, 1)
            changed = True
        else:
            print(f"[WARN] Pattern not found in {path.name}: {old[:60]!r}...")
    if changed:
        path.write_text(text)
    return changed


def main() -> None:
    # 1. Copy custom pill QML files
    for name in ("VisualizerPill.qml", "SysMonPill.qml"):
        shutil.copy2(CUSTOM / name, QS / "lucidbar" / name)
    print("[OK] Copied VisualizerPill.qml & SysMonPill.qml")

    # 2. Patch Workspaces.qml
    if patch_file(
        QS / "lucidbar/Workspaces.qml",
        [(
            "readonly property int barCount: Math.max(root.maxWorkspaces, root.highestWorkspaceId)",
            "readonly property int barCount: root.maxWorkspaces",
        )],
    ):
        print("[OK] Patched Workspaces.qml")

    # 3. Patch ModuleRegion.qml
    if patch_file(
        QS / "lucidbar/ModuleRegion.qml",
        [
            (
                "    readonly property real inset: reg.blur ? 1 : 0\n"
                "    readonly property real bx: reg.mod ? reg.mod.x + (reg.mod.surfaceX !== undefined ? reg.mod.surfaceX : 0) : 0\n"
                "    readonly property real bw: reg.mod ? (reg.mod.surfaceWidth !== undefined ? reg.mod.surfaceWidth : reg.mod.width) : 0\n"
                "    readonly property real bh: reg.mod ? (reg.mod.surfaceHeight !== undefined ? reg.mod.surfaceHeight : reg.mod.height) : 0",
                "    readonly property bool modActive: !!reg.mod && reg.mod.visible && reg.mod.opacity > 0.05 && reg.mod.covered !== true\n"
                "    readonly property real inset: reg.blur ? 1 : 0\n"
                "    readonly property real bx: reg.mod ? reg.mod.x + (reg.mod.surfaceX !== undefined ? reg.mod.surfaceX : 0) : 0\n"
                "    readonly property real bw: (!reg.blur || reg.modActive) && reg.mod ? (reg.mod.surfaceWidth !== undefined ? reg.mod.surfaceWidth : reg.mod.width) : 0\n"
                "    readonly property real bh: (!reg.blur || reg.modActive) && reg.mod ? (reg.mod.surfaceHeight !== undefined ? reg.mod.surfaceHeight : reg.mod.height) : 0",
            ),
            (
                "readonly property bool flaring: reg.blur && !!reg.host && !!reg.host.notchFlareOf",
                "readonly property bool flaring: reg.blur && reg.modActive && !!reg.host && !!reg.host.notchFlareOf",
            ),
        ],
    ):
        print("[OK] Patched ModuleRegion.qml")

    # 4. Patch shell.qml
    if patch_file(
        QS / "shell.qml",
        [
            (
                "readonly property var modules: [workspacesMod, mprisMod, sysTrayMod, clockMod, notifMod, systemMod, privacyMod, powerMod, windowMod, startMod, appsMod, launcherPanel, wsSeat]",
                "readonly property var modules: [workspacesMod, mprisMod, sysTrayMod, visualizerMod, clockMod, notifMod, sysMonMod, systemMod, privacyMod, powerMod, windowMod, startMod, appsMod, launcherPanel, wsSeat]",
            ),
            (
                "            SysTray {\n                id: sysTrayMod",
                "            VisualizerPill {\n"
                "                id: visualizerMod\n\n"
                "                shown: !sysTrayMod.anyOpen\n"
                "                hostWindow: bar\n"
                "                x: sysTrayMod.x + sysTrayMod.width + Theme.barDp(8)\n"
                "                anchors.top: parent.top\n"
                "                anchors.topMargin: bar.rowY + bar.liftOf(\"media\")\n"
                "            }\n\n"
                "            SysTray {\n                id: sysTrayMod",
            ),
            (
                "            Notifications {\n                id: notifMod",
                "            SysMonPill {\n"
                "                id: sysMonMod\n\n"
                "                popupAlign: bar.alignOf(\"notifications\")\n"
                "                hostWindow: bar\n"
                "                x: notifMod.x + notifMod.width + Theme.barDp(8)\n"
                "                anchors.top: parent.top\n"
                "                anchors.topMargin: bar.rowY + bar.liftOf(\"notifications\")\n"
                "            }\n\n"
                "            Notifications {\n                id: notifMod",
            ),
            (
                "                x: bar.xOf(\"notifications\")",
                "                x: bar.xOf(\"notifications\") - sysMonMod.width - Theme.barDp(8)",
            ),
            (
                "                ModuleRegion {\n                    mod: sysTrayMod\n                }",
                "                ModuleRegion {\n                    mod: sysTrayMod\n                }\n\n"
                "                ModuleRegion {\n                    mod: visualizerMod\n                }",
            ),
            (
                "                ModuleRegion {\n                    mod: notifMod\n                }",
                "                ModuleRegion {\n                    mod: notifMod\n                }\n\n"
                "                ModuleRegion {\n                    mod: sysMonMod\n                }",
            ),
            (
                "                ModuleRegion {\n                    blur: true\n                    mod: notifMod\n                }",
                "                ModuleRegion {\n                    blur: true\n                    mod: notifMod\n                }\n\n"
                "                ModuleRegion {\n                    blur: true\n                    mod: sysMonMod\n                }\n\n"
                "                ModuleRegion {\n                    blur: true\n                    mod: visualizerMod\n                }",
            ),
        ],
    ):
        print("[OK] Patched shell.qml")

    # 5. Ensure workspacesShown = 5 in prefs.json
    prefs_path = QS / "lucidprefs/prefs.json"
    if prefs_path.exists():
        prefs = json.loads(prefs_path.read_text())
        if prefs.get("workspacesShown") != 5:
            prefs["workspacesShown"] = 5
            prefs_path.write_text(json.dumps(prefs, indent=4) + "\n")
            print("[OK] Updated workspacesShown = 5 in prefs.json")

    # 6. Sync active configs to /home/anzu/Documents/Coding Project/lucid
    backup_root = Path.home() / "Documents/Coding Project/lucid"
    if backup_root.exists():
        import subprocess
        for src, name in (
            (QS, "quickshell"),
            (Path.home() / ".config/cava", "cava"),
            (Path.home() / ".config/lucid", "lucid"),
        ):
            subprocess.run(
                ["rsync", "-a", "--delete", f"{src}/", str(backup_root / name) + "/"],
                check=False,
            )
        print(f"[OK] Synced configs to {backup_root}")


if __name__ == "__main__":
    main()
