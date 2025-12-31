#!/usr/bin/env python3
"""Generate the Bonding Machine app icon set.

The art is drawn procedurally with Pillow at 2x supersampling (2048 px master,
1024 px design space) and exported into the AppIcon asset catalog:

  * a dark rounded-square tile with soft indigo and amber light pools
  * a tilted iridescent die (transmon crosses, dicing border, bus traces)
  * a carrier PCB with a gold launch pad
  * a bright aluminium wire loop from die pad to launch pad
  * a thermosonic wedge tool landing on the pad with an amber bond flash
"""
import os
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "BondingMachine", "Resources", "Assets.xcassets", "AppIcon.appiconset")

S = 2048  # supersampled master (2x of the 1024 design space)


def sc(v):
    return int(round(v * 2))


def lerp(a, b, t):
    return a + (b - a) * t


def lerp_color(c1, c2, t):
    return tuple(int(round(lerp(c1[i], c2[i], t))) for i in range(3)) + (255,)


def vgrad(size, stops):
    """Vertical multi-stop gradient. `stops` is [(pos, (r,g,b)), ...]."""
    w, h = size
    strip = Image.new("RGBA", (1, h))
    px = strip.load()
    for y in range(h):
        t = y / max(1, h - 1)
        for i in range(len(stops) - 1):
            p0, c0 = stops[i]
            p1, c1 = stops[i + 1]
            if p0 <= t <= p1 or i == len(stops) - 2:
                k = 0.0 if p1 == p0 else min(1.0, max(0.0, (t - p0) / (p1 - p0)))
                px[0, y] = lerp_color(c0, c1, k)
                break
    return strip.resize((w, h), Image.BILINEAR)


def rounded_mask(size, box, radius):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle(box, radius=radius, fill=255)
    return m


def soft_glow(canvas, box, color, blur, composite=True):
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).ellipse(box, fill=color)
    layer = layer.filter(ImageFilter.GaussianBlur(blur))
    if composite:
        canvas.alpha_composite(layer)
    return layer


def bezier(p0, p1, p2, n=96):
    pts = []
    for i in range(n + 1):
        t = i / n
        x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
        y = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
        pts.append((x, y))
    return pts


def draw_stroke(draw, pts, width, fill):
    w = max(1, int(round(width)))
    draw.line(pts, fill=fill, width=w, joint="curve")
    r = w / 2.0
    for p in (pts[0], pts[-1]):
        draw.ellipse((p[0] - r, p[1] - r, p[0] + r, p[1] + r), fill=fill)


def draw_cross(draw, cx, cy, r, fill, edge, shine):
    """Gold transmon cross pad in design-space coordinates."""
    arm_w, arm_l = 0.52 * r, 1.62 * r
    rad = 0.26 * r
    box_h = (sc(cx - arm_l), sc(cy - arm_w), sc(cx + arm_l), sc(cy + arm_w))
    box_v = (sc(cx - arm_w), sc(cy - arm_l), sc(cx + arm_w), sc(cy + arm_l))
    ew = sc(3.5)
    draw.rounded_rectangle(tuple(v + d for v, d in zip(box_h, (-ew, -ew, ew, ew))), radius=sc(rad + 3), fill=edge)
    draw.rounded_rectangle(tuple(v + d for v, d in zip(box_v, (-ew, -ew, ew, ew))), radius=sc(rad + 3), fill=edge)
    draw.rounded_rectangle(box_h, radius=sc(rad), fill=fill)
    draw.rounded_rectangle(box_v, radius=sc(rad), fill=fill)
    # top-left sheen
    draw.rounded_rectangle((sc(cx - arm_l + 6), sc(cy - arm_w + 4), sc(cx + arm_l - 6), sc(cy - arm_w + 4 + r * 0.16)), radius=sc(r * 0.08), fill=shine)
    draw.rounded_rectangle((sc(cx - arm_w + 4), sc(cy - arm_l + 6), sc(cx - arm_w + 4 + r * 0.16), sc(cy - arm_l + 6 + r * 1.1)), radius=sc(r * 0.08), fill=shine)


def draw_gold_pad(layer, box, radius, glow=None):
    """Gold pad with vertical gradient, bevel and highlight."""
    x0, y0, x1, y1 = [sc(v) for v in box]
    w, h = x1 - x0, y1 - y0
    grad = vgrad((w, h), [(0.0, (255, 226, 146)), (0.45, (236, 194, 100)), (1.0, (184, 136, 56))])
    mask = rounded_mask((w, h), (0, 0, w - 1, h - 1), sc(radius))
    layer.paste(grad, (x0, y0), mask)
    d = ImageDraw.Draw(layer)
    # bevel
    d.rounded_rectangle((x0, y0, x1 - 1, y1 - 1), radius=sc(radius), outline=(255, 244, 206, 190), width=sc(3.5))
    d.rounded_rectangle((x0 + sc(2.5), y0 + sc(2.5), x1 - 1 - sc(2.5), y1 - 1 - sc(2.5)), radius=sc(radius - 2.5), outline=(120, 82, 24, 110), width=sc(2.5))
    # top glass highlight
    d.rounded_rectangle((x0 + sc(10), y0 + sc(6), x1 - sc(10), y0 + sc(6) + max(2, sc(radius * 0.42))), radius=sc(radius * 0.3), fill=(255, 255, 255, 70))


def build_die_face(size=420):
    """Unrotated die face, 420 design px square."""
    W = sc(size)
    face = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    base = vgrad((W, W), [(0.0, (58, 76, 150)), (0.42, (108, 84, 190)), (0.72, (74, 72, 158)), (1.0, (42, 66, 126))])
    mask = rounded_mask((W, W), (0, 0, W - 1, W - 1), sc(38))
    face.paste(base, (0, 0), mask)

    # diagonal iridescent sheen
    sheen = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sheen)
    sd.polygon([(0, sc(300)), (sc(255), 0), (sc(345), 0), (0, sc(392))], fill=(128, 226, 255, 58))
    sd.polygon([(sc(225), W), (W, sc(128)), (W, sc(214)), (sc(300), W)], fill=(208, 160, 255, 64))
    sd.polygon([(0, sc(120)), (sc(105), 0), (sc(140), 0), (0, sc(158))], fill=(255, 255, 255, 34))
    sheen = sheen.filter(ImageFilter.GaussianBlur(sc(10)))
    sheen.putalpha(Image.composite(sheen.getchannel("A"), Image.new("L", (W, W), 0), mask))
    face.alpha_composite(sheen)

    d = ImageDraw.Draw(face)
    # circuit bus traces
    trace = (226, 232, 250, 72)
    tw = sc(5)
    routes = [
        [(36, 208), (146, 208), (170, 232), (236, 232)],
        [(40, 374), (196, 374), (220, 350), (360, 350)],
        [(360, 350), (360, 312), (382, 290), (382, 118)],
        [(36, 82), (86, 82), (108, 60), (168, 60)],
    ]
    for r in routes:
        d.line([(sc(x), sc(y)) for x, y in r], fill=trace, width=tw, joint="curve")
    for vx, vy in ((382, 118), (168, 60), (236, 232), (40, 374)):
        d.ellipse((sc(vx - 8), sc(vy - 8), sc(vx + 8), sc(vy + 8)), fill=(230, 236, 252, 96))
        d.ellipse((sc(vx - 3.5), sc(vy - 3.5), sc(vx + 3.5), sc(vy + 3.5)), fill=(20, 26, 52, 200))

    # transmon crosses
    for cx, cy, r in ((116, 128, 31), (284, 112, 26), (120, 296, 31)):
        draw_cross(d, cx, cy, r, (238, 198, 106, 255), (138, 96, 34, 255), (255, 244, 204, 165))

    # small gold alignment pad bottom-centre
    draw_gold_pad(face, (238, 330, 316, 370), 11)

    # dicing border (double)
    d.rounded_rectangle((sc(15), sc(15), W - sc(15), W - sc(15)), radius=sc(28), outline=(255, 255, 255, 118), width=sc(4))
    d.rounded_rectangle((sc(25), sc(25), W - sc(25), W - sc(25)), radius=sc(21), outline=(255, 255, 255, 34), width=sc(2))

    # die bond pad + first wedge foot (rotates with the die)
    draw_gold_pad(face, (262, 228, 356, 288), 14)
    d = ImageDraw.Draw(face)
    foot = (sc(272), sc(243), sc(350), sc(277))
    d.rounded_rectangle(foot, radius=sc(16), fill=(218, 226, 237, 255), outline=(255, 255, 255, 210), width=sc(3))
    d.rounded_rectangle((sc(282), sc(248), sc(342), sc(254)), radius=sc(3), fill=(255, 255, 255, 190))
    return face


def main():
    os.makedirs(OUT, exist_ok=True)
    canvas = Image.new("RGBA", (S, S), (0, 0, 0, 0))

    # --- Tile shadow -------------------------------------------------------
    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((sc(100), sc(112), sc(924), sc(936)), radius=sc(186), fill=(0, 0, 0, 165))
    shadow = shadow.filter(ImageFilter.GaussianBlur(sc(20)))
    canvas.alpha_composite(shadow)

    # --- Tile --------------------------------------------------------------
    tile_box = (sc(100), sc(96), sc(924), sc(920))
    tile_mask = rounded_mask((S, S), tile_box, sc(186))
    tile = vgrad((S, S), [(0.0, (34, 41, 56)), (0.45, (18, 22, 31)), (1.0, (8, 10, 14))])

    # light pools inside the tile
    pool = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    soft_glow(pool, (sc(150), sc(190), sc(690), sc(730)), (92, 96, 235, 86), sc(120))
    soft_glow(pool, (sc(590), sc(480), sc(1010), sc(900)), (255, 150, 52, 96), sc(110))
    soft_glow(pool, (sc(660), sc(640), sc(940), sc(860)), (255, 190, 90, 90), sc(56))
    tile.alpha_composite(pool)

    # faint blueprint grid
    grid = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gd = ImageDraw.Draw(grid)
    for i in range(15):
        p = sc(96 + i * 58)
        gd.line([(p, sc(96)), (p, sc(920))], fill=(255, 255, 255, 8), width=sc(1.5))
        gd.line([(sc(100), p), (sc(924), p)], fill=(255, 255, 255, 8), width=sc(1.5))
    tile.alpha_composite(grid)
    canvas.paste(tile, (0, 0), tile_mask)

    # --- Soft cyan orbit arc (background accent) ---------------------------
    arc = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ad = ImageDraw.Draw(arc)
    ad.arc((sc(146), sc(150), sc(760), sc(764)), start=188, end=262, fill=(104, 218, 255, 150), width=sc(9))
    ad.arc((sc(176), sc(180), sc(730), sc(734)), start=196, end=252, fill=(104, 218, 255, 46), width=sc(4))
    arc = arc.filter(ImageFilter.GaussianBlur(sc(1.6)))
    art = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    art.alpha_composite(arc)

    # --- Carrier PCB -------------------------------------------------------
    pcb = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    pcx0, pcy0, pcx1, pcy1 = 440, 610, 884, 796
    pw, ph = sc(pcx1 - pcx0), sc(pcy1 - pcy0)
    pcb_body = vgrad((pw, ph), [(0.0, (24, 88, 72)), (0.5, (14, 58, 48)), (1.0, (8, 34, 29))])
    pcb_mask = rounded_mask((pw, ph), (0, 0, pw - 1, ph - 1), sc(30))
    pcb.paste(pcb_body, (sc(pcx0), sc(pcy0)), pcb_mask)
    pd = ImageDraw.Draw(pcb)
    # gold traces on the exposed part of the carrier
    for pts in ([(716, 756), (858, 756)], [(736, 774), (824, 774)], [(752, 634), (852, 634)]):
        pd.line([(sc(x), sc(y)) for x, y in pts], fill=(236, 198, 108, 150), width=sc(7))
    for vx, vy, r in ((858, 756, 9), (824, 774, 9), (852, 634, 9)):
        pd.ellipse((sc(vx - r), sc(vy - r), sc(vx + r), sc(vy + r)), fill=(240, 204, 116, 220))
        pd.ellipse((sc(vx - r * 0.38), sc(vy - r * 0.38), sc(vx + r * 0.38), sc(vy + r * 0.38)), fill=(10, 40, 33, 255))
    pd.rounded_rectangle((sc(pcx0), sc(pcy0), sc(pcx1), sc(pcy1)), radius=sc(30), outline=(236, 198, 108, 110), width=sc(3.5))
    pd.line([(sc(pcx0 + 34), sc(pcy0 + 5)), (sc(pcx1 - 34), sc(pcy0 + 5))], fill=(255, 255, 255, 40), width=sc(3))

    pcb_shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(pcb_shadow).rounded_rectangle((sc(pcx0 + 12), sc(pcy0 + 18), sc(pcx1 + 12), sc(pcy1 + 18)), radius=sc(30), fill=(0, 0, 0, 140))
    pcb_shadow = pcb_shadow.filter(ImageFilter.GaussianBlur(sc(16)))
    art.alpha_composite(pcb_shadow)
    art.alpha_composite(pcb)

    # --- Die ---------------------------------------------------------------
    face = build_die_face(420)
    face_rot = face.rotate(-8, expand=True, resample=Image.BICUBIC)
    # thickness: a dark slab peeking out below/right of the face
    wall = Image.new("RGBA", face.size, (0, 0, 0, 0))
    wd = ImageDraw.Draw(wall)
    wd.rounded_rectangle((0, 0, face.size[0] - 1, face.size[1] - 1), radius=sc(38), fill=(26, 30, 74, 255))
    wd.rounded_rectangle((0, sc(280), face.size[0] - 1, face.size[1] - 1), radius=sc(38), fill=(18, 22, 56, 255))
    wall_rot = wall.rotate(-8, expand=True, resample=Image.BICUBIC)

    cx, cy = 430, 546
    fx = sc(cx) - face_rot.size[0] // 2
    fy = sc(cy) - face_rot.size[1] // 2

    die_shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(die_shadow).rounded_rectangle((fx + sc(22), fy + sc(30), fx + face_rot.size[0] + sc(22), fy + face_rot.size[1] + sc(30)), radius=sc(56), fill=(0, 0, 0, 150))
    die_shadow = die_shadow.filter(ImageFilter.GaussianBlur(sc(20)))
    art.alpha_composite(die_shadow)

    art.alpha_composite(wall_rot, (fx + sc(9), fy + sc(13)))
    art.alpha_composite(face_rot, (fx, fy))

    # --- Launch pad + amber pool -------------------------------------------
    pad_cx, pad_cy = 796, 688
    pad_box = (pad_cx - 62, pad_cy - 33, pad_cx + 62, pad_cy + 33)
    draw_gold_pad(art, pad_box, 15)

    bond_pt = (sc(pad_cx), sc(pad_cy - 4))
    glow = soft_glow(Image.new("RGBA", (S, S), (0, 0, 0, 0)), (bond_pt[0] - sc(140), bond_pt[1] - sc(140), bond_pt[0] + sc(140), bond_pt[1] + sc(140)), (255, 172, 70, 185), sc(46), composite=False)
    art.alpha_composite(glow)

    # --- Wire loop ---------------------------------------------------------
    p0 = (sc(538), sc(578))   # die bond pad (matches rotated foot)
    p1 = (sc(646), sc(148))
    p2 = (sc(pad_cx), sc(pad_cy - 18))
    loop_pts = bezier(p0, p1, p2, 110)

    wire_glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw_stroke(ImageDraw.Draw(wire_glow), loop_pts, sc(48), (150, 205, 255, 78))
    wire_glow = wire_glow.filter(ImageFilter.GaussianBlur(sc(18)))
    art.alpha_composite(wire_glow)

    d = ImageDraw.Draw(art)
    # shadow cast onto die / carrier
    draw_stroke(d, [(x + sc(9), y + sc(15)) for x, y in loop_pts], sc(24), (0, 0, 0, 80))
    # metal rim, core and specular line
    draw_stroke(d, loop_pts, sc(38), (112, 126, 148, 255))
    draw_stroke(d, loop_pts, sc(28), (224, 232, 243, 255))
    draw_stroke(d, [(x - sc(4), y - sc(5)) for x, y in loop_pts], sc(8), (255, 255, 255, 240))
    # gentle shading along the lower half of the loop
    draw_stroke(d, [(x + sc(7), y + sc(7)) for x, y in loop_pts], sc(6), (120, 134, 156, 150))

    # --- Wedge tool --------------------------------------------------------
    tool = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    td = ImageDraw.Draw(tool)
    tcx = sc(pad_cx)

    # shaft (runs up past the tile edge and is clipped by the tile mask)
    td.polygon([(tcx - sc(50), sc(20)), (tcx + sc(50), sc(20)), (tcx + sc(34), sc(420)), (tcx - sc(34), sc(420))], fill=(60, 68, 82, 255))
    td.polygon([(tcx - sc(50), sc(20)), (tcx - sc(20), sc(20)), (tcx - sc(14), sc(420)), (tcx - sc(34), sc(420))], fill=(126, 138, 156, 255))
    td.polygon([(tcx - sc(36), sc(20)), (tcx - sc(28), sc(20)), (tcx - sc(20), sc(420)), (tcx - sc(26), sc(420))], fill=(214, 222, 234, 255))
    td.polygon([(tcx + sc(22), sc(20)), (tcx + sc(50), sc(20)), (tcx + sc(34), sc(420)), (tcx + sc(16), sc(420))], fill=(32, 37, 46, 255))

    # ceramic collar
    td.rounded_rectangle((tcx - sc(66), sc(398), tcx + sc(66), sc(470)), radius=sc(15), fill=(226, 220, 206, 255), outline=(255, 255, 255, 200), width=sc(4))
    td.rounded_rectangle((tcx + sc(28), sc(404), tcx + sc(60), sc(464)), radius=sc(10), fill=(188, 180, 164, 160))
    td.line([(tcx - sc(56), sc(452)), (tcx + sc(56), sc(452))], fill=(132, 122, 106, 170), width=sc(6))
    td.line([(tcx - sc(50), sc(410)), (tcx + sc(46), sc(410))], fill=(255, 255, 255, 150), width=sc(5))

    # clamp jaws
    for sx in (-1, 1):
        x0 = tcx + (sc(20) if sx > 0 else -sc(62))
        x1 = tcx + (sc(62) if sx > 0 else -sc(20))
        td.rounded_rectangle((x0, sc(478), x1, sc(574)), radius=sc(12), fill=(72, 80, 94, 255), outline=(168, 178, 194, 180), width=sc(4))
        td.line([(x0 + sc(8), sc(488)), (x0 + sc(8), sc(562))], fill=(140, 152, 170, 140), width=sc(5))

    # wedge tip
    td.polygon([(tcx - sc(28), sc(570)), (tcx + sc(28), sc(570)), (tcx + sc(18), sc(680)), (tcx - sc(18), sc(680))], fill=(170, 180, 194, 255))
    td.polygon([(tcx - sc(28), sc(570)), (tcx - sc(8), sc(570)), (tcx - sc(5), sc(680)), (tcx - sc(18), sc(680))], fill=(240, 244, 250, 255))
    td.polygon([(tcx + sc(9), sc(570)), (tcx + sc(28), sc(570)), (tcx + sc(18), sc(680)), (tcx + sc(5), sc(680))], fill=(86, 94, 108, 255))
    # warm bounce light on the tip near the bond
    bounce = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(bounce).polygon([(tcx - sc(26), sc(636)), (tcx + sc(26), sc(636)), (tcx + sc(20), sc(680)), (tcx - sc(20), sc(680))], fill=(255, 170, 70, 150))
    bounce = bounce.filter(ImageFilter.GaussianBlur(sc(9)))
    tool.alpha_composite(bounce)

    # tool shadow on the pad / carrier
    tool_shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(tool_shadow).ellipse((tcx - sc(52), sc(690), tcx + sc(52), sc(722)), fill=(0, 0, 0, 130))
    tool_shadow = tool_shadow.filter(ImageFilter.GaussianBlur(sc(14)))
    art.alpha_composite(tool_shadow)
    art.alpha_composite(tool)

    # --- Contact flash -----------------------------------------------------
    flash = soft_glow(Image.new("RGBA", (S, S), (0, 0, 0, 0)), (tcx - sc(58), sc(670), tcx + sc(58), sc(706)), (255, 228, 168, 235), sc(15), composite=False)
    art.alpha_composite(flash)
    d = ImageDraw.Draw(art)
    d.ellipse((tcx - sc(22), sc(675), tcx + sc(22), sc(689)), fill=(255, 250, 236, 255))
    # a few tiny sparks
    for sx, sy, r, a in ((-42, 668, 5, 230), (38, 662, 4, 210), (-28, 652, 3.5, 180), (52, 678, 3, 190)):
        d.ellipse((tcx + sc(sx - r), sc(sy - r), tcx + sc(sx + r), sc(sy + r)), fill=(255, 214, 140, a))

    # --- Clip art to tile and add edge lighting ----------------------------
    art.putalpha(Image.composite(art.getchannel("A"), Image.new("L", (S, S), 0), tile_mask))
    canvas.alpha_composite(art)

    hl = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    hd = ImageDraw.Draw(hl)
    hd.rounded_rectangle(tile_box, radius=sc(186), outline=(255, 255, 255, 44), width=sc(5))
    hd.rounded_rectangle((sc(111), sc(107), sc(913), sc(909)), radius=sc(175), outline=(0, 0, 0, 84), width=sc(4))
    canvas.alpha_composite(hl)

    master = canvas.resize((1024, 1024), Image.LANCZOS)
    outputs = [
        ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
        ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
        ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
        ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
        ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
    ]
    for name, size in outputs:
        img = master if size == 1024 else master.resize((size, size), Image.LANCZOS)
        if size <= 32:
            img = img.filter(ImageFilter.UnsharpMask(radius=0.6, percent=70, threshold=0))
        path = os.path.join(OUT, name)
        img.save(path, "PNG")
        print("wrote", os.path.relpath(path, ROOT), size)
    preview = os.path.join(ROOT, "screenshots", ".raw", "icon-preview.png")
    os.makedirs(os.path.dirname(preview), exist_ok=True)
    master.save(preview, "PNG")


if __name__ == "__main__":
    main()
