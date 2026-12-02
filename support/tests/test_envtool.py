#!/usr/bin/env python3
# python3 -m unittest support/tests/test_envtool.py -v
import importlib.util
import os
import unittest

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
spec = importlib.util.spec_from_file_location(
    "envtool", os.path.join(ROOT, "lucidprefs", "envtool.py"))
envtool = importlib.util.module_from_spec(spec)
spec.loader.exec_module(envtool)


class FontSplit(unittest.TestCase):
    def test_plain_name(self):
        self.assertEqual(envtool.font_split("Google Sans Display 11"),
                         ("Google Sans Display", 11))

    def test_pango_comma(self):
        self.assertEqual(envtool.font_split("Noto Sans, 9"), ("Noto Sans", 9))
        self.assertEqual(envtool.font_split("Cantarell, 11"), ("Cantarell", 11))

    def test_name_only(self):
        self.assertEqual(envtool.font_split("Noto Sans,"), ("Noto Sans", 0))

    def test_empty(self):
        self.assertEqual(envtool.font_split(""), ("", 0))


class QFont(unittest.TestCase):
    def test_plain_family(self):
        self.assertEqual(
            envtool.qfont("Noto Sans", 9),
            '"Noto Sans,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,,0,0"')

    def test_family_comma_is_cleaned(self):
        self.assertEqual(
            envtool.qfont("Noto Sans,", 9),
            '"Noto Sans,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,,0,0"')

    def test_round_trip(self):
        family, size = envtool.font_split("Noto Sans, 9")
        self.assertEqual(envtool.qfont_parse(envtool.qfont(family, size)),
                         ("Noto Sans", 9))


if __name__ == "__main__":
    unittest.main()
