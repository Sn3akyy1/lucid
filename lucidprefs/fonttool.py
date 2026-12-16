#!/usr/bin/env python3
"""fonttool.py - looks at a font file and puts it where the desktop reads fonts.

usage: fonttool.py list [--dir PATH]
       fonttool.py install [--dir PATH] FILE...
       fonttool.py --test

prints one JSON object on stdout. install copies into the user's own fonts
folder (~/.local/share/fonts, or $XDG_DATA_HOME/fonts), which every
application reads with no password, then re-caches it. nothing is installed
system-wide.

list only walks the folder, so the shell can load what is there at start;
install asks fc-scan what a file really is before anything is copied, which is
also how a file renamed to .ttf stops being one.
"""
import json
import os
import shutil
import subprocess
import sys
import urllib.parse

SUFFIXES = (".ttf", ".otf", ".ttc", ".otc")


def font_dir(override=None):
    if override:
        return os.path.abspath(os.path.expanduser(override))
    data = os.environ.get("XDG_DATA_HOME") or os.path.join(os.path.expanduser("~"), ".local", "share")
    return os.path.join(data, "fonts")


def run(cmd):
    try:
        done = subprocess.run(cmd, capture_output=True, text=True, timeout=60)
    except (OSError, subprocess.SubprocessError):
        return ""
    return done.stdout


def faces(path):
    """The faces fontconfig finds in a file: family, style and format each."""
    out = []
    text = run(["fc-scan", "--format", "%{family}\t%{style}\t%{fontformat}\n", path])
    for line in text.splitlines():
        parts = line.split("\t")
        if len(parts) < 3:
            continue
        # a file can carry several names for one family, the first is the one asked for
        family = parts[0].split(",")[0].strip()
        if family:
            out.append({"family": family, "style": parts[1].strip(), "format": parts[2].strip()})
    return out


def fonts_in(folder):
    out = []
    if not os.path.isdir(folder):
        return out
    for where, dirs, names in os.walk(folder):
        dirs[:] = [d for d in dirs if not d.startswith(".")]
        for name in names:
            if name.lower().endswith(SUFFIXES):
                out.append(os.path.join(where, name))
    return sorted(out)


def same_file(a, b):
    try:
        if os.path.getsize(a) != os.path.getsize(b):
            return False
        with open(a, "rb") as fa, open(b, "rb") as fb:
            return fa.read() == fb.read()
    except OSError:
        return False


def place(path, folder):
    """Copies the file in without taking anything away. Returns where it lives now,
    which is the original when that copy is already there."""
    os.makedirs(folder, exist_ok=True)
    name = os.path.basename(path)
    dest = os.path.join(folder, name)
    if os.path.exists(dest):
        if same_file(path, dest):
            return path
        # a different face under a name already taken: keep both
        stem, ext = os.path.splitext(name)
        count = 2
        while os.path.exists(dest):
            dest = os.path.join(folder, "%s-%d%s" % (stem, count, ext))
            count += 1
    shutil.copyfile(path, dest)
    return dest


def as_path(raw):
    """A path, or the file:// address the file manager hands over for a remote file."""
    if raw.startswith("file://"):
        return urllib.parse.unquote(raw[len("file://"):])
    return os.path.abspath(os.path.expanduser(raw))


def install(paths, folder):
    added, kept, failed = [], [], []
    for raw in paths:
        path = as_path(raw)
        if not os.path.isfile(path):
            failed.append({"path": raw, "why": "missing"})
            continue
        if not path.lower().endswith(SUFFIXES):
            failed.append({"path": raw, "why": "format"})
            continue
        info = faces(path)
        if not info:
            failed.append({"path": raw, "why": "unreadable"})
            continue
        family = info[0]["family"]
        try:
            dest = place(path, folder)
        except OSError as e:
            failed.append({"path": raw, "why": "copy", "detail": e.strerror or str(e)})
            continue
        if dest == path:
            kept.append({"path": raw, "family": family})
        else:
            added.append({"path": raw, "dest": dest, "family": family})
    if added:
        # per-user folders are only read through the cache fontconfig keeps
        run(["fc-cache", "-f", folder])
    return {"added": added, "kept": kept, "failed": failed}


def main(argv):
    if not argv or argv[0] in ("-h", "--help"):
        print(__doc__.strip())
        return 2
    if argv[0] == "--test":
        return selftest()

    cmd, rest, override = argv[0], [], None
    todo = list(argv[1:])
    while todo:
        a = todo.pop(0)
        if a == "--dir":
            override = todo.pop(0) if todo else None
        else:
            rest.append(a)
    folder = font_dir(override)

    if cmd == "list":
        print(json.dumps({"dir": folder, "fonts": fonts_in(folder)}))
    elif cmd == "install":
        print(json.dumps(install(rest, folder)))
    else:
        print(json.dumps({"error": "unknown command: " + cmd}))
        return 2
    return 0


def selftest():
    import tempfile

    here = os.path.dirname(os.path.abspath(__file__))
    source = os.path.join(here, os.pardir, "assets", "fonts", "LucidPoster.ttf")
    with tempfile.TemporaryDirectory() as junk, tempfile.TemporaryDirectory() as folder:
        fake = os.path.join(junk, "notreally.ttf")
        with open(fake, "w") as fh:
            fh.write("just text")
        first = install([source, fake], folder)
        assert len(first["added"]) == 1, first
        assert first["added"][0]["family"] == "Lucid Poster", first
        assert first["failed"] == [{"path": fake, "why": "unreadable"}], first
        again = install([source], folder)
        assert again["added"] == [] and len(again["kept"]) == 1, again
        as_uri = install(["file://" + source], folder)
        assert as_uri["added"] == [] and len(as_uri["kept"]) == 1, as_uri
        listed = fonts_in(folder)
        assert listed == [os.path.join(folder, "LucidPoster.ttf")], listed
        renamed = os.path.join(folder, "LucidPoster.ttf")
        assert same_file(source, renamed)
    print("fonttool: ok")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
