import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
import os
import re
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[3]
SPEC = importlib.util.spec_from_file_location("catalog", ROOT / "i18n/catalog.py")
catalog = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(catalog)


class CatalogTests(unittest.TestCase):
    def write(self, directory, name, value):
        path = Path(directory) / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(value, ensure_ascii=False))
        return path

    def test_broken_override_does_not_disable_other_languages(self):
        with tempfile.TemporaryDirectory() as tmp:
            base, user = Path(tmp) / "shipped", Path(tmp) / "user"
            self.write(base, "tr.json", {"_meta": {"name": "Türkçe"}, "Battery": "Pil"})
            self.write(base, "de.json", {"_meta": {"name": "Deutsch"}})
            self.write(user, "tr.json", {"_meta": "broken"})
            self.write(user, "xx.json", [])
            result = catalog.scan_catalogs([base, user])
            self.assertEqual([value["code"] for value in result], ["de", "tr"])
            self.assertFalse(result[1]["user"])

    def test_valid_override_wins(self):
        with tempfile.TemporaryDirectory() as tmp:
            base, user = Path(tmp) / "shipped", Path(tmp) / "user"
            self.write(base, "tr.json", {"_meta": {"name": "Türkçe"}})
            self.write(user, "tr.json", {"_meta": {"name": "Özel Türkçe"}})
            self.assertTrue(catalog.scan_catalogs([base, user])[0]["user"])

    def test_bad_plural_or_placeholder_is_rejected_before_import(self):
        with tempfile.TemporaryDirectory() as tmp:
            for value in (42, {"one": "%1 gün"}, {"one": "%1 gün", "other": 5},
                          {"one": "%1 день", "few": "дня", "other": "%1 дня"}, "gün"):
                path = self.write(tmp, "tr.json", {"_meta": {"name": "Türkçe"}, "%1 day": value})
                target = Path(tmp) / "dest"
                with self.assertRaises(catalog.CatalogError):
                    catalog.import_catalog(path, target)
                self.assertFalse((target / "tr.json").exists())

    def test_import_of_same_file_succeeds(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = self.write(tmp, "tr.json", {"_meta": {"name": "Türkçe"}, "Battery": "Pil"})
            self.assertEqual(catalog.import_catalog(path, tmp), "Türkçe")
            self.assertEqual(catalog.load_catalog(path)["Battery"], "Pil")

    def test_shipped_catalogs_pass_validation(self):
        for code in ("tr", "de", "es", "ru"):
            with self.subTest(language=code):
                self.assertGreater(len(catalog.load_catalog(ROOT / "i18n" / (code + ".json"))), 5000)

    def test_installer_includes_runtime_catalog_reader(self):
        # Exercise the installer's actual tar exclusions: support/ is deliberately omitted.
        installer = (ROOT / "install.sh").read_text()
        match = re.search(r'    tar -C "\$SRC" -cf - \\\n.*?\. \| tar -C "\$SHELL_DIR" -xf -', installer, re.S)
        self.assertIsNotNone(match)
        with tempfile.TemporaryDirectory() as tmp:
            source, destination = Path(tmp) / "src", Path(tmp) / "installed"
            destination.mkdir()
            (source / "i18n").mkdir(parents=True)
            shutil.copy2(ROOT / "I18n.qml", source / "I18n.qml")
            shutil.copy2(ROOT / "i18n/catalog.py", source / "i18n/catalog.py")
            for code in ("tr", "de", "es", "ru"):
                shutil.copy2(ROOT / "i18n" / (code + ".json"), source / "i18n" / (code + ".json"))
            env = dict(os.environ, SRC=str(source), SHELL_DIR=str(destination))
            result = subprocess.run(["bash", "-e", "-o", "pipefail", "-c", match[0]], env=env, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            reader = destination / "i18n/catalog.py"
            self.assertTrue(reader.is_file())
            references = re.findall(r'Quickshell.shellPath\("([^"\n]+\.py)"\)', (destination / "I18n.qml").read_text())
            self.assertTrue(references)
            self.assertTrue(all((destination / path).is_file() for path in references))
            run = subprocess.run(["python3", str(reader), "scan", str(destination / "i18n")], capture_output=True, text=True, check=True)
            self.assertEqual({item["code"] for item in json.loads(run.stdout)}, {"tr", "de", "es", "ru"})
