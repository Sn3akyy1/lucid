#!/usr/bin/env python3
"""A theme for OpenCode that follows Lucid's palette.

Reads the colours Lucid last rendered (~/.cache/lucid/colours.json, or the
shell's own ~/.cache/quickshell/matugen.json) and writes
~/.config/opencode/themes/lucid.json, where OpenCode finds it by that name.

    opencode-theme.py                  write the theme
    opencode-theme.py --print          print it instead of writing it
    opencode-theme.py --from FILE      read another palette
    opencode-theme.py --emit-template  write what support/matugen ships
    opencode-theme.py --no-reload      do not nudge a running OpenCode

The installer wires it as the matugen template's post_hook, so it runs in the
same render as every other template: a wallpaper or a theme recolours OpenCode
too.

The palette is whatever the wallpaper (or the fixed theme) gave Lucid, so the
theme follows the desktop: surfaces, accent, error and the text roles come
straight from it. The few colours no Material scheme carries - a warning amber,
the tonal ramps OpenCode asks every theme for - are rebuilt with the same
tone maths the shell uses in Theme.qml (lucid_palette.py).

A running OpenCode keeps the theme it read at startup; a theme file that
changes is only noticed when it re-discovers themes, which it does on SIGUSR2.
So after writing a different theme this sends SIGUSR2 to the OpenCode
processes that run a TUI - only the ones with a handler installed, never the
background service, which does not have one and would die of it.
"""

import argparse
import colorsys
import json
import os
import signal
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lucid_palette import P as rgb, at_tone, hx as hex_of, tone as tone_of  # noqa: E402

HOME = Path.home()
SCHEME = HOME / ".cache/lucid/colours.json"
SHELL_PALETTE = HOME / ".cache/quickshell/matugen.json"
APP_PALETTE = HOME / ".config/lucid/app-palette.py"
OUT = HOME / ".config/opencode/themes/lucid.json"
TEMPLATE = HOME / ".config/matugen/templates/opencode-theme.json"

SCHEMA = "https://opencode.ai/theme.json"


def tonal(rgb, tone):
    h, l, s = colorsys.rgb_to_hls(*rgb)
    if s <= 0:
        return at_tone(rgb, tone)
    lift = 1 + max(0.0, (50 - tone) / 50) * 3
    return at_tone(colorsys.hls_to_rgb(h, 0.5, min(1.0, s * lift)), tone)


def status_hue(deg, primary, is_light):
    _, _, s = colorsys.rgb_to_hls(*primary)
    s = max(0.35, min(0.75, s))
    base = colorsys.hls_to_rgb((deg % 360) / 360, 0.55, s)
    return at_tone(base, 40 if is_light else 80)


def desaturate(rgb, keep):
    h, l, s = colorsys.rgb_to_hls(*rgb)
    return colorsys.hls_to_rgb(h, l, s * keep)


def is_greenish(rgb):
    h, l, s = colorsys.rgb_to_hls(*rgb)
    return 55 <= h * 360 <= 175 and s > 0.15


# --- the palette -------------------------------------------------------------

def flatten_scheme(data):
    roles = {}
    for role, value in (data.get("colors") or {}).items():
        if isinstance(value, dict):
            entry = value.get("default") or value.get("dark") or {}
            if isinstance(entry, dict) and isinstance(entry.get("color"), str):
                roles[role] = entry["color"]
    return roles


def load(path):
    """{role: '#rrggbb'}, the mode Lucid rendered it in, and its tonal ramps."""
    data = json.loads(Path(path).read_text())
    if "colors" in data and isinstance(data["colors"], dict) and data["colors"] and \
            isinstance(next(iter(data["colors"].values())), dict):
        mode = data.get("mode") or ("light" if not data.get("is_dark_mode", True) else "dark")
        if mode == "light" and APP_PALETTE.is_file():
            try:
                r = subprocess.run([sys.executable, str(APP_PALETTE), "--scheme", str(path)],
                                   capture_output=True, text=True, timeout=30)
                if r.returncode == 0:
                    data = json.loads(r.stdout)
            except (OSError, subprocess.SubprocessError, ValueError):
                pass
        ramps = {}
        for name, palette in (data.get("palettes") or {}).items():
            if not isinstance(palette, dict):
                continue
            steps = {str(tone): entry["color"] for tone, entry in palette.items()
                     if isinstance(entry, dict) and isinstance(entry.get("color"), str)}
            if steps:
                ramps[name] = steps
        return flatten_scheme(data), mode, ramps
    flat = {k: v for k, v in data.items() if isinstance(v, str) and v.startswith("#")}
    mode = "light" if tone_of(rgb(flat.get("surface", "#ffffff"))) > 50 else "dark"
    if mode == "light" and APP_PALETTE.is_file():
        try:
            r = subprocess.run([sys.executable, str(APP_PALETTE), str(path)],
                               capture_output=True, text=True, timeout=30)
            if r.returncode == 0:
                adjusted = json.loads(r.stdout)
                if isinstance(adjusted, dict):
                    flat = adjusted
        except (OSError, subprocess.SubprocessError, ValueError):
            pass
    return flat, mode, {}


def default_palette():
    for candidate in (SCHEME, SHELL_PALETTE):
        if candidate.is_file():
            return str(candidate)
    raise SystemExit("no Lucid palette found: change the wallpaper or theme once first")


# --- the theme ---------------------------------------------------------------

# older static themes (and a bare shell palette) leave some roles out
ROLE_FALLBACK = {
    "on_surface_variant": "on_surface",
    "outline": "on_surface_variant",
    "outline_variant": "outline",
    "surface_container_low": "surface",
    "surface_container": "surface",
    "surface_container_high": "surface",
    "surface_container_highest": "surface",
    "on_primary": "on_surface",
    "primary_container": "surface_container_high",
    "on_primary_container": "on_surface",
    "on_secondary_container": "on_surface",
    "on_error": "on_surface",
    "error_container": "surface_container_high",
    "on_error_container": "on_surface",
}

ROLE_TOKENS = {
    "surface": "surface",
    "on_surface": "on_surface",
    "on_surface_variant": "on_surface_variant",
    "outline": "outline",
    "outline_variant": "outline_variant",
    "container": "surface_container",
    "container_high": "surface_container_high",
    "container_highest": "surface_container_highest",
    "container_low": "surface_container_low",
    "primary": "primary",
    "on_primary": "on_primary",
    "primary_container": "primary_container",
    "on_primary_container": "on_primary_container",
    "secondary": "secondary",
    "on_secondary_container": "on_secondary_container",
    "tertiary": "tertiary",
    "error": "error",
    "on_error": "on_error",
    "error_container": "error_container",
    "on_error_container": "on_error_container",
}


class Palette:
    def __init__(self, roles, mode, placeholders=False, ramps=None):
        self.roles = roles
        self.mode = mode
        self.light = mode == "light"
        self.placeholders = placeholders
        self.ramps = ramps or {}

    def resolve(self, role):
        seen = set()
        while role not in self.roles and role not in seen and role in ROLE_FALLBACK:
            seen.add(role)
            role = ROLE_FALLBACK[role]
        return role

    def __getitem__(self, key):
        role = self.resolve(ROLE_TOKENS.get(key, key))
        if self.placeholders:
            return "{{colors.%s.default.hex}}" % role
        return self.roles.get(role, self.roles.get(key, "#000000"))

    def raw(self, key):
        return self.roles.get(self.resolve(ROLE_TOKENS.get(key, key)), self.roles.get(key, "#000000"))

    # colours the Material roles don't carry, rebuilt the shell's way
    def computed(self, rgb_value):
        return hex_of(rgb_value) if not self.placeholders else None

    def warning(self):
        return status_hue(45, rgb(self.raw("primary")), self.light)

    def success(self):
        tertiary = rgb(self.raw("tertiary"))
        return tertiary if is_greenish(tertiary) else status_hue(145, rgb(self.raw("primary")), self.light)

    def tonal_color(self, key, tone):
        return tonal(rgb(self.raw(key)), tone)

    def scale(self, base, name=None, reverse=False):
        # a dark theme runs light at 100 to dark at 900, a light one the other way
        tones = [90, 80, 70, 60, 50, 40, 30, 20, 10]
        if reverse:
            tones.reverse()
        ramp = self.ramps.get(name) if name else None
        if ramp and all(str(tone) in ramp for tone in tones):
            return {str(100 + i * 100): ramp[str(tone)] for i, tone in enumerate(tones)}
        return {str(100 + i * 100): hex_of(tonal(base, tone)) for i, tone in enumerate(tones)}


def build(roles, mode, placeholders=False, ramps=None):
    p = Palette(roles, mode, placeholders, ramps)
    warning = hex_of(p.warning())
    success = hex_of(p.success())
    added_highlight = hex_of(p.tonal_color("primary", 70))
    removed_highlight = hex_of(p.tonal_color("error", 70))
    added_toned = hex_of(p.tonal_color("primary", 26))
    removed_toned = hex_of(p.tonal_color("error", 26))
    gray = desaturate(rgb(p.raw("on_surface")), 0.14)

    def states(base, hovered=None, focused=None, pressed=None, selected=None, disabled=None):
        out = {"base": base}
        if hovered:
            out["$hovered"] = hovered
        if focused:
            out["$focused"] = focused
        if pressed:
            out["$pressed"] = pressed
        if selected:
            out["$selected"] = selected
        if disabled:
            out["$disabled"] = disabled
        return out

    theme = {
        "$schema": SCHEMA,
        "base": {
            "categorical": ["green", "cyan", "orange", "red"],
            "text": {
                "base": p["on_surface"],
                "muted": p["on_surface_variant"],
                "faint": p["outline"],
                "action": {
                    "primary": states(p["on_surface"], hovered=p["primary"], focused=p["on_primary"],
                                      selected=p["primary"], disabled=p["outline"]),
                    "secondary": states(p["on_surface_variant"], hovered=p["on_surface"]),
                    "destructive": states(p["on_error"], disabled=p["outline"]),
                },
                "formfield": states(p["on_surface"], hovered=p["primary"], focused=p["primary"],
                                    pressed=p["primary"], selected=p["primary"], disabled=p["outline"]),
                "feedback": {
                    "error": {"base": p["error"]},
                    "warning": {"base": warning},
                    "success": {"base": success},
                    "info": {"base": p["secondary"]},
                },
            },
            "background": {
                "base": p["surface"],
                "raised": {
                    "base": p["container"],
                    "high": p["container_high"],
                    "max": p["container_highest"],
                },
                "action": {
                    "primary": states("transparent", hovered=p["container_high"],
                                      focused=p["primary"], selected="transparent"),
                    "secondary": states("transparent", hovered=p["container_high"]),
                    "destructive": states(p["error"]),
                },
                "formfield": {"base": p["container_low"]},
                "feedback": {
                    "error": {"base": p["surface"]},
                    "warning": {"base": p["surface"]},
                    "success": {"base": p["surface"]},
                    "info": {"base": p["surface"]},
                },
            },
            "border": {"base": p["outline_variant"]},
            "scrollbar": {"base": p["outline"]},
            "diff": {
                "text": {
                    "added": p["primary"],
                    "removed": p["error"],
                    "context": p["on_surface_variant"],
                    "hunkHeader": p["secondary"],
                },
                "background": {
                    "added": p["primary_container"],
                    "removed": p["error_container"],
                    "context": p["container_low"],
                },
                "highlight": {
                    "added": added_highlight,
                    "removed": removed_highlight,
                },
                "lineNumber": {
                    "text": p["outline"],
                    "background": {"added": added_toned, "removed": removed_toned},
                },
            },
            "find": {
                "text": {"current": p["on_primary"]},
                "background": {"match": p["container_highest"], "current": p["primary"]},
            },
            "syntax": {
                "comment": p["outline"],
                "keyword": p["secondary"],
                "function": p["primary"],
                "variable": p["on_surface"],
                "string": p["on_primary_container"],
                "number": warning,
                "type": p["on_secondary_container"],
                "operator": p["on_surface_variant"],
                "punctuation": p["on_surface"],
            },
            "markdown": {
                "text": p["on_surface"],
                "heading": p["primary"],
                "link": p["secondary"],
                "linkText": p["on_secondary_container"],
                "code": p["on_primary_container"],
                "blockQuote": p["on_surface_variant"],
                "emphasis": p["on_surface"],
                "strong": p["on_surface"],
                "horizontalRule": p["outline_variant"],
                "listItem": p["on_surface"],
                "listEnumeration": p["secondary"],
                "image": p["secondary"],
                "imageText": p["on_secondary_container"],
                "codeBlock": p["on_surface"],
            },
            "@dialog": {
                "background": {
                    "base": p["container"],
                    "action": {
                        "primary": {"$hovered": p["container_high"]},
                        "secondary": {"$hovered": p["container_high"]},
                    },
                },
            },
        },
    }

    # only the neutral ramp is taken from the palette Lucid keeps: its primary
    # and error ramps drift a little from the scheme, its secondary and tertiary
    # ones can come from an older wallpaper and stop matching the accents
    hues = {
        "gray": p.scale(gray, "neutral", reverse=p.light),
        "green": p.scale(rgb(p.raw("primary")), reverse=p.light),
        "cyan": p.scale(rgb(p.raw("secondary")), reverse=p.light),
        "orange": p.scale(p.warning(), reverse=p.light),
        "red": p.scale(rgb(p.raw("error")), reverse=p.light),
        "accent": "$hue.green",
        "interactive": "$hue.green",
        "neutral": "$hue.gray",
    }
    # both keys carry the colours of the mode Lucid is in: OpenCode looks for
    # the one its terminal asks for, and the terminal should not disagree with
    # the desktop
    theme["dark"] = {"hue": hues}
    theme["light"] = {"hue": hues}
    return theme


def write_atomic(path, text):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    try:
        if path.read_text() == text:
            return False
    except OSError:
        pass
    fd, tmp = tempfile.mkstemp(dir=str(path.parent), prefix="." + path.name + ".")
    try:
        with os.fdopen(fd, "w") as f:
            f.write(text)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise
    return True


# subcommands that never run the interactive TUI (their SIGUSR2, if any, is
# not the theme refresh this looks for)
NOT_TUI = {"serve", "service", "api", "reload", "run", "models", "auth",
           "agent", "session", "sessions", "export", "import", "upgrade",
           "update", "pr", "issue", "install", "uninstall", "doctor", "log"}


def live_tuis():
    """pids of OpenCode TUIs that can take a theme refresh (SIGUSR2)."""
    found = []
    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        try:
            argv = [a.decode() for a in (entry / "cmdline").read_bytes().split(b"\0") if a]
            if not argv or os.path.basename(argv[0]) != "opencode":
                continue
            if len(argv) > 1 and argv[1] in NOT_TUI:
                continue
            status = (entry / "status").read_text()
            cgt = int(next(line for line in status.splitlines()
                           if line.startswith("SigCgt:")).split()[1], 16)
        except (OSError, StopIteration, ValueError):
            continue
        if cgt & (1 << (signal.SIGUSR2 - 1)):
            found.append(int(entry.name))
    return found


def reload_live_tuis(quiet=False):
    for pid in live_tuis():
        try:
            os.kill(pid, signal.SIGUSR2)
        except OSError:
            continue
        if not quiet:
            print(f"reloaded opencode {pid}")


def main(argv):
    ap = argparse.ArgumentParser(description="OpenCode theme from Lucid's palette")
    ap.add_argument("--from", dest="source", default=None)
    ap.add_argument("--out", default=None)
    ap.add_argument("--print", dest="to_stdout", action="store_true")
    ap.add_argument("--emit-template", action="store_true",
                    help="write the matugen fallback template instead of the theme")
    ap.add_argument("--quiet", action="store_true")
    ap.add_argument("--no-reload", action="store_true",
                    help="leave a running OpenCode on the theme it already has")
    args = ap.parse_args(argv)

    source = args.source or default_palette()
    roles, mode, ramps = load(source)

    if args.emit_template:
        out = args.out or str(TEMPLATE)
        theme = build(roles, mode, placeholders=True, ramps=ramps)
        write_atomic(out, json.dumps(theme, indent=2) + "\n")
        if not args.quiet:
            print(out)
        return 0

    out = args.out or str(OUT)
    theme = build(roles, mode, ramps=ramps)
    text = json.dumps(theme, indent=2) + "\n"
    if args.to_stdout:
        sys.stdout.write(text)
    else:
        changed = write_atomic(out, text)
        if not args.quiet:
            print(out)
        if changed and not args.no_reload and Path(out) == OUT:
            reload_live_tuis(args.quiet)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
