#!/usr/bin/env python3
"""Finds where on the wallpaper a clock drawn straight onto it reads best.

The wallpaper is cropped to the screen the way awww covers it, and reduced to
three maps an eighth of the screen's size: how light each patch is (darkest
and lightest over a video's frames), how much fine detail it has, and how much
it stands out as the picture's subject. Those are kept per picture and screen
size in ~/.cache/lucid/wallpaper-spots. A place is then scored against the
clock's ink: contrast first, then a calm patch, then staying off the subject.

    wallpaper-spots.py place <wallpaper> <W>x<H> --size w,h --ink '#rrggbb'
        [--alt-ink '#rrggbb'] [--avoid x,y,w,h ...]
        [--reserve left,top,right,bottom] [--margin px] [--from x,y]

prints {"ink", "x", "y", "score", "contrast", "calm", "subject", "kept",
"alt"}, or exits 2 when the clock fits nowhere. "kept" is true when the
clock's current place (--from) is nearly as good as the best one, so it is
left where it is. "alt" is the same answer for the other ink (near black for
a light one, white for a dark one) when that reads clearly better, else null.
"""

import argparse
import hashlib
import json
import os
import subprocess
import sys

import numpy as np
from PIL import Image

CELL = 8
DETAIL_CELL = 4
VIDEO_FRAMES = 8
VIDEO_EXT = (".mp4", ".webm", ".mkv", ".mov", ".m4v")
CACHE = os.path.join(os.path.expanduser("~"), ".cache", "lucid", "wallpaper-spots")
# mean |gradient| of L* per detail pixel at which a patch counts as fully busy
BUSY_FULL = 9.0
# WCAG's ratio for body text; large figures pass at 3, so 4.5 is plenty
GOOD_CONTRAST = 4.5
POOR_CONTRAST = 2.0
KEEP_WITHIN = 0.92
# how much a place loses for sitting right in the middle of the screen
CENTRE_COST = 0.15
# the other ink is offered only when it is clearly better
ALT_BETTER = 0.12
MID_GREY = 0.18


def linear(c):
    c = c / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def luminance(rgb):
    lin = linear(rgb.astype(np.float64))
    return 0.2126 * lin[..., 0] + 0.7152 * lin[..., 1] + 0.0722 * lin[..., 2]


def lightness(y):
    return np.where(y <= 216 / 24389, y * 24389 / 27, 116 * np.cbrt(y) - 16)


def covered(img, w, h):
    """img scaled to cover w x h and cropped at the centre, as awww does by default."""
    iw, ih = img.size
    s = max(w / iw, h / ih)
    sw, sh = max(w, round(iw * s)), max(h, round(ih * s))
    img = img.resize((sw, sh), Image.BILINEAR)
    left, top = (sw - w) // 2, (sh - h) // 2
    return img.crop((left, top, left + w, top + h))


def picture_frames(path, w, h):
    with Image.open(path) as im:
        im.draft("RGB", (w, h))
        return [np.asarray(covered(im.convert("RGB"), w, h))]


def video_frames(path, w, h):
    probe = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
        capture_output=True, text=True, check=False)
    try:
        duration = float(probe.stdout.strip())
    except ValueError:
        duration = 0.0
    frames = []
    times = [duration * (i + 0.5) / VIDEO_FRAMES for i in range(VIDEO_FRAMES)] if duration > 0 else [0.0]
    scale = f"scale={w}:{h}:force_original_aspect_ratio=increase,crop={w}:{h}"
    for t in times:
        out = subprocess.run(
            ["ffmpeg", "-v", "error", "-ss", f"{t:.3f}", "-i", path, "-frames:v", "1", "-vf", scale,
             "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
            capture_output=True, check=False).stdout
        if len(out) == w * h * 3:
            frames.append(np.frombuffer(out, np.uint8).reshape(h, w, 3))
    return frames


def pool(a, k):
    h, w = a.shape[0] // k * k, a.shape[1] // k * k
    return a[:h, :w].reshape(h // k, k, w // k, k).mean(axis=(1, 3))


def blur(a, r):
    """three box passes each way, close enough to a gaussian"""
    for axis in (0, 1):
        for _ in range(3):
            pad = np.pad(a, [(r, r) if i == axis else (0, 0) for i in (0, 1)], mode="edge")
            c = np.cumsum(pad, axis=axis)
            c = np.concatenate([np.zeros_like(np.take(c, [0], axis=axis)), c], axis=axis)
            n = a.shape[axis]
            a = (np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), axis=axis)
                 - np.take(c, np.arange(0, n), axis=axis)) / (2 * r + 1)
    return a


def lab(rgb):
    lin = linear(rgb.astype(np.float64))
    to_xyz = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = lin @ to_xyz.T / np.array([0.9505, 1.0, 1.089])
    f = np.where(xyz > 216 / 24389, np.cbrt(xyz), (24389 / 27 * xyz + 16) / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def subject_map(rgb, k):
    """what sets a patch apart from its surroundings, in colour and light, at
    three sizes, with a little of the spectral residual for small bright things.
    a picture busy all over is judged against itself, or all of it is subject"""
    c = np.stack([pool(ch, k) for ch in np.moveaxis(lab(rgb), -1, 0)], -1)
    apart = np.zeros(c.shape[:2])
    for r in (4, 10, 24):
        around = np.stack([blur(c[..., i], r) for i in range(3)], -1)
        apart += np.linalg.norm(c - around, axis=-1) / 3
    apart = blur(apart, 6)
    apart = np.clip(apart / max(18.0, np.percentile(apart, 90)), 0, 1)
    return np.clip(0.7 * apart + 0.3 * residual_map(luminance(rgb), c.shape[:2]), 0, 1)


def residual_map(y, out_shape):
    """spectral residual saliency (Hou and Zhang, 2007) on a 64-wide copy"""
    small = np.asarray(Image.fromarray((y * 255).astype(np.uint8)).resize(
        (64, max(1, round(64 * y.shape[0] / y.shape[1]))), Image.BILINEAR), np.float64)
    f = np.fft.fft2(small)
    amp = np.log(np.abs(f) + 1e-9)
    phase = np.angle(f)
    pad = np.pad(amp, 1, mode="edge")
    mean_amp = sum(pad[i:i + amp.shape[0], j:j + amp.shape[1]] for i in range(3) for j in range(3)) / 9
    sal = np.abs(np.fft.ifft2(np.exp(amp - mean_amp + 1j * phase))) ** 2
    img = Image.fromarray(sal.astype(np.float32)).resize((out_shape[1], out_shape[0]), Image.BILINEAR)
    sal = blur(np.asarray(img, np.float64), max(1, round(out_shape[1] / 60)))
    top = np.percentile(sal, 99)
    return np.clip(sal / top, 0, 1) if top > 0 else np.zeros(out_shape)


def analyse(path, w, h):
    dw, dh = w // DETAIL_CELL, h // DETAIL_CELL
    frames = video_frames(path, dw, dh) if path.lower().endswith(VIDEO_EXT) else picture_frames(path, dw, dh)
    if not frames:
        raise RuntimeError(f"could not read {path}")
    k = CELL // DETAIL_CELL
    lows, highs, busy, subject = [], [], [], []
    for rgb in frames:
        y = luminance(rgb)
        l = lightness(y)
        gy, gx = np.gradient(l)
        busy.append(pool(np.hypot(gx, gy), k))
        cell_y = pool(y, k)
        lows.append(cell_y)
        highs.append(cell_y)
        subject.append(subject_map(rgb, k))
    return {
        "low": np.min(lows, axis=0),
        "high": np.max(highs, axis=0),
        "busy": np.clip(np.max(busy, axis=0) / BUSY_FULL, 0, 1),
        "subject": np.mean(subject, axis=0),
    }


def luminance_of(l):
    return np.where(l <= 8, l * 27 / 24389, ((l + 16) / 116) ** 3)


# a byte a patch: light as L*, which spends its steps evenly to the eye
def packed(maps):
    return {k: np.round((lightness(v) / 100 if k in ("low", "high") else v) * 255).astype(np.uint8)
            for k, v in maps.items()}


def unpacked(z):
    return {k: luminance_of(z[k] / 255 * 100) if k in ("low", "high") else z[k] / 255 for k in z.files}


def maps_for(path, w, h):
    st = os.stat(path)
    key = hashlib.sha1(f"{os.path.realpath(path)}|{st.st_mtime_ns}|{st.st_size}|{w}x{h}|2".encode()).hexdigest()[:16]
    file = os.path.join(CACHE, key + ".npz")
    if os.path.exists(file):
        os.utime(file)
        with np.load(file) as z:
            return unpacked(z)
    maps = analyse(path, w, h)
    os.makedirs(CACHE, exist_ok=True)
    tmp = f"{file}.{os.getpid()}.npz"
    np.savez_compressed(tmp, **packed(maps))
    os.replace(tmp, file)
    prune()
    with np.load(file) as z:
        return unpacked(z)


def prune():
    now = os.path.getmtime(CACHE)
    for name in os.listdir(CACHE):
        p = os.path.join(CACHE, name)
        try:
            if now - os.path.getmtime(p) > 60 * 86400:
                os.remove(p)
        except OSError:
            pass


def ratio(a, b):
    return (np.maximum(a, b) + 0.05) / (np.minimum(a, b) + 0.05)


def ink_luminance(hexcode):
    hexcode = hexcode.lstrip("#")[-6:]
    rgb = np.array([int(hexcode[i:i + 2], 16) for i in (0, 2, 4)], np.float64)
    return float(luminance(rgb[None, :])[0])


def sat(a):
    s = np.zeros((a.shape[0] + 1, a.shape[1] + 1))
    s[1:, 1:] = a.cumsum(0).cumsum(1)
    return s


def box_means(s, rh, rw):
    """mean of every rh x rw box, indexed by its top-left cell"""
    total = s[rh:, rw:] - s[:-rh, rw:] - s[rh:, :-rw] + s[:-rh, :-rw]
    return total / (rh * rw)


def scores(maps, ink_y, rw, rh):
    low, high = maps["low"], maps["high"]
    inside = (low <= ink_y) & (ink_y <= high)
    contrast = np.where(inside, 1.0, np.minimum(ratio(ink_y, low), ratio(ink_y, high)))
    legible = np.clip(np.log(contrast) / np.log(GOOD_CONTRAST), 0, 1)
    poor = (contrast < POOR_CONTRAST).astype(np.float64)
    leg = box_means(sat(legible), rh, rw)
    bad = box_means(sat(poor), rh, rw)
    busy = box_means(sat(maps["busy"]), rh, rw)
    subject = box_means(sat(maps["subject"]), rh, rw)
    contrast_mean = box_means(sat(contrast), rh, rw)
    # dead centre sits on the scene; towards a side reads as placed
    rows, cols = leg.shape
    full_r, full_c = low.shape
    dy = np.abs((np.arange(rows) + rh / 2) / full_r - 0.5) * 2
    dx = np.abs((np.arange(cols) + rw / 2) / full_c - 0.5) * 2
    centre = 1 - CENTRE_COST * np.outer(1 - dy, 1 - dx)
    score = leg * (1 - 0.85 * bad) * (1 - 0.6 * busy) * (1 - 0.6 * subject) * centre
    return score, contrast_mean, busy, subject


def allowed(shape, rw, rh, w, h, reserve, margin, avoid, gap):
    """top-left cells where the clock fits on the free part of the screen"""
    rows, cols = shape
    blocked = np.zeros(shape)
    left, top, right, bottom = reserve
    edge = lambda v: int(np.ceil(v / CELL))
    blocked[:, :edge(left + margin)] = 1
    blocked[:edge(top + margin), :] = 1
    blocked[:, max(0, cols - edge(right + margin)):] = 1
    blocked[max(0, rows - edge(bottom + margin)):, :] = 1
    for ax, ay, aw, ah in avoid:
        x0, y0 = int((ax - gap) // CELL), int((ay - gap) // CELL)
        x1, y1 = edge(ax + aw + gap), edge(ay + ah + gap)
        blocked[max(0, y0):max(0, y1), max(0, x0):max(0, x1)] = 1
    return box_means(sat(blocked), rh, rw) == 0


def place(args):
    w, h = (int(v) for v in args.screen.lower().split("x"))
    maps = maps_for(args.wallpaper, w, h)
    sw, sh = args.size
    rw, rh = max(1, round(sw / CELL)), max(1, round(sh / CELL))
    ok = allowed(maps["low"].shape, rw, rh, w, h, args.reserve, args.margin, args.avoid, args.gap)
    if not ok.any():
        return None

    def best_for(ink, start=None):
        score, contrast, busy, subject = scores(maps, ink_luminance(ink), rw, rh)
        masked = np.where(ok, score, -1)
        r, c = np.unravel_index(np.argmax(masked), masked.shape)
        kept = False
        if start is not None:
            fr, fc = round(start[1] / CELL), round(start[0] / CELL)
            if 0 <= fr < masked.shape[0] and 0 <= fc < masked.shape[1] and masked[fr, fc] >= KEEP_WITHIN * masked[r, c]:
                r, c, kept = fr, fc, True
        x, y = (round(start[0]), round(start[1])) if kept else (int(c * CELL), int(r * CELL))
        return {
            "ink": ink,
            "x": x, "y": y,
            "score": round(float(masked[r, c]), 3),
            "contrast": round(float(contrast[r, c]), 2),
            "calm": round(1 - float(busy[r, c]), 3),
            "subject": round(float(subject[r, c]), 3),
            "kept": kept,
        }

    own = best_for(args.ink, args.start)
    alt_ink = args.alt_ink or ("#1b1b1b" if ink_luminance(args.ink) > MID_GREY else "#ffffff")
    alt = best_for(alt_ink)
    own["alt"] = alt if alt["score"] > own["score"] + ALT_BETTER else None
    return own


def numbers(n):
    def parse(text):
        vals = [float(v) for v in text.split(",")]
        if len(vals) != n:
            raise argparse.ArgumentTypeError(f"expected {n} numbers separated by commas")
        return vals
    return parse


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("place")
    p.add_argument("wallpaper")
    p.add_argument("screen", help="WxH in the screen's logical pixels")
    p.add_argument("--size", type=numbers(2), required=True, help="the clock's w,h")
    p.add_argument("--ink", default="#ffffff")
    p.add_argument("--alt-ink", help="the ink to compare against; near black or white by default")
    p.add_argument("--avoid", type=numbers(4), action="append", default=[], help="x,y,w,h of another card")
    p.add_argument("--reserve", type=numbers(4), default=[0, 0, 0, 0], help="left,top,right,bottom kept by the bar")
    p.add_argument("--margin", type=float, default=20)
    p.add_argument("--gap", type=float, default=16, help="room left around other cards")
    p.add_argument("--from", dest="start", type=numbers(2), help="the clock's current x,y")
    args = ap.parse_args()
    try:
        spot = place(args)
        if spot is None:
            print("wallpaper-spots: no room for the clock on this screen", file=sys.stderr)
            sys.exit(2)
        print(json.dumps(spot))
    except (OSError, RuntimeError) as e:
        print(f"wallpaper-spots: {e}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
