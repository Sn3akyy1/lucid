#!/usr/bin/env python3
# testpage: lucid's test page as a pdf. light on ink on purpose: outlined cards,
# solid colour only where colour is what is being tested. the words come from
# the window (already translated), the accent colours from the theme in use
#
#   python3 testpage.py out.pdf      a preview with sample words
import datetime
import math
import os
import sys

import cairo
import gi

gi.require_version("Pango", "1.0")
gi.require_version("PangoCairo", "1.0")
gi.require_version("Rsvg", "2.0")
from gi.repository import Pango, PangoCairo, Rsvg

PT = 72 / 25.4  # points per mm
HERE = os.path.dirname(os.path.abspath(__file__))
LOGO = os.path.join(os.path.dirname(HERE), "assets", "logo-mark-light.svg")
FONT = "Google Sans Flex"
INK = (0.11, 0.13, 0.14)
SUB = (0.38, 0.42, 0.44)
LINE = (0.80, 0.83, 0.84)
TEAL = (0.0, 0.41, 0.44)  # the logo's own, so the page reads as lucid's on any theme

WORDS = {
    "title": "Your printer works",
    "lead": "If you can read this, it is printing well. Check the colours and the fine lines below.",
    "colour": "Colour",
    "theme": "Your theme",
    "greys": "Greys",
    "detail": "Fine detail",
    "lines": "Lines",
    "sizes": "Text sizes",
    "edges": "If all four corner marks show, the paper went in straight.",
    "printer": "Printer",
    "driver": "Driver",
    "connection": "Connection",
    "paper": "Paper",
    "made": "Made with Lucid",
    "cyan": "Cyan", "magenta": "Magenta", "yellow": "Yellow", "black": "Black",
    "red": "Red", "green": "Green", "blue": "Blue",
}


def rgb(hexstr):
    h = hexstr.lstrip("#")[-6:]
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def rrect(cr, x, y, w, h, r):
    r = min(r, w / 2, h / 2)
    cr.new_sub_path()
    cr.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    cr.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    cr.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    cr.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    cr.close_path()


def text(cr, s, x, y, size, weight=400, color=INK, width=None, align="left", one_line=False):
    lay = PangoCairo.create_layout(cr)
    # a variable font: the weight as an axis, so 450 or 640 are drawn as such
    fd = Pango.FontDescription.from_string(f"{FONT} @wght={weight}")
    fd.set_absolute_size(size * Pango.SCALE)
    lay.set_font_description(fd)
    if width:
        lay.set_width(int(width * Pango.SCALE))
        if one_line:
            lay.set_ellipsize(Pango.EllipsizeMode.END)
        else:
            lay.set_wrap(Pango.WrapMode.WORD_CHAR)
        lay.set_alignment({"left": Pango.Alignment.LEFT, "center": Pango.Alignment.CENTER, "right": Pango.Alignment.RIGHT}[align])
    lay.set_text(s, -1)
    cr.set_source_rgb(*color)
    cr.move_to(x, y)
    PangoCairo.show_layout(cr, lay)
    return lay.get_pixel_extents()[1].height


def card(cr, x, y, w, h, title):
    rrect(cr, x, y, w, h, 5 * PT)
    cr.set_source_rgb(*LINE)
    cr.set_line_width(0.6)
    cr.stroke()
    text(cr, title, x + 5 * PT, y + 4 * PT, 9.5, 650, TEAL)


def star(cr, cx, cy, r):
    # lucid's four-point sparkle
    k = 0.16
    cr.move_to(cx, cy - r)
    cr.curve_to(cx + r * k, cy - r * k, cx + r * k, cy - r * k, cx + r, cy)
    cr.curve_to(cx + r * k, cy + r * k, cx + r * k, cy + r * k, cx, cy + r)
    cr.curve_to(cx - r * k, cy + r * k, cx - r * k, cy + r * k, cx - r, cy)
    cr.curve_to(cx - r * k, cy - r * k, cx - r * k, cy - r * k, cx, cy - r)
    cr.close_path()


def render(path, size_mm=(215.9, 279.4), words=None, theme=None, info=None):
    w = dict(WORDS)
    w.update(words or {})
    theme = theme or []
    info = info or {}
    W, H = size_mm[0] * PT, size_mm[1] * PT
    surf = cairo.PDFSurface(path, W, H)
    cr = cairo.Context(surf)
    m = 16 * PT
    cw = W - 2 * m

    # corner marks, 6 mm in: whatever the printer can reach shows them
    cr.set_source_rgb(*SUB)
    cr.set_line_width(0.5)
    for cx, sx in ((6 * PT, 1), (W - 6 * PT, -1)):
        for cy, sy in ((6 * PT, 1), (H - 6 * PT, -1)):
            cr.move_to(cx, cy + sy * 6 * PT)
            cr.line_to(cx, cy)
            cr.line_to(cx + sx * 6 * PT, cy)
    cr.stroke()

    # ---- head
    y = m
    logo = 17 * PT
    if os.path.exists(LOGO):
        h = Rsvg.Handle.new_from_file(LOGO)
        v = Rsvg.Rectangle()
        v.x, v.y, v.width, v.height = m, y, logo, logo
        h.render_document(cr, v)
    text(cr, "Lucid", m + logo + 3 * PT, y + logo / 2 - 9, 14, 620, TEAL)
    text(cr, info.get("when") or datetime.datetime.now().strftime("%Y-%m-%d %H:%M"), m, y + logo / 2 - 7, 9.5, 450, SUB, cw, "right")
    y += logo + 7 * PT
    y += text(cr, w["title"], m, y, 26, 640) + 2 * PT
    y += text(cr, w["lead"], m, y, 11, 400, SUB, cw) + 7 * PT

    # ---- colour
    ch = 41 * PT
    card(cr, m, y, cw, ch, w["colour"])
    inks = [("#00AEEF", w["cyan"]), ("#EC008C", w["magenta"]), ("#FFF200", w["yellow"]), ("#000000", w["black"]),
            ("#ED1C24", w["red"]), ("#00A651", w["green"]), ("#2E3192", w["blue"])]
    sw = (cw - 10 * PT - 6 * 4 * PT) / 7
    for i, (hx, name) in enumerate(inks):
        sx = m + 5 * PT + i * (sw + 4 * PT)
        rrect(cr, sx, y + 12 * PT, sw, 17 * PT, 4 * PT)
        cr.set_source_rgb(*rgb(hx))
        cr.fill()
        text(cr, name, sx, y + 31 * PT, 8.5, 500, SUB, sw, "center")
    y += ch + 5 * PT

    # ---- the theme's own colours and a hue sweep, side by side
    half = (cw - 5 * PT) / 2
    th = 37 * PT
    card(cr, m, y, half, th, w["theme"])
    shown = theme[:5]
    if shown:
        d = min(15 * PT, (half - 10 * PT - (len(shown) - 1) * 4 * PT) / len(shown))
        for i, (hx, name) in enumerate(shown):
            cx = m + 5 * PT + i * (d + 4 * PT)
            # shapes as lucid draws them: circle, then rounder squares
            rrect(cr, cx, y + 12 * PT, d, d, d / 2 if i % 2 == 0 else d * 0.3)
            cr.set_source_rgb(*rgb(hx))
            cr.fill()
            text(cr, name, cx - 2 * PT, y + 14 * PT + d, 7.5, 500, SUB, d + 4 * PT, "center")
    gx = m + half + 5 * PT
    card(cr, gx, y, half, th, w["colour"] + " · 0–360°")
    g = cairo.LinearGradient(gx + 5 * PT, 0, gx + half - 5 * PT, 0)
    for i in range(7):
        r, gg, b = [max(0, min(1, abs((i / 6 * 6 + k) % 6 - 3) - 1)) for k in (0, 4, 2)]
        g.add_color_stop_rgb(i / 6, r, gg, b)
    rrect(cr, gx + 5 * PT, y + 12 * PT, half - 10 * PT, 9 * PT, 4.5 * PT)
    cr.set_source(g)
    cr.fill()
    g2 = cairo.LinearGradient(gx + 5 * PT, 0, gx + half - 5 * PT, 0)
    g2.add_color_stop_rgb(0, 1, 1, 1)
    g2.add_color_stop_rgb(1, 0, 0, 0)
    rrect(cr, gx + 5 * PT, y + 24 * PT, half - 10 * PT, 9 * PT, 4.5 * PT)
    cr.set_source(g2)
    cr.fill_preserve()
    cr.set_source_rgb(*LINE)
    cr.set_line_width(0.4)
    cr.stroke()
    y += th + 5 * PT

    # ---- greys, in tenths
    gh = 28 * PT
    card(cr, m, y, cw, gh, w["greys"])
    step = (cw - 10 * PT) / 11
    for i in range(11):
        sx = m + 5 * PT + i * step
        cr.rectangle(sx, y + 11 * PT, step - 1.2 * PT, 8 * PT)
        cr.set_source_rgb(1 - i / 10, 1 - i / 10, 1 - i / 10)
        cr.fill_preserve()
        cr.set_source_rgb(*LINE)
        cr.set_line_width(0.3)
        cr.stroke()
        text(cr, f"{i * 10}%", sx, y + 20.5 * PT, 7.5, 450, SUB, step - 1.2 * PT, "center")
    y += gh + 5 * PT

    # ---- fine detail: lines, circles, text sizes
    dh = 44 * PT
    card(cr, m, y, cw, dh, w["detail"])
    lx = m + 5 * PT
    text(cr, w["lines"], lx, y + 12 * PT, 8, 500, SUB)
    for i, lw in enumerate((0.1, 0.25, 0.5, 1.0, 2.0)):
        yy = y + 18 * PT + i * 5 * PT
        cr.move_to(lx, yy)
        cr.line_to(lx + 44 * PT, yy)
        cr.set_source_rgb(*INK)
        cr.set_line_width(lw)
        cr.stroke()
        text(cr, f"{lw} pt", lx + 47 * PT, yy - 4.5, 7, 450, SUB)
    ccx, ccy = m + cw * 0.47, y + 25 * PT
    for r in range(1, 9):
        cr.new_sub_path()
        cr.arc(ccx, ccy, r * 1.9 * PT, 0, 2 * math.pi)
        cr.set_source_rgb(*(TEAL if r % 2 else INK))
        cr.set_line_width(0.35)
        cr.stroke()
    star(cr, ccx, ccy, 4.5 * PT)
    cr.set_source_rgb(*TEAL)
    cr.fill()
    tx = m + cw * 0.66
    text(cr, w["sizes"], tx, y + 12 * PT, 8, 500, SUB)
    ty = y + 17 * PT
    for s in (6, 8, 10, 12, 14):
        text(cr, f"{s} pt  Aa Ññ 0123", tx, ty, s, 450)
        ty += s * 1.3
    y += dh + 5 * PT

    # ---- what printed it
    rows = [(w["printer"], info.get("printer", "")), (w["driver"], info.get("driver", "")),
            (w["connection"], info.get("connection", "")), (w["paper"], info.get("paper", ""))]
    rows = [r for r in rows if r[1]]
    ih = (11 + 6 * math.ceil(len(rows) / 2)) * PT
    if rows and y + ih < H - m - 4 * PT:
        card(cr, m, y, cw, ih, w["made"])
        colw = (cw - 10 * PT) / 2
        for i, (k, v) in enumerate(rows):
            rx = m + 5 * PT + (i % 2) * colw
            ry = y + 11 * PT + (i // 2) * 6 * PT
            text(cr, k, rx, ry, 8.5, 500, SUB)
            text(cr, v, rx + 22 * PT, ry, 8.5, 450, INK, colw - 24 * PT, one_line=True)

    text(cr, w["edges"], m, H - 13 * PT, 8, 450, SUB, cw, "center")
    surf.finish()


def selftest(path):
    render(path, words={}, theme=[("#3B82A3", "Primary"), ("#41885e", "Tertiary"), ("#3e3f83", "Secondary")],
           info={"printer": "Canon MG2500 series", "driver": "Canon MG2500 series - CUPS+Gutenprint v5.3.5",
                 "connection": "USB", "paper": "Letter"})
    assert os.path.getsize(path) > 2000
    with open(path, "rb") as f:
        assert f.read(5) == b"%PDF-"


if __name__ == "__main__":
    selftest(sys.argv[1] if len(sys.argv) > 1 else "/tmp/lucid-testpage.pdf")
    print("ok")
