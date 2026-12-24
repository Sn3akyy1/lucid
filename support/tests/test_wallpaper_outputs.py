"""Run the real wallpaper routing script against fake display/daemon commands."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


class WallpaperRouting(unittest.TestCase):
    def test_portrait_override_paths_and_fit_are_scoped_to_the_selected_output(self):
        self.run_routing({"HDMI-A-1": "fit"}, legacy=True)

    def test_placement_without_image_override_still_targets_outputs_separately(self):
        self.run_routing({"HDMI-A-1": "fit"}, override=False)

    def test_legacy_output_options_remain_in_effect_without_ui_placement(self):
        self.run_routing({}, legacy=True)

    def run_routing(self, fits, override=True, legacy=False):
        with tempfile.TemporaryDirectory(prefix="lucid-wallpaper-routing-") as directory:
            home = Path(directory)
            config = home / ".config/lucid"
            config.mkdir(parents=True)
            (home / ".cache").mkdir()
            binary = home / "bin"
            binary.mkdir()
            main = home / "main image.png"
            portrait = home / "it's a portrait $(no shell) — 壁.png"
            main.touch()
            portrait.touch()
            log = home / "calls.jsonl"
            (config / "wallpaper-displays.json").write_text(json.dumps({"HDMI-A-1": str(portrait)} if override else {}))
            (config / "wallpaper-layouts.json").write_text(json.dumps(fits))
            if legacy:
                (config / "wallpaper-outputs.conf").write_text("HDMI-A-1 --resize crop --fill-color ff0000 --filter Nearest\n")
            scripts = {
                "awww": "import json,os,sys\nif sys.argv[1]=='img':\n with open(os.environ['LUCID_TEST_CALLS'],'a') as f:f.write(json.dumps(sys.argv[1:])+'\\n')\n",
                "hyprctl": "import json,sys\nif '-j' in sys.argv:print(json.dumps([{'width':1920,'height':1080,'transform':0},{'width':1440,'height':900,'transform':3}]))\nelse:print('Monitor eDP-1 (ID 0):\\nMonitor HDMI-A-1 (ID 1):')\n",
                "magick": "print('101018')\n",
            }
            for name, code in scripts.items():
                file = binary / name
                file.write_text("#!" + sys.executable + "\n" + code)
                file.chmod(0o755)
            env = dict(os.environ, HOME=str(home), PATH=str(binary) + os.pathsep + os.environ["PATH"], WALL_DEMO="1", LUCID_TEST_CALLS=str(log))
            result = subprocess.run(["bash", str(ROOT / "support/wallpaper/set-wallpaper.sh"), str(main), "dark"], env=env, capture_output=True, text=True, timeout=10)
            self.assertEqual(result.returncode, 0, result.stderr)
            calls = [json.loads(line) for line in log.read_text().splitlines()]
            calls = [call for call in calls if call[1] == str(main) or call[1] == str(portrait)]
            self.assertEqual(len(calls), 2)
            outputs = {call[call.index("-o") + 1]: call for call in calls}
            self.assertEqual(outputs["eDP-1"][1], str(main))
            self.assertEqual(outputs["HDMI-A-1"][1], str(portrait if override else main))
            self.assertNotIn("--resize", outputs["eDP-1"])
            if fits:
                self.assertEqual(outputs["HDMI-A-1"].count("--resize"), 1)
                self.assertEqual(outputs["HDMI-A-1"][outputs["HDMI-A-1"].index("--resize") + 1], "fit")
            if legacy:
                self.assertIn("Nearest", outputs["HDMI-A-1"])
                if not fits:
                    self.assertEqual(outputs["HDMI-A-1"][outputs["HDMI-A-1"].index("--resize") + 1], "crop")
