#!/usr/bin/env python3
"""Turn pywal's 16-colour output into the 36-role Material 3 palette the
shell reads.

pywal emits a terminal palette (a background, a foreground and 16 ANSI
slots); Quickshell's Theme.qml wants M3 roles. The tone-space maths that
bridges the gap lives in lucid_palette.py, shared with add-theme.py.

`wal -l` already emits a light terminal palette, so light mode needs nothing
extra here beyond telling build_palette which direction the scheme runs.

Reads  ~/.cache/wal/colors.json
Writes ~/.config/lucid/themes/pywal/quickshell.json      (dark)
       ~/.config/lucid/themes/pywal/quickshell-light.json (light)

gen-pywal-palette.py <dark|light> --image <picture> --out <file> works the
palette out for any picture without running wal, for set-wallpaper.sh --warm
to have it ready before the picture is ever set. pywal's own scheme cache
answers for a picture wal has seen; one it has not is extracted and cached
there exactly as `wal -i` would, with wal's own defaults, so both name the
same cache entry and come out the same. Nothing else is read or written.
"""
import json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lucid_palette import build_palette, tone

HOME = os.path.expanduser('~')
USAGE = 'usage: gen-pywal-palette.py [dark|light] [--image <picture> --out <file>]'

args = sys.argv[1:]
mode = 'dark'
image = out = None
while args:
    a = args.pop(0)
    if a in ('--image', '--out') and args:
        if a == '--image':
            image = args.pop(0)
        else:
            out = args.pop(0)
    elif a in ('dark', 'light'):
        mode = a
    else:
        print(f'error: mode must be dark or light (got: {a})\n{USAGE}', file=sys.stderr)
        sys.exit(1)
if (image is None) != (out is None):
    print(f'error: --image and --out go together\n{USAGE}', file=sys.stderr)
    sys.exit(1)

if image is None:
    src = json.load(open(f'{HOME}/.cache/wal/colors.json'))
    bg, fg = src['special']['background'], src['special']['foreground']
    slots = [src['colors'][f'color{i}'] for i in range(16)]
else:
    from pywal import colors as wal_colors, export as wal_export
    # what `wal -i <picture> -n -s -t -e -q [-l]` hands colors.get, and the
    # colours as its colors.json template writes them: an absolute path
    # (wal's image.get, minus the ~/.cache/wal/wal it would write) and no
    # backend, saturation, 16-colour method or contrast
    scheme = wal_colors.get(os.path.abspath(image), mode == 'light', None,
                            sat=None, c16=False, cst=None)
    flat = wal_export.flatten_colors(scheme)
    bg, fg = str(flat['background']), str(flat['foreground'])
    slots = [str(flat[f'color{i}']) for i in range(16)]

# pywal slots 1-6 are the image's hues; 9-14 are its bright variants. Ranking
# happens in build_palette, so the accent is whatever the wallpaper actually
# made vivid rather than a fixed slot index.
pal = build_palette(bg, fg, slots[1:7] + slots[9:15], mode=mode)

if out is None:
    # each mode keeps its own file, so switching back does not have to re-run wal
    name = 'quickshell.json' if mode == 'dark' else 'quickshell-light.json'
    out = f'{HOME}/.config/lucid/themes/pywal/{name}'
os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
json.dump(pal, open(out, 'w'), indent=2)
print(f"pywal -> M3 ({mode}): {len(pal)} roles  surface {pal['surface']} (tone {tone(bg):.1f})  primary {pal['primary']}")
