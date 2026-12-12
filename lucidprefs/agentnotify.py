#!/usr/bin/env python3
"""Desktop notifications for completed agent turns; never changes agent decisions."""
import html
import json
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import sys
import tomllib

from desktoptools import atomic


def codex_homes():
    homes = [Path(os.environ.get("CODEX_HOME", Path.home() / ".codex"))]
    standard = Path.home() / ".codex"
    if standard not in homes:
        homes.append(standard)
    alternate = Path.home() / ".codex-cli"
    if alternate.is_dir() and alternate not in homes:
        homes.append(alternate)
    return homes


def backup(path):
    target = path.with_name(path.name + ".lucid-notify-backup")
    if path.exists() and not target.exists():
        shutil.copy2(path, target)


def setup():
    script = str(Path(__file__).resolve())
    # Validate every file before changing any of them.
    configs = []
    for folder in codex_homes():
        path = folder / "config.toml"
        text = path.read_text() if path.exists() else ""
        config = tomllib.loads(text)
        notify = config.get("notify", [])
        if notify and script not in notify:
            raise ValueError("Codex already has a custom notify command; it was preserved")
        if not notify:
            configs.append((path, "notify = " + json.dumps(["python3", script, "codex"]) + "\n" + text))
    claude = Path(os.environ.get("CLAUDE_CONFIG_DIR", Path.home() / ".claude")) / "settings.json"
    settings = json.loads(claude.read_text()) if claude.exists() else {}
    hook = {"type": "command", "command": shlex.join(["python3", script, "claude"]), "timeout": 5}
    hooks = settings.setdefault("hooks", {}).setdefault("Stop", [])
    if not any(hook["command"] == entry.get("command") for group in hooks for entry in group.get("hooks", [])):
        hooks.append({"hooks": [hook]})
    for path, text in configs:
        backup(path)
        atomic(path, text)
    backup(claude)
    atomic(claude, json.dumps(settings, ensure_ascii=False, indent=2) + "\n")
    return {"ok": True, "configured": True}


def remove():
    """Remove only this helper's hooks, preserving subsequent user changes."""
    script = str(Path(__file__).resolve())
    own = ["python3", script, "codex"]
    for folder in codex_homes():
        path = folder / "config.toml"
        if not path.is_file():
            continue
        text = path.read_text()
        if tomllib.loads(text).get("notify") != own:
            continue
        line = "notify = " + json.dumps(own) + "\n"
        if line in text:
            updated = text.replace(line, "", 1)
            tomllib.loads(updated)
            atomic(path, updated)
    claude = Path(os.environ.get("CLAUDE_CONFIG_DIR", Path.home() / ".claude")) / "settings.json"
    if claude.is_file():
        settings = json.loads(claude.read_text())
        groups = settings.get("hooks", {}).get("Stop", [])
        remaining = []
        command = shlex.join(["python3", script, "claude"])
        for group in groups:
            keep = [h for h in group.get("hooks", []) if h.get("command") != command]
            if len(keep) == len(group.get("hooks", [])):
                remaining.append(group)
            elif keep:
                remaining.append({**group, "hooks": keep})
        if remaining != groups:
            settings["hooks"]["Stop"] = remaining
            atomic(claude, json.dumps(settings, ensure_ascii=False, indent=2) + "\n")
    return {"ok": True, "configured": False}


def notify(agent, event):
    if not isinstance(event, dict):
        return False
    if agent == "codex" and event.get("type") != "agent-turn-complete":
        return False
    if agent == "claude" and (event.get("hook_event_name") != "Stop" or event.get("background_tasks")):
        return False
    name = "Codex" if agent == "codex" else "Claude Code"
    lang = os.environ.get("LC_ALL") or os.environ.get("LC_MESSAGES") or os.environ.get("LANG", "en")
    try:
        prefs = json.loads((Path.home() / ".config/quickshell/lucidprefs/prefs.json").read_text())
        chosen = prefs.get("language", "auto")
        if isinstance(chosen, str) and chosen != "auto":
            lang = chosen
    except (OSError, ValueError):
        pass
    messages = {"tr": "Görev tamamlandı", "de": "Aufgabe abgeschlossen", "es": "Tarea completada", "ru": "Задача завершена"}
    body = messages.get(lang[:2], "Task completed")
    cwd = event.get("cwd")
    if isinstance(cwd, str) and cwd:
        body += " · " + Path(cwd).name
    # No prompt or answer text is exposed on the desktop or lock screen.
    subprocess.run(["notify-send", "--app-name=" + name, "--icon=utilities-terminal", "--hint=string:desktop-entry:lucid-agents", "--expire-time=10000", "--", name, html.escape(body)], check=False, timeout=4, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return True


def main():
    agent = sys.argv[1]
    if agent == "setup":
        print(json.dumps(setup()))
        return
    if agent == "remove":
        print(json.dumps(remove()))
        return
    try:
        raw = sys.argv[2] if len(sys.argv) > 2 else sys.stdin.read(1024 * 1024)
        notify(agent, json.loads(raw))
    except (OSError, ValueError, subprocess.SubprocessError):
        pass  # A missing notification daemon must never hold an agent turn open.


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print(json.dumps({"ok": False, "error": str(error)}))
        sys.exit(1)
