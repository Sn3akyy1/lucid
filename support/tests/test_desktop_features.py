"""Feature tests use temporary homes and fake encoders, never desktop windows."""
import argparse
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "lucidprefs"))
import desktoptools
import agentnotify

spec = importlib.util.spec_from_file_location("lucid_replay", ROOT / "lucidshot/replay.py")
replay = importlib.util.module_from_spec(spec)
spec.loader.exec_module(replay)


class DesktopFeatures(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.home = Path(self.tmp.name)
        self.config = self.home / ".config/lucid"
        self.config.mkdir(parents=True)
        self.patch = patch.object(desktoptools, "CONFIG", self.config)
        self.patch.start()
        self.addCleanup(self.patch.stop)

    def plugin(self, **manifest):
        folder = self.config / "plugins/example"
        folder.mkdir(parents=True, exist_ok=True)
        (folder / "entry.qml").write_text("import QtQuick\nItem {}\n")
        (folder / "plugin.json").write_text(json.dumps({"apiVersion": 1, "name": "Example", **manifest}))
        return folder

    def test_wallpaper_paths_keep_spaces_quotes_and_unicode(self):
        image = self.home / "it's a picture ; $(touch never) — 壁.png"
        image.touch()
        with patch.object(Path, "home", return_value=self.home):
            result = desktoptools.wallpaper("set", "DP-1", str(image))
            self.assertEqual(result["rules"]["DP-1"], str(image))
            self.assertEqual(desktoptools.wallpaper("set", "DP-1", "")["rules"], {})

    def test_wallpaper_missing_image_does_not_write(self):
        with self.assertRaises(FileNotFoundError):
            desktoptools.wallpaper("set", "DP-1", str(self.home / "missing.png"))
        self.assertFalse((self.config / "wallpaper-displays.json").exists())

    def test_invalid_display_is_rejected(self):
        with self.assertRaises(ValueError):
            desktoptools.wallpaper("set", "DP-1\nother", "")

    def test_wallpaper_placement_is_independent_per_output_and_reset_clears_it(self):
        with patch.object(Path, "home", return_value=self.home):
            desktoptools.wallpaper("fit", "HDMI-A-1", "fit")
            result = desktoptools.wallpaper("fit", "eDP-1", "crop")
            self.assertEqual(result["fits"], {"HDMI-A-1": "fit", "eDP-1": "crop"})
            self.assertEqual(result["rules"], {})
            result = desktoptools.wallpaper("set", "HDMI-A-1", "")
            self.assertEqual(result["fits"], {"eDP-1": "crop"})

    def test_invalid_wallpaper_placement_does_not_write(self):
        with self.assertRaises(ValueError):
            desktoptools.wallpaper("fit", "HDMI-A-1", "stretch;command")
        self.assertFalse((self.config / "wallpaper-layouts.json").exists())

    def test_wallpaper_change_preserves_main_live_video(self):
        cache = self.home / ".cache"
        cache.mkdir()
        video = self.home / "main video.mp4"
        video.touch()
        (cache / "current_wallpaper").write_text("/tmp/frame.jpg\n")
        (cache / "current_live_wallpaper").write_text(str(video) + "\n/tmp/frame.jpg\n")
        script = self.home / ".config/hypr/scripts/wallpaper/set-wallpaper.sh"
        script.parent.mkdir(parents=True)
        script.touch()
        with patch.object(Path, "home", return_value=self.home), patch.object(subprocess, "run") as run:
            desktoptools.wallpaper("fit", "HDMI-A-1", "fit")
            self.assertEqual(run.call_args.args[0], [str(script), str(video)])

    def test_browser_default_updates_http_and_https_in_an_isolated_home(self):
        data = self.home / "share"
        apps = data / "applications"
        apps.mkdir(parents=True)
        (apps / "lucid-test.desktop").write_text('[Desktop Entry]\nType=Application\nName=Test Browser\nExec=/bin/true %U\nMimeType=x-scheme-handler/http;x-scheme-handler/https;text/html;\n')
        code = '''import sys
sys.path.insert(0,sys.argv[1])
import desktoptools
from gi.repository import Gio
desktoptools.applications('set','browser','lucid-test.desktop')
assert all(Gio.AppInfo.get_default_for_type(m,False).get_id()=='lucid-test.desktop' for m in desktoptools.ROLES['browser'])
print('ok')
'''
        environment = dict(os.environ, HOME=str(self.home), XDG_DATA_HOME=str(data), XDG_CONFIG_HOME=str(self.home / ".config"),
                           XDG_DATA_DIRS=str(self.home / "empty-data"), DBUS_SESSION_BUS_ADDRESS="unix:path=" + str(self.home / "no-bus"))
        result = subprocess.run([sys.executable, "-c", code, str(ROOT / "lucidprefs")], env=environment, capture_output=True, text=True, timeout=10)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), 'ok')

    def test_plugin_is_disabled_until_enabled(self):
        self.plugin(entry="entry.qml", commands=[{"id": "hello", "argv": ["echo", "$(not a shell)"]}])
        row = desktoptools.plugin_catalog()["plugins"][0]
        self.assertFalse(row["enabled"])
        self.assertEqual(row["commands"][0]["argv"][1], "$(not a shell)")
        self.assertTrue(desktoptools.plugins("set", "example", "true")["plugins"][0]["enabled"])
        self.assertFalse(desktoptools.plugins("set", "example", "false")["plugins"][0]["enabled"])

    def test_plugin_parent_escape_is_rejected(self):
        outside = self.config / "outside.qml"
        outside.touch()
        self.plugin(entry="../../outside.qml")
        self.assertIn("error", desktoptools.plugin_catalog()["plugins"][0])
        with self.assertRaises(ValueError):
            desktoptools.plugins("set", "example", "true")

    def test_plugin_symlink_escape_is_rejected(self):
        outside = self.home / "outside.qml"
        outside.touch()
        folder = self.plugin(entry="escape.qml")
        (folder / "escape.qml").symlink_to(outside)
        self.assertIn("error", desktoptools.plugin_catalog()["plugins"][0])

    def test_plugin_requires_argv_not_shell_string(self):
        self.plugin(commands=[{"id": "run", "argv": "echo unsafe"}])
        self.assertIn("error", desktoptools.plugin_catalog()["plugins"][0])

    def test_plugin_api_version_is_checked(self):
        self.plugin(apiVersion=2)
        self.assertIn("error", desktoptools.plugin_catalog()["plugins"][0])

    def test_plugins_bar_and_settings_paths_are_exported(self):
        folder = self.plugin(bar="entry.qml", settings="entry.qml")
        row = desktoptools.plugin_catalog()["plugins"][0]
        self.assertEqual(row["bar"], (folder / "entry.qml").as_uri())
        self.assertEqual(row["settings"], row["bar"])

    def test_agent_setup_preserves_settings_and_is_idempotent(self):
        codex = self.home / ".codex/config.toml"
        codex.parent.mkdir()
        original = 'model = "existing"\n[tui]\nnotifications = false\n'
        codex.write_text(original)
        claude = self.home / ".claude/settings.json"
        claude.parent.mkdir()
        claude.write_text(json.dumps({"env": {"EXAMPLE": "keep"}, "hooks": {"Stop": [{"hooks": [{"type": "command", "command": "existing-command"}]}]}}))
        with patch.object(Path, "home", return_value=self.home), patch.dict(os.environ, {"CODEX_HOME": str(codex.parent), "CLAUDE_CONFIG_DIR": str(claude.parent)}):
            agentnotify.setup()
            first = codex.read_text()
            agentnotify.setup()
        self.assertEqual(codex.read_text(), first)
        self.assertEqual(codex.with_name("config.toml.lucid-notify-backup").read_text(), original)
        result = json.loads(claude.read_text())
        self.assertEqual(result["env"], {"EXAMPLE": "keep"})
        self.assertEqual(len(result["hooks"]["Stop"]), 2)
        self.assertEqual(result["hooks"]["Stop"][0]["hooks"][0]["command"], "existing-command")
        with patch.object(Path, "home", return_value=self.home), patch.dict(os.environ, {"CODEX_HOME": str(codex.parent), "CLAUDE_CONFIG_DIR": str(claude.parent)}):
            agentnotify.remove()
        self.assertEqual(codex.read_text(), original)
        self.assertEqual(len(json.loads(claude.read_text())["hooks"]["Stop"]), 1)

    def test_custom_codex_notifier_is_preserved(self):
        path = self.home / ".codex/config.toml"
        path.parent.mkdir()
        original = 'notify = ["custom-notifier"]\n'
        path.write_text(original)
        with patch.object(Path, "home", return_value=self.home), patch.dict(os.environ, {"CODEX_HOME": str(path.parent)}):
            with self.assertRaises(ValueError):
                agentnotify.setup()
        self.assertEqual(path.read_text(), original)

    def test_agent_notification_does_not_expose_prompt_or_answer(self):
        with patch.object(Path, "home", return_value=self.home), patch.object(subprocess, "run") as run:
            self.assertTrue(agentnotify.notify("codex", {"type": "agent-turn-complete", "cwd": "/tmp/project", "last-assistant-message": "SECRET", "input-messages": ["PRIVATE"]}))
            args = run.call_args.args[0]
            self.assertIn("Codex", args)
            self.assertIn("project", args[-1])
            self.assertNotIn("SECRET", str(args))
            self.assertNotIn("PRIVATE", str(args))

    def test_agents_ignore_unfinished_events(self):
        with patch.object(subprocess, "run") as run:
            self.assertFalse(agentnotify.notify("codex", {"type": "tool-complete"}))
            self.assertFalse(agentnotify.notify("claude", {"hook_event_name": "Stop", "background_tasks": [{"id": "busy"}]}))
            self.assertFalse(agentnotify.notify("claude", {"hook_event_name": "Notification"}))
            run.assert_not_called()

    def test_claude_stop_notifies(self):
        with patch.object(Path, "home", return_value=self.home), patch.object(subprocess, "run") as run:
            self.assertTrue(agentnotify.notify("claude", {"hook_event_name": "Stop"}))
            self.assertIn("Claude Code", run.call_args.args[0])

    def test_replay_command_is_bounded_and_uses_argv(self):
        args = argparse.Namespace(seconds=60, fps=30, output="DP-1", folder="/tmp/a folder", audio=True)
        cmd = replay.command(args, "/usr/bin/fake-recorder")
        self.assertIn("/tmp/a folder", cmd)
        self.assertEqual(cmd[cmd.index("-r") + 1], "60")
        self.assertIn("default_output", cmd)
        args.seconds = 1000
        with self.assertRaises(ValueError):
            replay.command(args, "/usr/bin/fake-recorder")

    def test_replay_save_callback_does_not_claim_missing_file_saved(self):
        with patch.object(subprocess, "run") as run:
            replay.saved(str(self.home / "absent.mp4"), "replay")
            run.assert_not_called()

    def test_replay_supervisor_targets_its_child_and_stops_on_eof(self):
        binary = self.home / "gpu-screen-recorder"
        events = self.home / "events.txt"
        binary.write_text("#!" + sys.executable + "\n" + '''
import os,signal,time
from pathlib import Path
events=Path(os.environ['REPLAY_TEST_EVENTS'])
def write(message):
    with events.open('a') as stream:stream.write(message+'\\n')
def save(*_):write('saved')
def stop(*_):
    write('stopped')
    raise SystemExit(0)
signal.signal(signal.SIGUSR1,save)
signal.signal(signal.SIGINT,stop)
write('started')
while True:time.sleep(.02)
''')
        binary.chmod(0o755)
        environment = dict(os.environ, PATH=str(self.home), REPLAY_TEST_EVENTS=str(events))
        proc = subprocess.Popen([sys.executable, str(ROOT / "lucidshot/replay.py"), "--output", "DP-1", "--folder", str(self.home / "replays")],
                                stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=environment)
        try:
            self.assertEqual(json.loads(proc.stdout.readline())["state"], "starting")
            self.assertEqual(json.loads(proc.stdout.readline())["state"], "recording")
            proc.stdin.write("save\n")
            proc.stdin.flush()
            import time
            until = time.monotonic() + 2
            while time.monotonic() < until and "saved" not in events.read_text():
                time.sleep(.02)
            self.assertIn("saved", events.read_text())
            proc.stdin.close()
            proc.wait(timeout=4)
            self.assertEqual(proc.returncode, 0)
            self.assertIn("stopped", events.read_text())
        finally:
            if proc.poll() is None:
                proc.terminate()
                proc.wait(timeout=5)
            proc.stdout.close()
            proc.stderr.close()


if __name__ == "__main__":
    unittest.main()
