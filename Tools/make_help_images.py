#!/usr/bin/env python3
"""Generate the illustrative diagrams embedded in the in-app Help window.

Every diagram is drawn procedurally with Pillow at 2x (1170 x 480 px, shown at
585 x 240 pt in the Help text view). Output goes to BondingMachine/Resources/Help/.
"""
import math
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "BondingMachine", "Resources", "Help")
W, H = 1170, 480

# Palette mirrors BMTheme.
BG0 = (11, 13, 16)
BG1 = (17, 20, 26)
PANEL = (24, 28, 34)
PANEL_HI = (31, 36, 44)
HAIR = (48, 55, 66)
TEXT = (232, 236, 242)
DIM = (138, 147, 160)
FAINT = (92, 100, 112)
AMBER = (255, 180, 84)
AMBER_DEEP = (224, 123, 26)
CYAN = (99, 216, 255)
GREEN = (91, 227, 155)
RED = (255, 95, 87)
ORANGE = (255, 138, 76)
VIOLET = (167, 139, 250)
GOLD = (232, 195, 106)
SILICON = (38, 49, 73)
SILICON_HI = (58, 74, 110)
PCB = (14, 42, 34)
PCB_HI = (24, 66, 52)

AVENIR = "/System/Library/Fonts/Avenir Next.ttc"
MENLO = "/System/Library/Fonts/Menlo.ttc"
_WEIGHTS = {"bold": 0, "demi": 2, "medium": 5, "regular": 7}
_font_cache = {}


def F(size, weight="medium", mono=False):
    key = (size, weight, mono)
    if key not in _font_cache:
        if mono:
            _font_cache[key] = ImageFont.truetype(MENLO, size, index=1 if weight in ("bold", "demi") else 0)
        else:
            _font_cache[key] = ImageFont.truetype(AVENIR, size, index=_WEIGHTS.get(weight, 5))
    return _font_cache[key]


def new_canvas():
    img = Image.new("RGB", (W, H), BG0)
    px = img.load()
    for y in range(H):
        for x in range(W):
            # Soft diagonal vignette so the cards read as glass on a dark bench.
            gx = x / (W - 1)
            gy = y / (H - 1)
            glow = max(0.0, 1.0 - math.hypot(gx - 0.16, gy - 0.0) * 1.35)
            r = int(BG0[0] + (BG1[0] - BG0[0]) * gy + 10 * glow)
            g = int(BG0[1] + (BG1[1] - BG0[1]) * gy + 7 * glow)
            b = int(BG0[2] + (BG1[2] - BG0[2]) * gy + 3 * glow)
            px[x, y] = (min(255, r), min(255, g), min(255, b))
    d = ImageDraw.Draw(img, "RGBA")
    for yy in range(16, H, 24):
        for xx in range(16, W, 24):
            d.point((xx, yy), fill=(255, 255, 255, 10))
    return img, d


_FALLBACK_CHARS = set("⌘⇧→✓⚠")


def T(d, x, y, s, size=20, color=TEXT, weight="medium", anchor="la", mono=False):
    if mono or not any(ch in _FALLBACK_CHARS for ch in s):
        d.text((x, y), s, font=F(size, weight, mono), fill=color + (255,), anchor=anchor)
        return
    # Avenir Next has no command/shift/arrow glyphs; draw those runs in Menlo.
    runs = []
    buf = ""
    buf_fb = None
    for ch in s:
        fb = ch in _FALLBACK_CHARS
        if buf and fb != buf_fb:
            runs.append((buf, buf_fb))
            buf = ""
        buf += ch
        buf_fb = fb
    if buf:
        runs.append((buf, buf_fb))
    widths = []
    for text, fb in runs:
        f = F(size - 1 if fb else size, "bold" if weight in ("bold", "demi") else weight, fb)
        widths.append(f.getlength(text))
    total = sum(widths)
    h_anchor = anchor[0]
    if h_anchor == "m":
        cx = x - total / 2.0
    elif h_anchor == "r":
        cx = x - total
    else:
        cx = x
    v_anchor = "l" + anchor[1]
    for (text, fb), w in zip(runs, widths):
        f = F(size - 1 if fb else size, "bold" if weight in ("bold", "demi") else weight, fb)
        d.text((cx, y), text, font=f, fill=color + (255,), anchor=v_anchor)
        cx += w


def tw(s, size=20, weight="medium", mono=False):
    return F(size, weight, mono).getlength(s)


def R(d, box, r=10, fill=None, outline=None, width=1):
    x0, y0, x1, y1 = box
    if fill is not None:
        d.rounded_rectangle((x0, y0, x1, y1), radius=r, fill=fill + (255,) if len(fill) == 3 else fill)
    if outline is not None:
        d.rounded_rectangle((x0, y0, x1, y1), radius=r, outline=outline + (255,) if len(outline) == 3 else outline, width=width)


def card(img, d, box, r=14, fill=PANEL, outline=HAIR, title=None, title_color=DIM, badge_no=None, title_x=None):
    R(d, box, r, fill=fill, outline=outline, width=2)
    if title:
        tx = box[0] + (title_x if title_x is not None else 34)
        T(d, tx, box[1] + 14, title, 17, title_color, "bold")
        d.line((box[0] + 18, box[1] + 38, box[2] - 18, box[1] + 38), fill=HAIR + (255,), width=1)
    if badge_no is not None:
        pin(d, box[0] + 2, box[1] + 2, badge_no)


def pin(d, x, y, n, r=16, color=AMBER, fg=BG0):
    d.ellipse((x - r - 3, y - r - 3, x + r + 3, y + r + 3), fill=BG0 + (255,))
    d.ellipse((x - r, y - r, x + r, y + r), fill=color + (255,))
    T(d, x, y - 1, str(n), 19, fg, "bold", anchor="mm")


def chip(d, x, y, text, fg=TEXT, bg=PANEL_HI, size=16, weight="bold", padx=11, h=26, outline=None, r=7):
    w = int(tw(text, size, weight)) + padx * 2
    R(d, (x, y, x + w, y + h), r, fill=bg, outline=outline, width=2)
    T(d, x + w / 2, y + h / 2 - 1, text, size, fg, weight, anchor="mm")
    return w


def led(d, x, y, color=GREEN, r=6):
    d.ellipse((x - r - 3, y - r - 3, x + r + 3, y + r + 3), fill=color + (40,))
    d.ellipse((x - r, y - r, x + r, y + r), fill=color + (255,))


def knob(d, cx, cy, r, frac=0.5, color=AMBER, label=None, value=None, size=16):
    d.ellipse((cx - r - 3, cy - r - 3, cx + r + 3, cy + r + 3), fill=(8, 10, 13, 255))
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(44, 50, 60, 255), outline=(84, 92, 104, 255), width=2)
    d.ellipse((cx - r + 6, cy - r + 6, cx + r - 6, cy + r - 6), fill=(26, 30, 37, 255))
    # Arc from -225 deg to 45 deg (270 degree sweep).
    start = 135
    sweep = 270 * max(0.0, min(1.0, frac))
    if sweep > 1:
        d.arc((cx - r + 3, cy - r + 3, cx + r - 3, cy + r - 3), start, start + sweep, fill=color + (255,), width=4)
    ang = math.radians(135 + 270 * frac)
    d.line((cx + math.cos(ang) * (r - 12), cy + math.sin(ang) * (r - 12),
            cx + math.cos(ang) * (r - 3), cy + math.sin(ang) * (r - 3)), fill=TEXT + (255,), width=4)
    if label:
        T(d, cx, cy + r + 8, label, size - 2, DIM, "bold", anchor="ma")
    if value:
        T(d, cx, cy + r + 24, value, size, TEXT, "demi", anchor="ma", mono=True)


def bezier(p0, p1, p2, n=40):
    pts = []
    for i in range(n + 1):
        t = i / n
        pts.append(((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0],
                    (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]))
    return pts


def dashed_line(d, p0, p1, color, width=2, dash=10, gap=7):
    x0, y0 = p0
    x1, y1 = p1
    dist = math.hypot(x1 - x0, y1 - y0)
    if dist < 1:
        return
    dx, dy = (x1 - x0) / dist, (y1 - y0) / dist
    pos = 0.0
    while pos < dist:
        end = min(dist, pos + dash)
        d.line((x0 + dx * pos, y0 + dy * pos, x0 + dx * end, y0 + dy * end), fill=color + (255,), width=width)
        pos = end + gap


def dashed_rect(d, box, color, width=2, dash=10, gap=7):
    x0, y0, x1, y1 = box
    dashed_line(d, (x0, y0), (x1, y0), color, width, dash, gap)
    dashed_line(d, (x1, y0), (x1, y1), color, width, dash, gap)
    dashed_line(d, (x1, y1), (x0, y1), color, width, dash, gap)
    dashed_line(d, (x0, y1), (x0, y0), color, width, dash, gap)


def dashed_rounded(d, box, r, color, width=2, dash=12, gap=8):
    """Dashed rounded rectangle traced as short segments around the perimeter."""
    x0, y0, x1, y1 = box
    pts = []
    corners = [(x1 - r, y0 + r, -90), (x1 - r, y1 - r, 0), (x0 + r, y1 - r, 90), (x0 + r, y0 + r, 180)]
    pts.extend([(x0 + r, y0), (x1 - r, y0)])
    for cx, cy, a0 in corners:
        for i in range(1, 9):
            a = math.radians(a0 + 90 * i / 8)
            pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    pts.append((x0, y0 + r))
    # Walk the polyline and emit dashes by arc length.
    carry = 0.0
    on = True
    for i in range(len(pts) - 1):
        ax, ay = pts[i]
        bx, by = pts[i + 1]
        seg = math.hypot(bx - ax, by - ay)
        if seg < 1e-6:
            continue
        ux, uy = (bx - ax) / seg, (by - ay) / seg
        pos = 0.0
        while pos < seg:
            limit = (dash if on else gap) - carry
            step = min(limit, seg - pos)
            if on:
                d.line((ax + ux * pos, ay + uy * pos, ax + ux * (pos + step), ay + uy * (pos + step)),
                       fill=color + (255,), width=width)
            pos += step
            carry += step
            if carry >= limit - 1e-6:
                carry = 0.0
                on = not on


def arrow(d, p0, p1, color=AMBER, width=3, head=11):
    ang = math.atan2(p1[1] - p0[1], p1[0] - p0[0])
    bx = p1[0] - math.cos(ang) * head
    by = p1[1] - math.sin(ang) * head
    d.line((p0[0], p0[1], bx, by), fill=color + (255,), width=width)
    left = (bx + math.cos(ang + math.pi / 2) * head * 0.55, by + math.sin(ang + math.pi / 2) * head * 0.55)
    right = (bx + math.cos(ang - math.pi / 2) * head * 0.55, by + math.sin(ang - math.pi / 2) * head * 0.55)
    d.polygon([p1, left, right], fill=color + (255,))


def bracket(d, box, color=AMBER, size=14, width=4, pad=6):
    x0, y0, x1, y1 = box[0] - pad, box[1] - pad, box[2] + pad, box[3] + pad
    for (cx, cy, sx, sy) in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)):
        d.line((cx, cy, cx + sx * size, cy), fill=color + (255,), width=width)
        d.line((cx, cy, cx, cy + sy * size), fill=color + (255,), width=width)


def check(d, cx, cy, r=11, color=GREEN):
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=color + (36,), outline=color + (255,), width=2)
    d.line((cx - r * 0.45, cy + 0.02 * r, cx - r * 0.08, cy + r * 0.4, cx + r * 0.5, cy - r * 0.35),
           fill=color + (255,), width=3, joint="curve")


def wire_loop(d, p0, p1, color=GOLD, width=3):
    mid = ((p0[0] + p1[0]) / 2, min(p0[1], p1[1]) - 26)
    d.line(bezier(p0, mid, p1), fill=color + (255,), width=width, joint="curve")


def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name)
    img.save(path, "PNG", optimize=True)
    print("wrote", path, os.path.getsize(path), "bytes")


def legend_bar(d, items, y=432, x=24, total_w=W - 48):
    """Bottom legend row of numbered pins + labels."""
    n = len(items)
    cell = total_w / n
    for i, label in enumerate(items):
        cx = x + i * cell
        pin(d, int(cx + 16), int(y + 12), i + 1, r=13)
        T(d, cx + 38, y + 12, label, 17, TEXT, "demi", anchor="lm")


# ---------------------------------------------------------------------------
# 1. Quick start
# ---------------------------------------------------------------------------

def draw_quickstart():
    img, d = new_canvas()
    steps = [
        ("POWER ON", "Press POWER or ⌘P.", "The bonder runs a short self-test", "then settles in STANDBY."),
        ("PULL VACUUM", "Flip VACUUM or ⌘⇧V.", "The pump passes 20 inHg in about", "two seconds; bonding interlocks below."),
        ("LOAD A DIE", "Pick a die in the rail, Load Sample.", "Vacuum and heater switch on together;", "wait for the stage to reach READY."),
        ("FIRST BOND", "Hold Space or HOLD TO BOND.", "The wedge lands on the bracketed", "chip pad; release after contact."),
        ("SECOND BOND", "Hold again on the line pad.", "Stitch modes add an in-between bond.", "The net closes with no fault."),
        ("INSPECT & COOL", "⌘3 for Inspection, ⌘4 for Cryostat.", "Pull-test and measure resistance;", "cool superconducting dies at ≥ 90 % yield."),
    ]
    cw, ch = 362, 186
    xs = [24, 404, 784]
    ys = [24, 226]
    glyph_cols = [AMBER, CYAN, VIOLET, AMBER, GREEN, ORANGE]
    for i, (title, line1, line2, line3) in enumerate(steps):
        col, row = i % 3, i // 3
        x0, y0 = xs[col], ys[row]
        box = (x0, y0, x0 + cw, y0 + ch)
        card(img, d, box, r=14, fill=PANEL, outline=HAIR)
        colr = glyph_cols[i]
        d.ellipse((x0 + 18, y0 + 18, x0 + 62, y0 + 62), fill=colr + (34,), outline=colr + (255,), width=2)
        T(d, x0 + 40, y0 + 39, str(i + 1), 24, colr, "bold", anchor="mm")
        T(d, x0 + 76, y0 + 24, title, 21, TEXT, "bold")
        T(d, x0 + 20, y0 + 80, line1, 17, colr, "demi")
        T(d, x0 + 20, y0 + 108, line2, 17, (200, 207, 217), "medium")
        T(d, x0 + 20, y0 + 132, line3, 17, (200, 207, 217), "medium")
        # Tiny step glyph in the top-right corner.
        gx, gy = x0 + cw - 46, y0 + 42
        if i == 0:
            d.ellipse((gx - 18, gy - 18, gx + 18, gy + 18), outline=colr + (255,), width=4)
            d.line((gx, gy - 18, gx, gy - 2), fill=colr + (255,), width=4)
        elif i == 1:
            d.arc((gx - 22, gy - 22, gx + 22, gy + 22), 180, 360, fill=colr + (255,), width=4)
            d.line((gx, gy, gx + 12, gy - 12), fill=colr + (255,), width=4)
            d.ellipse((gx - 5, gy + 14, gx + 5, gy + 24), fill=colr + (255,))
        elif i == 2:
            R(d, (gx - 22, gy - 18, gx + 22, gy + 18), 5, fill=SILICON, outline=colr, width=3)
            R(d, (gx - 10, gy - 8, gx + 10, gy + 8), 2, fill=colr)
        elif i == 3:
            d.polygon([(gx - 5, gy + 22), (gx + 5, gy + 22), (gx + 12, gy - 22), (gx - 12, gy - 22)], fill=colr + (255,))
            d.ellipse((gx - 12, gy + 12, gx + 12, gy + 30), fill=colr + (70,))
        elif i == 4:
            d.line(bezier((gx - 24, gy + 14), (gx, gy - 30), (gx + 24, gy + 14)), fill=colr + (255,), width=4, joint="curve")
            d.ellipse((gx - 28, gy + 10, gx - 18, gy + 20), fill=GOLD + (255,))
            d.ellipse((gx + 18, gy + 10, gx + 28, gy + 20), fill=GOLD + (255,))
        else:
            d.ellipse((gx - 20, gy - 20, gx + 20, gy + 20), outline=colr + (255,), width=4)
            d.line((gx + 12, gy + 12, gx + 26, gy + 26), fill=colr + (255,), width=5)
            d.line((gx - 9, gy, gx + 9, gy), fill=colr + (255,), width=3)
    save(img, "help-quickstart.png")


# ---------------------------------------------------------------------------
# 2. Bonder & microscope
# ---------------------------------------------------------------------------

def draw_bonder():
    img, d = new_canvas()
    # Microscope viewport
    mbox = (24, 24, 724, 356)
    card(img, d, mbox, r=14, fill=(15, 18, 23), outline=HAIR)
    d.rectangle((25, 39, 723, 355), fill=(15, 18, 23, 0))
    # HUD
    led(d, 46, 46, GREEN, 5)
    T(d, 60, 46, "CAM 1 · LIVE", 17, GREEN, "bold", anchor="lm")
    T(d, 170, 46, "45×", 16, DIM, "demi", anchor="lm")
    T(d, 706, 46, "SQ-01 · AL-25-SC · RING ON", 15, DIM, "medium", anchor="rm")
    # Die + carrier
    R(d, (74, 86, 416, 316), 8, fill=(20, 28, 44), outline=(58, 74, 110), width=2)
    R(d, (74, 86, 416, 316), 8, fill=None, outline=SILICON_HI, width=2)
    T(d, 92, 98, "SQ-01 DIE", 14, (120, 136, 168), "bold")
    # Carrier region
    R(d, (444, 86, 706, 316), 8, fill=(14, 30, 25), outline=(30, 64, 52), width=2)
    T(d, 460, 98, "CARRIER", 14, (96, 150, 126), "bold")
    pad_w, pad_h = 54, 34
    chip_x = [100, 186, 272]
    line_x = [478, 566, 654]
    rows = [128, 186, 244]
    active = (1, 1)  # col, row -> chip pad
    for r, y in enumerate(rows):
        for c in range(3):
            cx = chip_x[c]
            lx = line_x[c]
            # route from chip pad to line pad
            p0 = (cx + pad_w, y + pad_h / 2)
            p1 = (lx, y + pad_h / 2)
            mid = ((p0[0] + p1[0]) / 2, y + pad_h / 2 - 18)
            wire = bezier(p0, mid, p1, 36)
            if (c, r) == active:
                d.line(wire, fill=GOLD + (255,), width=4, joint="curve")
            else:
                d.line(wire, fill=(150, 128, 74, 255), width=3, joint="curve")
            # stitch pad on carrier edge
            sx = 446
            R(d, (sx, y + 8, sx + 18, y + pad_h - 8), 3, fill=(150, 122, 60) if (c, r) != active else GOLD)
            # chip pad
            is_active = (c, r) == active
            R(d, (cx, y, cx + pad_w, y + pad_h), 4, fill=(122, 98, 54) if not is_active else (188, 142, 66),
              outline=(206, 166, 92) if not is_active else AMBER, width=2)
            # line pad
            R(d, (lx, y, lx + 46, y + pad_h), 4, fill=(122, 98, 54) if not is_active else (188, 142, 66),
              outline=(206, 166, 92) if not is_active else AMBER, width=2)
    # Active brackets + wedge tool
    ax = chip_x[active[0]]
    ay = rows[active[1]]
    abox = (ax, ay, ax + pad_w, ay + pad_h)
    bracket(d, abox, AMBER, 15, 4, 6)
    # Wedge tool descending onto active pad
    tipx = ax + pad_w / 2
    d.polygon([(tipx - 7, ay + 4), (tipx + 7, ay + 4), (tipx + 18, 66), (tipx - 18, 66)], fill=(214, 220, 228, 255))
    d.line((tipx - 7, ay + 4, tipx - 18, 66), fill=(120, 128, 140, 255), width=2)
    d.line((tipx + 7, ay + 4, tipx + 18, 66), fill=(120, 128, 140, 255), width=2)
    d.line((tipx, 68, tipx, ay - 6), fill=(214, 220, 228, 255), width=4)
    # bond flash
    d.ellipse((tipx - 16, ay - 10, tipx + 16, ay + 20), fill=AMBER + (70,))
    d.ellipse((tipx - 7, ay - 2, tipx + 7, ay + 12), fill=AMBER + (255,))
    # active label
    chip(d, ax + pad_w + 26, ay - 34, "Q2.RO · ACTIVE", BG0, AMBER, 15, "bold", 10, 24, outline=AMBER)
    pin(d, 50, 74, 1, r=14)
    pin(d, tipx + 40, 82, 2, r=14)
    # scale bar + step readout
    d.line((46, 322, 126, 322), fill=TEXT + (255,), width=3)
    d.line((46, 316, 46, 328), fill=TEXT + (255,), width=3)
    d.line((126, 316, 126, 328), fill=TEXT + (255,), width=3)
    T(d, 136, 322, "2 mm", 15, DIM, "demi", anchor="lm")
    chip(d, 196, 308, "ULTRASONIC ON · 0.55 W · 45 ms · 45 g", AMBER, (46, 32, 12), 15, "bold", 12, 28, outline=AMBER)
    T(d, 704, 322, "X +0.42  Y −0.18 mm", 15, DIM, "medium", anchor="rm", mono=True)

    # Console strip
    cbox = (740, 24, 1146, 356)
    card(img, d, cbox, r=14, fill=PANEL, outline=HAIR, title="BOND CONSOLE")
    pin(d, 760, 44, 4, r=14)
    knob(d, 792, 98, 22, 0.55, AMBER, "P", "0.55 W", 15)
    knob(d, 868, 98, 22, 0.42, AMBER, "T", "45 ms", 15)
    knob(d, 944, 98, 22, 0.38, AMBER, "F", "45 g", 15)
    chip(d, 1004, 82, "U/S TEST", TEXT, PANEL_HI, 14, "bold", 9, 24, outline=HAIR)
    chip(d, 1004, 114, "LOW 1 W", AMBER, (46, 32, 12), 14, "bold", 9, 24, outline=AMBER)
    T(d, 758, 172, "STAGE", 14, DIM, "bold")
    knob(d, 792, 212, 17, 0.5, ORANGE, None, None)
    T(d, 820, 199, "120 °C", 18, TEXT, "bold", mono=True)
    T(d, 820, 217, "26.4 inHg", 15, CYAN, "demi", mono=True)
    chip(d, 950, 184, "HEATER ON", GREEN, (14, 40, 28), 14, "bold", 9, 24, outline=GREEN)
    chip(d, 950, 214, "VAC ON", GREEN, (14, 40, 28), 14, "bold", 9, 24, outline=GREEN)
    # lever + abort
    R(d, (756, 246, 1020, 296), 9, fill=AMBER, outline=AMBER)
    T(d, 888, 270, "HOLD TO BOND", 20, BG0, "bold", anchor="mm")
    R(d, (1032, 246, 1130, 296), 9, fill=(40, 20, 20), outline=RED, width=2)
    T(d, 1081, 270, "ABORT", 18, RED, "bold", anchor="mm")
    pin(d, 1024, 242, 5, r=14)
    # fault lamps
    names = ["WIRE", "BOND", "VAC", "TEMP", "TOOL", "E-STOP"]
    for i, nm in enumerate(names):
        x = 768 + i * 62
        led(d, x, 322, GREEN if i < 4 else FAINT, 5)
        T(d, x + 11, 322, nm, 12, DIM, "bold", anchor="lm")

    # Run log
    lbox = (24, 372, 724, 456)
    card(img, d, lbox, r=12, fill=PANEL, outline=HAIR)
    pin(d, 38, 388, 3, r=13)
    T(d, 62, 384, "RUN LOG", 15, AMBER, "bold")
    led(d, 58, 412, GREEN, 4)
    T(d, 72, 412, "Q3.FLUX · Net closed · 2 bonds · 13.2 gf · 75.8 mΩ · A", 15, (205, 212, 222), "medium", anchor="lm", mono=True)
    led(d, 58, 436, AMBER, 4)
    T(d, 72, 436, "Q2.DRV · Net closed · 2 bonds · 11.5 gf · 77.8 mΩ · B", 15, (150, 158, 172), "medium", anchor="lm", mono=True)

    # Focus mode card
    fbox = (740, 372, 1146, 456)
    card(img, d, fbox, r=12, fill=PANEL, outline=HAIR)
    pin(d, 758, 388, 6, r=13)
    T(d, 782, 378, "FOCUS MODE", 15, AMBER, "bold")
    chip(d, 900, 376, "F", AMBER, (46, 32, 12), 14, "bold", 9, 24, outline=AMBER)
    chip(d, 932, 376, "⌘⇧F", AMBER, (46, 32, 12), 14, "bold", 9, 24, outline=AMBER)
    T(d, 782, 408, "Full-bleed microscope + net filmstrip", 15, (200, 207, 217), "medium")
    T(d, 782, 430, "Esc or F returns to the console", 15, DIM, "medium")
    save(img, "help-bonder.png")


# ---------------------------------------------------------------------------
# 3. Machine parts & viewport controls
# ---------------------------------------------------------------------------

def draw_machine():
    img, d = new_canvas()
    # Stage floor glow
    d.ellipse((90, 360, 690, 440), fill=(30, 36, 46, 255))
    d.ellipse((150, 378, 630, 424), fill=(10, 12, 15, 255))
    # Plinth
    d.polygon([(132, 356), (612, 356), (566, 326), (178, 326)], fill=(44, 51, 62, 255))
    d.polygon([(132, 356), (612, 356), (612, 404), (132, 404)], fill=(28, 33, 41, 255))
    d.line((132, 356, 612, 356), fill=(70, 80, 94, 255), width=2)
    d.rectangle((156, 368, 588, 392), fill=(20, 24, 30, 255), outline=(56, 64, 76, 255), width=1)
    T(d, 372, 380, "BONDING MACHINE · BM-01", 15, (150, 160, 174), "bold", anchor="mm")
    # Rear tower
    d.polygon([(470, 100), (560, 100), (560, 344), (470, 344)], fill=(36, 42, 52, 255))
    d.polygon([(560, 100), (586, 84), (586, 322), (560, 344)], fill=(22, 26, 32, 255))
    d.polygon([(470, 100), (496, 84), (586, 84), (560, 100)], fill=(58, 67, 80, 255))
    # X-Y stage
    d.polygon([(246, 300), (466, 300), (506, 268), (286, 268)], fill=(74, 84, 98, 255))
    d.polygon([(246, 300), (466, 300), (466, 334), (246, 334)], fill=(44, 51, 62, 255))
    d.polygon([(466, 300), (506, 268), (506, 298), (466, 334)], fill=(30, 35, 43, 255))
    d.line((246, 300, 466, 300), fill=(104, 116, 134, 255), width=2)
    # sample die + carrier on the stage
    d.polygon([(300, 284), (412, 284), (436, 264), (324, 264)], fill=(14, 42, 34, 255))
    d.polygon([(334, 278), (396, 278), (412, 266), (350, 266)], fill=SILICON + (255,), outline=(96, 116, 160, 255))
    for i in range(3):
        d.rectangle((344 + i * 18, 270, 356 + i * 18, 274), fill=GOLD + (255,))
    # Bond head
    R(d, (366, 126, 528, 200), 10, fill=(58, 67, 80), outline=(96, 108, 126), width=2)
    d.rectangle((380, 140, 470, 186), fill=(26, 31, 39, 255), outline=(72, 82, 96, 255))
    T(d, 425, 163, "BOND HEAD", 13, (150, 162, 178), "bold", anchor="mm")
    # Transducer (horizontal barrel with rings)
    R(d, (268, 142, 384, 184), 18, fill=(88, 98, 114), outline=(128, 140, 158), width=2)
    for i in range(4):
        x = 292 + i * 20
        d.line((x, 144, x, 182), fill=(48, 56, 68, 255), width=3)
    d.ellipse((264, 148, 280, 178), fill=(170, 180, 194, 255))
    # Wedge tool + wire
    d.polygon([(318, 184), (346, 184), (338, 260), (326, 260)], fill=(212, 219, 228, 255))
    d.line((318, 184, 326, 260), fill=(118, 126, 138, 255), width=2)
    d.line((346, 184, 338, 260), fill=(118, 126, 138, 255), width=2)
    d.line((332, 260, 332, 268), fill=GOLD + (255,), width=3)
    d.ellipse((322, 262, 342, 280), fill=AMBER + (70,))
    # Wire spool on top of the tower
    scx, scy = 506, 70
    d.ellipse((scx - 42, scy - 42, scx + 42, scy + 42), fill=(72, 80, 92, 255), outline=(118, 128, 142, 255), width=3)
    d.ellipse((scx - 28, scy - 28, scx + 28, scy + 28), fill=GOLD + (255,))
    d.ellipse((scx - 14, scy - 14, scx + 14, scy + 14), fill=(40, 46, 56, 255), outline=(118, 128, 142, 255), width=2)
    # wire from spool down to wedge
    d.line(bezier((scx - 30, scy + 26), (430, 96), (346, 150), 24), fill=GOLD + (255,), width=3, joint="curve")
    # Stereo microscope on the left
    R(d, (92, 118, 232, 156), 8, fill=(58, 67, 80), outline=(100, 112, 130), width=2)
    d.polygon([(104, 120), (132, 120), (96, 56), (76, 62)], fill=(72, 82, 96, 255), outline=(118, 128, 142, 255))
    d.polygon([(150, 120), (178, 120), (142, 56), (122, 62)], fill=(72, 82, 96, 255), outline=(118, 128, 142, 255))
    d.line((88, 62, 72, 54), fill=(170, 180, 194, 255), width=8)
    d.line((134, 62, 118, 54), fill=(170, 180, 194, 255), width=8)
    R(d, (148, 156, 190, 224), 8, fill=(44, 51, 62), outline=(96, 108, 126), width=2)
    d.ellipse((148, 214, 190, 234), fill=(26, 31, 39, 255), outline=(96, 108, 126, 255), width=2)
    d.polygon([(156, 234), (184, 234), (206, 280), (140, 280)], fill=CYAN + (26,))

    # Callout labels (pin + label chip + leader line)
    def callout(no, x, y, label, target, col=AMBER, align="left"):
        w = tw(label, 16, "bold")
        if align == "right":
            x0 = x - w - 34
        else:
            x0 = x
        box = (x0, y - 15, x0 + w + 42, y + 15)
        d.line((target[0], target[1], box[0] + 14 if target[0] < box[0] else box[2] - 14, y), fill=col + (170,), width=2)
        d.ellipse((target[0] - 5, target[1] - 5, target[0] + 5, target[1] + 5), fill=col + (255,))
        R(d, box, 15, fill=(13, 16, 20), outline=col, width=2)
        pin(d, box[0] + 15, y, no, r=12, color=col)
        T(d, box[0] + 34, y - 1, label, 16, TEXT, "bold", anchor="lm")

    callout(6, 24, 46, "STEREO MICROSCOPE", (150, 86))
    callout(4, 610, 52, "WIRE SPOOL", (548, 68))
    callout(1, 610, 132, "BOND HEAD", (526, 160))
    callout(5, 24, 244, "TRANSDUCER", (280, 168))
    callout(2, 24, 318, "WEDGE TOOL", (326, 250))
    callout(3, 560, 376, "X–Y STAGE", (462, 316))

    # Viewport controls panel
    vbox = (760, 24, 1146, 456)
    card(img, d, vbox, r=14, fill=PANEL, outline=HAIR, title="3D VIEWPORT CONTROLS", title_x=18)
    # Mini control row
    bx = 784
    for label, w, col in (("−", 46, HAIR), ("+", 46, HAIR), ("FOCUS", 96, AMBER)):
        R(d, (bx, 80, bx + w, 112), 8, fill=PANEL_HI if col != AMBER else (46, 32, 12), outline=col, width=2)
        T(d, bx + w / 2, 95, label, 18, TEXT if col != AMBER else AMBER, "bold", anchor="mm")
        bx += w + 10
    rows = [
        ("DRAG", "orbit the machine model"),
        ("SCROLL / ±", "zoom in and out"),
        ("DOUBLE-CLICK", "reset the camera"),
        ("CLICK CALLOUT", "open that part's explanation"),
        ("× / EMPTY SPACE", "close the part panel"),
    ]
    y = 134
    for key, text in rows:
        T(d, 786, y, key, 15, AMBER, "bold")
        T(d, 786, y + 18, text, 16, (205, 212, 222), "medium")
        y += 48
    d.line((782, 380, 1124, 380), fill=HAIR + (255,), width=1)
    T(d, 786, 392, "PRESETS", 14, DIM, "bold")
    px = 786
    for label, fg, bg, oc in (("HERO", AMBER, (46, 32, 12), AMBER), ("OPERATOR", TEXT, PANEL_HI, HAIR),
                              ("STAGE", TEXT, PANEL_HI, HAIR), ("TOP", TEXT, PANEL_HI, HAIR)):
        px += chip(d, px, 412, label, fg, bg, 13, "bold", 8, 24, outline=oc) + 7
    save(img, "help-machine.png")


# ---------------------------------------------------------------------------
# 4. Inspection
# ---------------------------------------------------------------------------

def draw_inspection():
    img, d = new_canvas()
    # Column 1: yield + table
    ybox = (24, 24, 360, 170)
    card(img, d, ybox, r=14, fill=PANEL, outline=HAIR, title="YIELD & GRADES")
    pin(d, 42, 42, 1, r=14)
    # donut
    cx, cy, r = 92, 110, 38
    d.arc((cx - r, cy - r, cx + r, cy + r), 0, 360, fill=(44, 50, 60, 255), width=11)
    d.arc((cx - r, cy - r, cx + r, cy + r), -90, -90 + 360 * 0.944, fill=GREEN + (255,), width=11)
    T(d, cx, cy - 4, "94.4%", 17, TEXT, "bold", anchor="mm")
    T(d, cx, cy + 13, "YIELD", 10, DIM, "bold", anchor="mm")
    grades = [("A", 17, GREEN), ("B", 1, AMBER), ("C", 0, ORANGE), ("D", 0, RED), ("F", 0, RED)]
    for i, (g, n, col) in enumerate(grades):
        y = 78 + i * 17
        T(d, 158, y, g, 15, col, "bold", anchor="lm")
        d.rounded_rectangle((176, y - 4, 316, y + 4), radius=4, fill=(40, 46, 56, 255))
        if n:
            d.rounded_rectangle((176, y - 4, 176 + int(140 * n / 18.0), y + 4), radius=4, fill=col + (255,))
        T(d, 346, y, str(n), 15, TEXT, "bold", anchor="rm", mono=True)

    tbox = (24, 184, 360, 456)
    card(img, d, tbox, r=14, fill=PANEL, outline=HAIR, title="BOND TABLE")
    pin(d, 42, 202, 4, r=14)
    fx = 42
    for label, active in (("ALL", False), ("A", False), ("B", True), ("ISSUES", False)):
        w = chip(d, fx, 232, label, BG0 if active else TEXT, AMBER if active else PANEL_HI, 14, "bold", 9, 24,
                 outline=AMBER if active else HAIR)
        fx += w + 6
    trows = [("Q3.FLUX", "A", "13.2 gf", "75.8 mΩ"), ("Q3.RO", "A", "13.2 gf", "75.6 mΩ"),
             ("Q2.DRV", "B", "11.5 gf", "77.8 mΩ"), ("Q2.FLUX", "A", "13.2 gf", "75.8 mΩ"),
             ("BUS.A", "—", "open", "—")]
    for i, (net, g, s, res) in enumerate(trows):
        y = 270 + i * 34
        if i == 2:
            R(d, (36, y - 15, 348, y + 15), 6, fill=(46, 36, 18), outline=AMBER, width=2)
            d.rectangle((36, y - 15, 40, y + 15), fill=AMBER + (255,))
        T(d, 48, y, net, 15, TEXT, "bold", anchor="lm", mono=True)
        T(d, 160, y, g, 15, GREEN if g == "A" else (AMBER if g == "B" else FAINT), "bold", anchor="lm")
        T(d, 196, y, s, 15, (190, 198, 210), "medium", anchor="lm", mono=True)
        T(d, 340, y, res, 15, DIM, "medium", anchor="rm", mono=True)

    # Column 2: bond map + detail
    mbox = (376, 24, 746, 256)
    card(img, d, mbox, r=14, fill=(15, 18, 23), outline=HAIR, title="BOND MAP")
    pin(d, 394, 42, 2, r=14)
    T(d, 728, 34, "click a pad to select", 14, DIM, "medium", anchor="ra")
    R(d, (408, 78, 610, 236), 7, fill=(20, 28, 44), outline=SILICON_HI, width=2)
    R(d, (628, 78, 722, 236), 7, fill=(14, 30, 25), outline=(30, 64, 52), width=2)
    for r in range(3):
        for c in range(3):
            px, py = 424 + c * 58, 94 + r * 44
            lx, ly = 640, 94 + r * 44
            d.line((px + 36, py + 13, lx, ly + 13), fill=(150, 128, 74, 255), width=2)
            R(d, (px, py, px + 36, py + 26), 3, fill=(122, 98, 54), outline=(206, 166, 92), width=1)
            R(d, (lx, ly, lx + 38, ly + 26), 3, fill=(122, 98, 54), outline=(206, 166, 92), width=1)
    # selected pad = row 1 col 1 chip pad
    sel = (424 + 58, 94 + 44, 424 + 58 + 36, 94 + 44 + 26)
    R(d, sel, 3, fill=(188, 142, 66), outline=AMBER, width=2)
    bracket(d, sel, AMBER, 9, 3, 4)
    T(d, 652, 222, "CARRIER", 12, (96, 150, 126), "bold")
    T(d, 424, 222, "DIE", 12, (120, 136, 168), "bold")

    dbox = (376, 270, 746, 456)
    card(img, d, dbox, r=14, fill=PANEL, outline=HAIR, title="BOND DETAIL · Q2.DRV")
    pin(d, 394, 288, 5, r=14)
    chip(d, 588, 282, "GRADE B", AMBER, (46, 32, 12), 14, "bold", 10, 24, outline=AMBER)
    chip(d, 672, 282, "NO DEFECT", GREEN, (14, 40, 28), 14, "bold", 10, 24, outline=GREEN)
    scores = [("POWER", 0.82, AMBER), ("TIME", 0.78, AMBER), ("FORCE", 0.74, AMBER),
              ("STAGE", 0.96, GREEN), ("STRENGTH", 0.72, AMBER), ("CONTACT", 0.88, GREEN)]
    for i, (label, v, col) in enumerate(scores):
        y = 316 + i * 21
        T(d, 404, y, label, 13, DIM, "bold", anchor="lm")
        d.rounded_rectangle((486, y - 4, 668, y + 4), radius=4, fill=(40, 46, 56, 255))
        d.rounded_rectangle((486, y - 4, 486 + int(182 * v), y + 4), radius=4, fill=col + (255,))
        T(d, 730, y, "%.2f" % v, 14, TEXT, "demi", anchor="rm", mono=True)

    # Column 3: continuity, actions, gallery
    cbox = (762, 24, 1146, 160)
    card(img, d, cbox, r=14, fill=PANEL, outline=HAIR, title="NET CONTINUITY")
    pin(d, 780, 42, 3, r=14)
    rows = [("Q3.FLUX", "CLOSED", "75.8 mΩ", GREEN), ("Q2.DRV", "CLOSED", "77.8 mΩ", GREEN),
            ("BUS.A", "OPEN", "—", AMBER)]
    for i, (net, state, res, col) in enumerate(rows):
        y = 80 + i * 24
        led(d, 790, y, col, 4)
        T(d, 804, y, net, 15, TEXT, "bold", anchor="lm", mono=True)
        T(d, 900, y, state, 14, col, "bold", anchor="lm")
        T(d, 1128, y, res, 15, DIM, "medium", anchor="rm", mono=True)

    abox = (762, 174, 1146, 276)
    card(img, d, abox, r=14, fill=PANEL, outline=HAIR, title="BOND CHECKS")
    pin(d, 780, 192, 6, r=14)
    R(d, (782, 216, 898, 254), 8, fill=AMBER, outline=AMBER)
    T(d, 840, 235, "PULL TEST", 17, BG0, "bold", anchor="mm")
    R(d, (908, 216, 1022, 254), 8, fill=PANEL_HI, outline=HAIR, width=2)
    T(d, 965, 235, "MEASURE R", 16, TEXT, "bold", anchor="mm")
    R(d, (1032, 216, 1130, 254), 8, fill=PANEL_HI, outline=HAIR, width=2)
    T(d, 1081, 235, "EXPORT CSV", 15, TEXT, "bold", anchor="mm")
    T(d, 784, 263, "Pull pass ≥ 5.0 gf · destructive · one test per bond", 13, DIM, "medium")

    gbox = (762, 290, 1146, 456)
    card(img, d, gbox, r=14, fill=PANEL, outline=HAIR, title="DEFECT GALLERY", title_x=18)
    tiles = [("NON-STICK", AMBER), ("WEAK HEEL", AMBER), ("PAD CRATER", RED),
             ("WIRE BREAK", CYAN), ("BOND LIFT", ORANGE), ("SHORT TAIL", VIOLET)]
    for i, (label, col) in enumerate(tiles):
        col_i, row_i = i % 3, i // 3
        x = 778 + col_i * 121
        y = 334 + row_i * 58
        R(d, (x, y, x + 114, y + 46), 7, fill=(20, 24, 30), outline=HAIR, width=1)
        d.ellipse((x + 9, y + 14, x + 27, y + 32), fill=col + (70,), outline=col + (255,), width=2)
        T(d, x + 34, y + 23, label, 12, TEXT, "bold", anchor="lm")
    save(img, "help-inspection.png")


# ---------------------------------------------------------------------------
# 5. Cryostat
# ---------------------------------------------------------------------------

def draw_cryostat():
    img, d = new_canvas()
    # Interlock card
    ibox = (24, 24, 356, 252)
    card(img, d, ibox, r=14, fill=PANEL, outline=HAIR, title="CRYOSTAT INTERLOCK")
    pin(d, 42, 42, 1, r=14)
    gates = [("Superconducting die", "SQ-01"), ("All nets closed", "12 / 12"), ("No active faults", "0"),
             ("Yield at least 90 %", "94.4 %"), ("Powered and idle", "READY")]
    for i, (label, val) in enumerate(gates):
        y = 86 + i * 26
        check(d, 46, y, 9)
        T(d, 64, y, label, 15, (210, 217, 227), "medium", anchor="lm")
        T(d, 340, y, val, 15, GREEN, "bold", anchor="rm", mono=True)
    R(d, (40, 216, 340, 242), 7, fill=(14, 40, 28), outline=GREEN, width=2)
    T(d, 190, 229, "COOLDOWN ENABLED", 15, GREEN, "bold", anchor="mm")

    # Cooldown card
    cbox = (24, 266, 356, 456)
    card(img, d, cbox, r=14, fill=PANEL, outline=HAIR, title="COOLDOWN")
    pin(d, 42, 284, 2, r=14)
    R(d, (40, 308, 186, 346), 8, fill=AMBER, outline=AMBER)
    T(d, 113, 327, "FAST COOL", 17, BG0, "bold", anchor="mm")
    R(d, (196, 308, 340, 346), 8, fill=PANEL_HI, outline=HAIR, width=2)
    T(d, 268, 327, "STOP COOLING", 15, TEXT, "bold", anchor="mm")
    T(d, 42, 368, "TARGET", 13, DIM, "bold")
    T(d, 42, 386, "0.02 K · base", 18, TEXT, "bold", mono=True)
    T(d, 42, 414, "Steps 300 K → 77 K → 4.2 K → base", 14, DIM, "medium")

    # R(T) plot card
    pbox = (372, 24, 774, 456)
    card(img, d, pbox, r=14, fill=(15, 18, 23), outline=HAIR, title="R vs T · RECORDED COOLDOWN")
    pin(d, 390, 42, 3, r=14)
    px0, py0, px1, py1 = 418, 86, 744, 356
    # grid
    for i in range(5):
        gy = py0 + (py1 - py0) * i / 4.0
        d.line((px0, gy, px1, gy), fill=(34, 40, 50, 255), width=1)
    for i in range(5):
        gx = px0 + (px1 - px0) * i / 4.0
        d.line((gx, py0, gx, py1), fill=(34, 40, 50, 255), width=1)
    d.line((px0, py1, px1, py1), fill=(96, 106, 120, 255), width=2)
    d.line((px0, py0, px0, py1), fill=(96, 106, 120, 255), width=2)
    T(d, px0 - 8, py0 + 4, "R", 15, DIM, "bold", anchor="ra")
    T(d, px1, py0 + 4, "T (K) · log scale", 13, FAINT, "bold", anchor="ra")
    # ticks
    for frac, label in ((0.0, "300 K"), (0.48, "77 K"), (0.74, "4.2 K"), (1.0, "base")):
        tx = px0 + (px1 - px0) * frac
        d.line((tx, py1, tx, py1 + 6), fill=(120, 130, 144, 255), width=2)
        T(d, tx, py1 + 14, label, 13, DIM, "medium", anchor="ma" if frac < 1 else "ra")
    # R(T) curve: flat normal state, drop at Tc, residual
    def r_of_t(x):
        t = (x - px0) / (px1 - px0)  # 0..1 across 300K -> base
        if t < 0.58:
            return 0.94 - 0.06 * (t / 0.58)
        if t < 0.70:
            k = (t - 0.58) / 0.12
            k = k * k * (3 - 2 * k)
            return 0.88 - 0.66 * k
        return 0.22 + 0.02 * math.exp(-(t - 0.70) * 18)

    pts = [(x, py0 + (py1 - py0) * (1 - r_of_t(x)) * 0.92 + 8) for x in range(px0, px1 + 1, 2)]
    d.line(pts, fill=CYAN + (255,), width=4, joint="curve")
    # Tc marker
    tcx = px0 + (px1 - px0) * 0.62
    dashed_line(d, (tcx, py0 + 14), (tcx, py1), AMBER, 2, 8, 6)
    chip(d, int(tcx - 26), py0 + 8, "Tc", BG0, AMBER, 14, "bold", 8, 22, outline=AMBER)
    T(d, px0 + 12, py0 + 50, "normal state", 14, DIM, "medium")
    chip(d, px0 + 190, int(py1 - 70), "superconducting · R ≈ 0", BG0, CYAN, 14, "bold", 10, 24, outline=CYAN)
    # cross-section inset
    ix0, iy0, ix1, iy1 = 410, 396, 736, 444
    R(d, (ix0, iy0, ix1, iy1), 8, fill=PANEL, outline=HAIR)
    R(d, (ix0 + 10, iy0 + 9, ix0 + 72, iy1 - 9), 5, fill=(44, 51, 62), outline=(96, 108, 126), width=2)
    T(d, ix0 + 41, (iy0 + iy1) / 2 - 1, "PUCK", 11, (170, 180, 194), "bold", anchor="mm")
    for k in range(4):
        yy = iy0 + 14 + k * 6
        d.line((ix0 + 72, yy, ix0 + 148, yy), fill=AMBER + (255,), width=2)
    d.line((ix0 + 72, iy1 - 12, ix0 + 148, iy1 - 12), fill=ORANGE + (255,), width=3)
    T(d, ix0 + 158, iy0 + 12, "4-wire leads", 13, AMBER, "demi")
    T(d, ix0 + 158, iy0 + 28, "1550 nm fibre", 13, ORANGE, "demi")

    # Experiment card
    ebox = (790, 24, 1146, 456)
    card(img, d, ebox, r=14, fill=PANEL, outline=HAIR, title="LIGHT–MATTER EXPERIMENT")
    pin(d, 808, 42, 4, r=14)
    knob(d, 836, 108, 22, 0.3, CYAN, "OPTICAL", "25 nW", 14)
    knob(d, 920, 108, 22, 0.4, VIOLET, "BIAS", "8 µA", 14)
    R(d, (962, 82, 1128, 126), 8, fill=PANEL_HI, outline=HAIR, width=2)
    T(d, 974, 90, "INTEGRATION", 12, DIM, "bold")
    T(d, 974, 106, "10 s", 18, TEXT, "bold", mono=True)
    pin(d, 1128, 82, 5, r=13)
    R(d, (806, 156, 1130, 194), 8, fill=AMBER, outline=AMBER)
    T(d, 968, 175, "RUN EXPERIMENT", 19, BG0, "bold", anchor="mm")
    # plot
    R(d, (806, 208, 1130, 440), 10, fill=(15, 18, 23), outline=HAIR)
    T(d, 820, 220, "SQ-01 · |S21| transmission", 14, DIM, "bold")
    gx0, gy0, gx1, gy1 = 826, 250, 1112, 372
    d.line((gx0, gy1, gx1, gy1), fill=(96, 106, 120, 255), width=2)
    d.line((gx0, gy0, gx0, gy1), fill=(96, 106, 120, 255), width=2)
    T(d, gx1, gy1 + 12, "probe frequency", 12, FAINT, "medium", anchor="ra")

    def dip(cx, depth, w=30):
        pts2 = []
        for x in range(gx0, gx1 + 1, 2):
            y = gy0 + 42 + 46 * math.exp(-((x - cx) / w) ** 2) * depth
            pts2.append((x, y))
        return pts2

    d.line(dip(1010, 0.55), fill=(120, 130, 148, 255), width=3, joint="curve")
    d.line(dip(946, 1.0), fill=CYAN + (255,), width=4, joint="curve")
    arrow(d, (1010, gy0 + 22), (962, gy0 + 22), AMBER, 3, 10)
    T(d, 1016, gy0 + 8, "dark", 12, DIM, "bold", anchor="la")
    T(d, 896, gy0 + 8, "25 nW", 12, CYAN, "bold", anchor="la")
    T(d, 820, 396, "Result", 13, DIM, "bold")
    T(d, 820, 414, "f0 shifted −2.4 MHz at 25 nW", 16, TEXT, "demi", mono=True)
    pin(d, 1128, 208, 6, r=13)
    save(img, "help-cryostat.png")


# ---------------------------------------------------------------------------
# 6. Recipes
# ---------------------------------------------------------------------------

def draw_recipes():
    img, d = new_canvas()
    # Recipe list
    lbox = (24, 24, 304, 456)
    card(img, d, lbox, r=14, fill=PANEL, outline=HAIR, title="RECIPES")
    pin(d, 42, 42, 1, r=14)
    recs = [("AL-25-SC", "Al 25 µm · default", "BUILT-IN", True),
            ("AL-25-NBTIN", "Al 25 µm · NbTiN", "BUILT-IN", False),
            ("AL-25-GAAS", "Al 25 µm · GaAs", "BUILT-IN", False),
            ("AL-50-PWR", "Al 50 µm · power", "BUILT-IN", False),
            ("AL-12-FINE", "Al 12.7 µm · fine", "BUILT-IN", False),
            ("AU-25-GOLD", "Au 25 µm · gold", "BUILT-IN", False),
            ("MY-SQ-V2", "User copy", "USER", False)]
    for i, (name, sub, tag, active) in enumerate(recs):
        y = 80 + i * 46
        if active:
            R(d, (34, y - 18, 294, y + 22), 7, fill=(46, 36, 18), outline=AMBER, width=2)
            d.rectangle((34, y - 18, 38, y + 22), fill=AMBER + (255,))
        T(d, 48, y - 6, name, 16, TEXT if active else (214, 220, 230), "bold", anchor="lm", mono=True)
        T(d, 48, y + 12, sub, 13, DIM, "medium", anchor="lm")
        col = AMBER if tag == "USER" else FAINT
        chip(d, 218, y - 16, tag, col if tag == "USER" else DIM, (46, 32, 12) if tag == "USER" else (28, 33, 41),
             11, "bold", 7, 20, outline=col)
    T(d, 40, 424, "Built-ins are read-only", 14, DIM, "medium")
    T(d, 40, 440, "Duplicate to edit a copy", 14, DIM, "medium")

    # Editor
    ebox = (318, 24, 760, 456)
    card(img, d, ebox, r=14, fill=PANEL, outline=HAIR, title="EDITOR · MY-SQ-V2")
    pin(d, 336, 42, 2, r=14)
    chip(d, 600, 32, "UNSAVED CHANGES", AMBER, (46, 32, 12), 13, "bold", 9, 24, outline=AMBER)
    knob(d, 376, 106, 22, 0.55, AMBER, "1ST P", "0.55 W", 14)
    knob(d, 456, 106, 22, 0.42, AMBER, "1ST T", "45 ms", 14)
    knob(d, 536, 106, 22, 0.38, AMBER, "1ST F", "45 g", 14)
    knob(d, 616, 106, 22, 0.48, AMBER, "2ND P", "0.48 W", 14)
    knob(d, 696, 106, 22, 0.38, AMBER, "2ND T", "40 ms", 14)
    T(d, 346, 170, "1ST BOND", 13, DIM, "bold")
    T(d, 346, 186, "0.55 W · 45 ms · 45 g", 14, (200, 207, 217), "demi", mono=True)
    T(d, 556, 170, "2ND BOND", 13, DIM, "bold")
    T(d, 556, 186, "0.48 W · 40 ms · 40 g", 14, (200, 207, 217), "demi", mono=True)
    # second row knobs
    knob(d, 376, 248, 22, 0.48, ORANGE, "STAGE", "120 °C", 14)
    knob(d, 456, 248, 22, 0.4, CYAN, "RAMP", "60 ms", 14)
    knob(d, 536, 248, 22, 0.5, VIOLET, "LOOP", "8.0 mil", 14)
    knob(d, 616, 248, 22, 0.4, GREEN, "TAIL", "6.0 mil", 14)
    knob(d, 696, 248, 22, 0.35, AMBER, "PULL-BACK", "35 %", 14)
    d.line((338, 316, 740, 316), fill=HAIR + (255,), width=1)
    T(d, 342, 328, "TOGGLES", 13, DIM, "bold")
    chip(d, 342, 350, "RAMP ON", GREEN, (14, 40, 28), 13, "bold", 9, 24, outline=GREEN)
    chip(d, 430, 350, "HIGH POWER OFF", TEXT, PANEL_HI, 13, "bold", 9, 24, outline=HAIR)
    chip(d, 560, 350, "STITCH OFF", TEXT, PANEL_HI, 13, "bold", 9, 24, outline=HAIR)
    T(d, 342, 388, "25 µm · 1-2-2 · loop 8.0 · tail 6.0 · 35 %", 13, (190, 198, 210), "medium", mono=True)
    T(d, 342, 416, "Drag = adjust · Shift = fine · double-click = default", 14, DIM, "medium")

    # Preview + actions
    pbox = (774, 24, 1146, 232)
    card(img, d, pbox, r=14, fill=PANEL, outline=HAIR, title="LIVE PREVIEW")
    pin(d, 792, 42, 3, r=13)
    cx, cy, r = 838, 132, 40
    d.arc((cx - r, cy - r, cx + r, cy + r), 0, 360, fill=(44, 50, 60, 255), width=11)
    d.arc((cx - r, cy - r, cx + r, cy + r), -90, -90 + 360 * 0.92, fill=GREEN + (255,), width=11)
    T(d, cx, cy - 4, "92", 24, TEXT, "bold", anchor="mm")
    T(d, cx, cy + 16, "QUALITY", 11, DIM, "bold", anchor="mm")
    T(d, 898, 92, "COMPATIBILITY", 13, DIM, "bold")
    chip(d, 898, 112, "SQ-01 OK", GREEN, (14, 40, 28), 13, "bold", 8, 24, outline=GREEN)
    chip(d, 972, 112, "MK-02 OK", GREEN, (14, 40, 28), 13, "bold", 8, 24, outline=GREEN)
    chip(d, 1046, 112, "GA-04 WARN", AMBER, (46, 32, 12), 12, "bold", 7, 24, outline=AMBER)
    T(d, 898, 150, "Within machine limits", 15, TEXT, "demi")
    T(d, 898, 172, "0–1 W low · 0–2 W high", 13, DIM, "medium")
    T(d, 898, 190, "10–400 ms · 15–150 g · 22–250 °C", 13, DIM, "medium")
    T(d, 792, 200, "Updates as you turn knobs", 14, DIM, "medium")

    abox = (774, 246, 1146, 456)
    card(img, d, abox, r=14, fill=PANEL, outline=HAIR, title="RECIPE ACTIONS")
    btns = [("DUPLICATE", "make an editable user copy", PANEL_HI, HAIR, TEXT, 2),
            ("SAVE", "store edits to the user recipe", PANEL_HI, HAIR, TEXT, 4),
            ("REVERT", "discard unsaved edits", PANEL_HI, HAIR, TEXT, None),
            ("APPLY RECIPE", "copy to the active session", AMBER, AMBER, BG0, 5)]
    for i, (label, sub, fill, outline, fg, no) in enumerate(btns):
        y = 280 + i * 42
        R(d, (792, y, 1128, y + 34), 8, fill=fill, outline=outline, width=2)
        T(d, 806, y + 16, label, 17, fg, "bold", anchor="lm")
        T(d, 1120, y + 16, sub, 14, (30, 34, 40) if fill == AMBER else DIM, "medium", anchor="rm")
        if no:
            pin(d, 792, y, no, r=13)
    save(img, "help-recipes.png")


# ---------------------------------------------------------------------------
# 7. Freeform practice chip
# ---------------------------------------------------------------------------

def draw_freeform():
    img, d = new_canvas()
    # Carrier
    R(d, (24, 24, 724, 456), 14, fill=PCB, outline=PCB_HI, width=2)
    for yy in (70, 140, 230, 320, 400):
        dashed_line(d, (36, yy), (110, yy), (40, 96, 76), 2, 8, 8)
        dashed_line(d, (640, yy), (712, yy), (40, 96, 76), 2, 8, 8)
    # Die
    R(d, (150, 54, 520, 424), 14, fill=(22, 30, 48), outline=(70, 88, 126), width=3)
    R(d, (150, 54, 520, 424), 14, fill=None, outline=(70, 88, 126), width=3)
    # inset boundary (0.30 mm)
    dashed_rounded(d, (180, 84, 490, 394), 8, (150, 120, 70), 2, 10, 8)
    T(d, 166, 66, "FF-01 · 4.0 × 4.0 mm Al die", 14, (140, 156, 188), "bold")
    T(d, 474, 372, "inset 0.30 mm", 12, (176, 148, 96), "demi", anchor="ra")
    # lattice dots
    for gx in range(216, 470, 38):
        for gy in range(120, 370, 38):
            d.ellipse((gx - 2, gy - 2, gx + 2, gy + 2), fill=(90, 104, 134, 255))
    # centre fiducial
    d.line((335, 226, 355, 226), fill=(150, 166, 198, 255), width=2)
    d.line((345, 216, 345, 236), fill=(150, 166, 198, 255), width=2)

    def route(p0, p1, color, width=3, dash=False):
        mid = ((p0[0] + p1[0]) / 2, min(p0[1], p1[1]) - 22)
        pts = bezier(p0, mid, p1, 36)
        if dash:
            for i in range(0, len(pts) - 2, 3):
                d.line((pts[i][0], pts[i][1], pts[i + 2][0], pts[i + 2][1]), fill=color + (255,), width=width)
        else:
            d.line(pts, fill=color + (255,), width=width, joint="curve")

    placed = [("P1", 238, 140, 596, 122), ("P2", 404, 128, 618, 232), ("P3", 252, 316, 604, 356)]
    for name, px, py, lx, ly in placed:
        route((px + 44, py + 15), (lx, ly + 15), GOLD)
        R(d, (lx, ly, lx + 46, ly + 30), 4, fill=(150, 122, 60), outline=GOLD, width=2)
        R(d, (px, py, px + 44, py + 30), 4, fill=(150, 122, 60), outline=GOLD, width=2)
        T(d, px + 22, py + 15, name, 15, (30, 24, 12), "bold", anchor="mm")
    # ghost P4 (valid)
    route((372 + 44, 286 + 15), (636, 300), GREEN, 3, dash=True)
    dashed_rounded(d, (372, 286, 372 + 44, 286 + 30), 4, GREEN, 3, 9, 6)
    T(d, 394, 301, "P4", 15, GREEN, "bold", anchor="mm")
    T(d, 436, 258, "ghost preview P4", 14, GREEN, "bold")
    # line pad ghost + cursor
    dashed_rounded(d, (636, 286, 680, 316), 4, GREEN, 3, 9, 6)
    T(d, 658, 301, "P4", 14, GREEN, "bold", anchor="mm")
    d.polygon([(408, 296), (408, 322), (415, 315), (421, 328), (426, 326), (420, 313), (430, 312)],
              fill=TEXT + (255,), outline=BG0 + (255,))
    pin(d, 356, 252, 1, r=14)
    # invalid preview
    dashed_rounded(d, (300, 196, 344, 226), 4, RED, 3, 8, 5)
    d.ellipse((292, 188, 352, 234), outline=RED + (255,), width=3)
    R(d, (360, 196, 544, 224), 7, fill=(44, 18, 18), outline=RED, width=2)
    T(d, 372, 210, "Too close · 0.45 mm min", 14, (255, 150, 144), "bold", anchor="lm")
    pin(d, 554, 210, "!", r=12, color=RED)
    # tool strip + counter
    chip(d, 250, 372, "3 / 20 CONTACTS", AMBER, (30, 24, 14), 13, "bold", 10, 24, outline=AMBER)
    R(d, (142, 404, 532, 444), 10, fill=(11, 14, 18), outline=HAIR, width=2)
    tools = [("V", "SELECT", False), ("P", "PLACE", True), ("R", "REMOVE", False)]
    tx = 152
    for key, label, active in tools:
        w = 118
        R(d, (tx, 410, tx + w, 438), 7, fill=AMBER if active else PANEL_HI, outline=AMBER if active else HAIR, width=2)
        T(d, tx + 10, 424, key, 14, BG0 if active else AMBER, "bold", anchor="lm", mono=True)
        T(d, tx + 28, 424, label, 15, BG0 if active else TEXT, "bold", anchor="lm")
        tx += w + 8
    pin(d, 142, 404, 2, r=14)

    # Right column: rules + rework
    rbox = (740, 24, 1146, 226)
    card(img, d, rbox, r=14, fill=PANEL, outline=HAIR, title="PLACEMENT RULES")
    pin(d, 758, 42, 3, r=14)
    rules = [("Inside the die", "at least 0.30 mm from every edge"),
             ("Spacing", "at least 0.45 mm between contact centres"),
             ("Capacity", "up to 20 contacts on the blank die")]
    for i, (head, sub) in enumerate(rules):
        y = 86 + i * 46
        R(d, (760, y - 14, 790, y + 16), 7, fill=(46, 36, 18), outline=AMBER, width=2)
        T(d, 775, y + 1, str(i + 1), 15, AMBER, "bold", anchor="mm")
        T(d, 802, y - 6, head, 16, TEXT, "bold", anchor="lm")
        T(d, 802, y + 12, sub, 14, DIM, "medium", anchor="lm")
    rbox2 = (740, 240, 1146, 456)
    card(img, d, rbox2, r=14, fill=PANEL, outline=HAIR, title="REWORK & REMOVE")
    pin(d, 758, 258, 4, r=14)
    T(d, 760, 298, "R  Remove tool", 16, AMBER, "bold")
    T(d, 760, 318, "Red ring on hover · click deletes the contact", 14, DIM, "medium")
    T(d, 760, 350, "Delete  Remove the active contact", 16, AMBER, "bold")
    T(d, 760, 370, "Works from any tool mode", 14, DIM, "medium")
    T(d, 760, 402, "Later contacts shift down · lowest free label is reused", 14, (196, 204, 216), "medium")
    T(d, 760, 424, "Contacts survive unload / reload of FF-01", 14, DIM, "medium")
    save(img, "help-freeform.png")


def main():
    draw_quickstart()
    draw_bonder()
    draw_machine()
    draw_inspection()
    draw_cryostat()
    draw_recipes()
    draw_freeform()


if __name__ == "__main__":
    main()
