"""Select browser profiles using temporary registries without launching Firefox."""
import importlib.util
import contextlib
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "support/lucid/templates.py"
SPEC = importlib.util.spec_from_file_location("lucid_templates_profiles", SCRIPT)
templates = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(templates)


class FirefoxProfiles(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name) / "firefox"
        self.root.mkdir()

    def directory(self, name):
        path = self.root / name
        path.mkdir()
        return path.resolve()

    def write(self, name, text):
        (self.root / name).write_text(text, encoding="utf-8")

    def test_install_default_wins_over_alphabetical_order_and_legacy_default(self):
        self.directory("a.default-release")
        wanted = self.directory("z.default-release")
        self.write("profiles.ini", "[Profile0]\nPath=a.default-release\nDefault=1\n[Profile1]\nPath=z.default-release\n")
        self.write("installs.ini", "[HASH]\nDefault=z.default-release\nLocked=1\n")
        self.assertEqual(templates.firefox_profile(self.root), wanted)

    def test_profiles_ini_install_section_is_used_without_installs_ini(self):
        self.directory("a.default-release")
        wanted = self.directory("custom-profile")
        self.write("profiles.ini", "[InstallHASH]\nDefault=custom-profile\n[Profile0]\nPath=a.default-release\n[Profile1]\nPath=custom-profile\n")
        self.assertEqual(templates.firefox_profile(self.root), wanted)

    def test_profile_marked_default_is_used_when_no_install_default_exists(self):
        self.directory("old.default-release")
        wanted = self.directory("selected")
        self.write("profiles.ini", "[Profile0]\nPath=old.default-release\n[Profile1]\nPath=selected\nDefault=1\n")
        self.assertEqual(templates.firefox_profile(self.root), wanted)

    def test_absolute_profile_paths_keep_spaces_and_percent_signs(self):
        wanted = Path(self.tmp.name) / "external profile %20"
        wanted.mkdir()
        self.write("profiles.ini", "[Profile0]\nPath=" + str(wanted) + "\nIsRelative=0\nDefault=1\n")
        self.assertEqual(templates.firefox_profile(self.root), wanted.resolve())

    def test_one_running_profile_wins_over_the_configured_default(self):
        inactive = self.directory("a.default-release")
        wanted = self.directory("z.default-release")
        self.write("profiles.ini", "[Profile0]\nPath=a.default-release\nDefault=1\n[Profile1]\nPath=z.default-release\n")
        with patch.object(templates, "_firefox_running", side_effect=lambda path: path == wanted):
            self.assertEqual(templates.firefox_profile(self.root), wanted)
        self.assertNotEqual(inactive, wanted)

    def test_ambiguous_install_defaults_do_not_select_an_arbitrary_profile(self):
        self.directory("first.default-release")
        self.directory("second.default-release")
        self.write("installs.ini", "[FIRST]\nDefault=first.default-release\n[SECOND]\nDefault=second.default-release\n")
        self.assertIsNone(templates.firefox_profile(self.root))

    def test_global_default_disambiguates_multiple_install_defaults(self):
        self.directory("first.default-release")
        wanted = self.directory("second.default-release")
        self.write("installs.ini", "[FIRST]\nDefault=first.default-release\n[SECOND]\nDefault=second.default-release\n")
        self.write("profiles.ini", "[Profile0]\nPath=second.default-release\nDefault=1\n")
        self.assertEqual(templates.firefox_profile(self.root), wanted)

    def test_multiple_registered_profiles_without_a_default_are_not_guessed(self):
        self.directory("first.default-release")
        self.directory("custom")
        self.write("profiles.ini", "[Profile0]\nPath=first.default-release\n[Profile1]\nPath=custom\n")
        self.assertIsNone(templates.firefox_profile(self.root))

    def test_missing_or_malformed_metadata_uses_only_an_unambiguous_fallback(self):
        self.write("profiles.ini", "not valid ini\n")
        self.assertIsNone(templates.firefox_profile(self.root))
        wanted = self.directory("only.default-release")
        self.assertEqual(templates.firefox_profile(self.root), wanted)
        self.directory("another.default-release")
        self.assertIsNone(templates.firefox_profile(self.root))

    def test_missing_install_profile_falls_back_to_a_valid_profile_default(self):
        wanted = self.directory("available")
        self.write("installs.ini", "[HASH]\nDefault=missing\n")
        self.write("profiles.ini", "[Profile0]\nPath=available\nDefault=1\n")
        self.assertEqual(templates.firefox_profile(self.root), wanted)

    def test_stale_lock_is_ignored_unless_it_belongs_to_firefox(self):
        profile = self.directory("only.default-release")
        (profile / "lock").symlink_to("host:+12345")
        with patch.object(templates.os, "kill"), patch.object(Path, "read_text", return_value="firefox-bin\n"):
            self.assertTrue(templates._firefox_running(profile))
        with patch.object(templates.os, "kill"), patch.object(Path, "read_text", return_value="python3\n"):
            self.assertFalse(templates._firefox_running(profile))

    def test_installer_command_and_catalog_selector_return_the_same_profile(self):
        wanted = self.directory("active")
        self.write("profiles.ini", "[Profile0]\nPath=active\nDefault=1\n")
        result = subprocess.run([sys.executable, str(SCRIPT), "firefox-profile", str(self.root)],
                                capture_output=True, text=True, check=True)
        self.assertEqual(json.loads(result.stdout), {"ok": True, "path": str(wanted)})
        self.assertEqual(templates.firefox_profile(self.root), wanted)

    def test_sync_repairs_a_legacy_generated_target_and_keeps_a_backup(self):
        old = self.directory("old.default-release")
        wanted = self.directory("work profile")
        self.write("profiles.ini", "[Profile0]\nPath=work profile\nDefault=1\n")
        config = Path(self.tmp.name) / "config.toml"
        original = ("# keep this comment\n[config]\n\n[templates.firefox-website-colors]\n"
                    "input_path = '~/.config/matugen/templates/firefox-colors.css'\n"
                    f"output_path = '{old}/chrome/colors.css' # keep output comment\n"
                    "\n[templates.custom]\ninput_path = '/custom/input'\noutput_path = '/custom/output'\n")
        config.write_text(original)
        output = io.StringIO()
        with patch.object(templates, "CFG", config), contextlib.redirect_stdout(output):
            templates.cmd_sync_firefox_profile(self.root)
        self.assertTrue(json.loads(output.getvalue())["changed"])
        self.assertIn(f"'{wanted}/chrome/colors.css' # keep output comment", config.read_text())
        self.assertIn("[templates.custom]\ninput_path = '/custom/input'\noutput_path = '/custom/output'", config.read_text())
        self.assertEqual(config.with_name("config.toml.lucid-backup").read_text(), original)
        before = config.stat().st_mtime_ns
        with patch.object(templates, "CFG", config), contextlib.redirect_stdout(io.StringIO()):
            templates.cmd_sync_firefox_profile(self.root)
        self.assertEqual(config.stat().st_mtime_ns, before)

    def test_sync_preserves_disabled_template_state(self):
        old = self.directory("old.default-release")
        wanted = self.directory("selected")
        raw = ("[templates.firefox-website-colors]\n"
               "input_path = '~/.config/matugen/templates/firefox-colors.css'\n"
               f"output_path = '{old}/chrome/colors.css'\n")
        text = "\n".join(templates.OFF + line for line in raw.splitlines())
        lines, blocks = templates.parse(text)
        self.assertTrue(templates.retarget_firefox_output(lines, blocks, wanted, self.root))
        _lines, updated = templates.parse("\n".join(lines))
        item = templates.templates(updated)[0]
        self.assertFalse(item["enabled"])
        self.assertEqual(item["output_path"], str(wanted / "chrome/colors.css"))

    def test_sync_preserves_custom_inputs_and_output_locations(self):
        old = self.directory("old.default-release")
        wanted = self.directory("selected")
        for source, destination in [
            ("/custom/firefox-colors.css", str(old / "chrome/colors.css")),
            ("~/.config/matugen/templates/firefox-colors.css", str(old / "chrome/custom.css")),
            ("~/.config/matugen/templates/firefox-colors.css", str(wanted / "chrome/colors.css")),
            ("~/.config/matugen/templates/firefox-colors.css", "/other/browser.default-release/chrome/colors.css"),
        ]:
            with self.subTest(source=source, destination=destination):
                text = ("[templates.firefox-website-colors]\ninput_path = " + json.dumps(source)
                        + "\noutput_path = " + json.dumps(destination) + "\n")
                lines, blocks = templates.parse(text)
                self.assertFalse(templates.retarget_firefox_output(lines, blocks, wanted, self.root))
                self.assertEqual("\n".join(lines), text)

    def test_enabling_existing_legacy_template_repairs_its_target(self):
        old = Path.home() / ".mozilla/firefox/lucid-test-legacy.default-release"
        wanted = self.directory("selected")
        text = ("[templates.firefox-website-colors]\n"
                "input_path = '~/.config/matugen/templates/firefox-colors.css'\n"
                f"output_path = '{old}/chrome/colors.css'\n")
        config = Path(self.tmp.name) / "config.toml"
        config.write_text("\n".join(templates.OFF + line for line in text.splitlines()))
        with patch.object(templates, "CFG", config), patch.object(templates, "firefox_profile", return_value=wanted), contextlib.redirect_stdout(io.StringIO()):
            templates.cmd_set("firefox-website-colors", "on")
        _lines, blocks = templates.parse(config.read_text())
        item = templates.templates(blocks)[0]
        self.assertTrue(item["enabled"])
        self.assertEqual(item["output_path"], str(wanted / "chrome/colors.css"))
