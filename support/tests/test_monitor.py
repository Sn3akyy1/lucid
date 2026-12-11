import importlib.util
import json
import os
from pathlib import Path
import signal
import re
import subprocess
import sys
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("monitor_collector", ROOT / "lucidmonitor/collector.py")
monitor = importlib.util.module_from_spec(spec)
spec.loader.exec_module(monitor)


class MonitorTests(unittest.TestCase):
    def test_stat_handles_spaces_and_parentheses_in_names(self):
        fields = ["S"] + ["0"] * 21
        fields[11], fields[12], fields[17], fields[19], fields[21] = "23", "7", "4", "123456", "200"
        result = monitor.process_stat("42 (a name) with (brackets)) " + " ".join(fields))
        self.assertEqual(result["name"], "a name) with (brackets)")
        self.assertEqual((result["ticks"], result["start"], result["rss"], result["threads"]), (30, "123456", 200, 4))

    def test_guest_cpu_time_is_not_counted_twice(self):
        self.assertEqual(monitor.cpu_times("cpu 100 10 20 200 5 3 2 0 40 4"), (340, 205))
        self.assertAlmostEqual(monitor.cpu_percent((100, 70), (200, 110)), 60)
        self.assertEqual(monitor.cpu_percent((100, 70), (100, 70)), 0)

    def test_frequency_uses_cpu_identity_when_cpus_are_offline(self):
        text = "processor : 0\ncpu MHz : 1800.50\n\nprocessor : 4\ncpu MHz : 3100.25\n\nprocessor : 9\n"
        self.assertEqual(monitor.core_frequencies(text), {"cpu0": 1800.5, "cpu4": 3100.25})

    def test_live_snapshot_and_second_sample(self):
        collector = monitor.Collector()
        first = collector.sample()
        second = collector.sample()
        self.assertGreater(second["memoryTotal"], 0)
        self.assertGreater(second["diskTotal"], 0)
        self.assertGreater(len(second["cores"]), 0)
        self.assertTrue(0 <= second["cpu"] <= 100)
        self.assertTrue(all(p["cpu"] >= 0 for p in second["processes"]))
        self.assertTrue(any(p["pid"] == os.getpid() for p in first["processes"]))

    def test_reused_or_stale_pid_is_not_signalled(self):
        child = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)"])
        try:
            with self.assertRaisesRegex(ValueError, "Process changed"):
                monitor.end_process(child.pid, "wrong-start-time")
            self.assertIsNone(child.poll())
        finally:
            child.terminate()
            child.wait(timeout=5)

    def test_terminate_and_force_only_test_children(self):
        for force in (False, True):
            with self.subTest(force=force):
                child = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)"])
                try:
                    stat = monitor.process_stat((Path("/proc") / str(child.pid) / "stat").read_text())
                    monitor.end_process(child.pid, stat["start"], force)
                    self.assertEqual(child.wait(timeout=5), -signal.SIGKILL if force else -signal.SIGTERM)
                finally:
                    if child.poll() is None:
                        child.kill()
                        child.wait(timeout=5)

    def test_system_and_self_pids_are_rejected(self):
        for pid in (0, 1, -1, os.getpid()):
            with self.assertRaises(ValueError):
                monitor.end_process(pid, "0")

    def test_process_details_and_stale_identity(self):
        pid = os.getpid()
        stat = monitor.process_stat((Path("/proc") / str(pid) / "stat").read_text())
        details = monitor.process_details(pid, stat["start"])
        self.assertEqual(details["pid"], pid)
        self.assertTrue(details["exe"])
        self.assertTrue(details["cwd"])
        self.assertGreater(details["files"], 0)
        with self.assertRaisesRegex(ValueError, "Process changed"):
            monitor.process_details(pid, "wrong-start-time")

    def test_cannot_signal_another_users_process(self):
        child = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)"])
        try:
            stat = monitor.process_stat((Path("/proc") / str(child.pid) / "stat").read_text())
            with patch.object(monitor.os, "getuid", return_value=os.getuid() + 1):
                with self.assertRaises(PermissionError):
                    monitor.end_process(child.pid, stat["start"])
            self.assertIsNone(child.poll())
        finally:
            child.terminate()
            child.wait(timeout=5)

    def test_every_monitor_label_is_translated_and_keeps_placeholders(self):
        keys = set()
        for path in (ROOT / "lucidmonitor").glob("*.qml"):
            keys.update(re.findall(r'I18n.tr\("((?:[^"\\]|\\.)*)"', path.read_text()))
        self.assertGreater(len(keys), 100)
        for lang in ("tr", "de", "es", "ru"):
            catalog = json.loads((ROOT / "i18n" / (lang + ".json")).read_text())
            addon = json.loads((ROOT / "lucidmonitor/translations" / (lang + ".json")).read_text())
            for key in keys:
                with self.subTest(language=lang, text=key):
                    self.assertTrue(catalog.get(key))
                    self.assertEqual(addon[key], catalog[key])
                    self.assertEqual(sorted(re.findall(r"%[1-9]", key)), sorted(re.findall(r"%[1-9]", catalog[key])))


if __name__ == "__main__":
    unittest.main()
