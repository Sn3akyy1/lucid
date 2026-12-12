"""Exercise file-manager fixes without opening windows or touching the user's trash."""
import ast
import hashlib
import os
from pathlib import Path
import subprocess
import tempfile
import types
import unittest
from unittest.mock import Mock

ROOT = Path(__file__).resolve().parents[2]


def load_functions(names, namespace):
    tree = ast.parse((ROOT / "lucidlumen/lumend.py").read_text())
    found = []
    for node in tree.body:
        candidates = node.body if isinstance(node, ast.ClassDef) else [node]
        found.extend(n for n in candidates if isinstance(n, ast.FunctionDef) and n.name in names)
    exec(compile(ast.Module(body=found, type_ignores=[]), "lumend.py", "exec"), namespace)
    return namespace


class FlatIcons(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)

        class Pixbuf:
            @staticmethod
            def new_from_file_at_size(path, width, height):
                content = Path(path).read_bytes()
                if content == b"invalid":
                    raise ValueError("invalid image")
                return types.SimpleNamespace(savev=lambda target, *_: Path(target).write_bytes(content))

        self.ns = load_functions({"flat_icon"}, {
            "os": os, "hashlib": hashlib, "_flat": {}, "ICON_CACHE": str(self.root / "cache"),
            "GdkPixbuf": types.SimpleNamespace(Pixbuf=Pixbuf),
            "GLib": types.SimpleNamespace(Error=ValueError)})

    def test_symlink_retarget_does_not_keep_the_old_icon(self):
        first, second, link = [self.root / x for x in ("first.svg", "second.svg", "folder.svg")]
        first.write_bytes(b"first"); second.write_bytes(b"second")
        link.symlink_to(first)
        render = self.ns["flat_icon"]
        self.assertEqual(Path(render(str(link))).read_bytes(), b"first")
        link.unlink(); link.symlink_to(second)
        self.assertEqual(Path(render(str(link))).read_bytes(), b"second")

    def test_failed_render_can_recover_and_deleted_source_is_not_cached(self):
        source = self.root / "folder.svg"
        source.write_bytes(b"invalid")
        render = self.ns["flat_icon"]
        self.assertEqual(render(str(source)), str(source))
        source.write_bytes(b"valid image")
        self.assertEqual(Path(render(str(source))).read_bytes(), b"valid image")
        source.unlink()
        self.assertEqual(render(str(source)), str(source))


class Trash(unittest.TestCase):
    class Error(Exception):
        pass

    def setUp(self):
        self.root = Mock()
        self.ns = load_functions({"delete_tree", "op_emptyTrash"}, {
            "Gio": types.SimpleNamespace(File=types.SimpleNamespace(new_for_uri=lambda _: self.root),
                FileType=types.SimpleNamespace(DIRECTORY=1, UNKNOWN=-1),
                FileQueryInfoFlags=types.SimpleNamespace(NOFOLLOW_SYMLINKS=1, NONE=0)),
            "GLib": types.SimpleNamespace(Error=self.Error)})
        self.owner = types.SimpleNamespace(later=Mock(), emit_trash=Mock())
        self.owner.delete_tree = types.MethodType(self.ns["delete_tree"], self.owner)

    def item(self, uri, kind=0):
        item = Mock()
        item.get_uri.return_value = uri
        item.query_file_type.return_value = kind
        return item

    def test_trashed_directory_is_deleted_as_a_single_item(self):
        item = self.item("trash:///folder", 1)
        item.enumerate_children.side_effect = AssertionError("Trash children must not be modified")
        self.owner.delete_tree(item)
        item.delete.assert_called_once_with(None)
        item.enumerate_children.assert_not_called()

    def test_regular_directory_keeps_recursive_delete(self):
        item, child = self.item("file:///probe", 1), self.item("file:///probe/child")
        entry = Mock(); entry.get_name.return_value = "child"
        item.enumerate_children.return_value = [entry]
        item.get_child.return_value = child
        self.owner.delete_tree(item)
        child.delete.assert_called_once_with(None)
        item.delete.assert_called_once_with(None)

    def test_partial_empty_trash_reports_failure_and_keeps_processing(self):
        bad, good = self.item("trash:///bad"), self.item("trash:///good")
        bad.delete.side_effect = self.Error("Permission denied")
        entries = []
        for name in ("bad", "good"):
            entry = Mock(); entry.get_name.return_value = name; entries.append(entry)
        self.root.enumerate_children.return_value = entries
        self.root.get_child.side_effect = [bad, good]
        reply = self.ns["op_emptyTrash"](self.owner, {})
        self.assertFalse(reply["ok"])
        self.assertEqual(reply["done"], ["trash:///good"])
        self.assertEqual(reply["failed"], [{"uri": "trash:///bad", "error": "Permission denied"}])
        good.delete.assert_called_once_with(None)


class IconResolver(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.env = dict(os.environ, XDG_DATA_HOME=str(self.root), XDG_DATA_DIRS=str(self.root / "system"))
        self.name = "lucid-regression-test-icon"

    def icon(self, theme, size):
        path = self.root / "icons" / theme / size / "apps" / (self.name + ".svg")
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text("<svg/>")
        return path

    def resolve(self, theme):
        p = subprocess.run(["sh", str(ROOT / "luciddocks/resolve-icons.sh"), theme, self.name],
                           capture_output=True, text=True, env=self.env, check=True)
        return p.stdout.strip().split("\t", 1)[-1]

    def test_follows_symlinked_size_directories_and_chooses_large_icon(self):
        self.icon("ProbeBase", "16x16")
        large = self.icon("ProbeBase", "128x128")
        variant = self.root / "icons/ProbeVariant"; variant.mkdir()
        for size in ("16x16", "128x128"):
            (variant / size).symlink_to(self.root / "icons/ProbeBase" / size, target_is_directory=True)
        self.assertEqual(Path(self.resolve("ProbeVariant")).resolve(), large)

    def test_inherited_theme_precedes_hicolor_and_theme_precedes_size(self):
        wanted = self.icon("ProbeParent", "16x16")
        self.icon("hicolor", "512x512")
        theme = self.root / "icons/ProbeChild"; theme.mkdir()
        (theme / "index.theme").write_text("[Icon Theme]\nInherits=ProbeParent,hicolor\n")
        self.assertEqual(self.resolve("ProbeChild"), str(wanted))

    def test_double_density_duplicates_are_pruned(self):
        wanted = self.icon("ProbeTheme", "48x48")
        (self.root / "icons/ProbeTheme/48x48@2x").symlink_to(wanted.parents[1], target_is_directory=True)
        self.assertEqual(self.resolve("ProbeTheme"), str(wanted))
