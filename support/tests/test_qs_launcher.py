import os
from pathlib import Path
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]


class QsLauncher(unittest.TestCase):
    def test_terminal_wrapper_clears_theme_and_preserves_arguments(self):
        # Replace only exec while sourcing the real wrapper: no GUI is started.
        script = '''
exec() { printf '%s\n' "theme=$QT_QPA_PLATFORMTHEME" "$@"; }
launcher=$1
shift
. "$launcher"
'''
        run = subprocess.run(["bash", "-c", script, "test", str(ROOT / "support/lucid/qs"),
                              "-d", "-p", "/tmp/path with spaces/shell.qml"],
                             env=dict(os.environ, QT_QPA_PLATFORMTHEME="qt6ct"),
                             capture_output=True, text=True, check=True)
        self.assertEqual(run.stdout.splitlines(), ["theme=", "/usr/bin/qs", "-d", "-p", "/tmp/path with spaces/shell.qml"])

    def test_autostart_launcher_clears_theme_in_explain_mode(self):
        run = subprocess.run(["bash", str(ROOT / "support/lucid/launch-shell.sh"), "--explain"],
                             env=dict(os.environ, QT_QPA_PLATFORMTHEME="qt6ct"),
                             capture_output=True, text=True, check=True)
        self.assertIn("platform theme: empty", run.stdout)
