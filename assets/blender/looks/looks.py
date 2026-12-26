"""The looks of Shared.Config.Looks: truck paints, uniforms and hats.

Paints: copies of the shared colour sheet (palette_m7.png) in which the truck's own colours are changed.
Uniforms: Roblox clothing pictures (585 x 559), one shirt and one pair of trousers each.
Hats: Hats.glb and Crown.glb (of the VIP pass, also on the gate), every hat at its place around a head of 1.2 x 1.2 x 1.2 studs whose middle is the origin (Dress.luau).

Writes to assets/blender/export/m7/looks/, with preview pictures of everything worn (preview_*.png, not for upload).
Run: ME_STYLE=m7 blender -b --factory-startup --python looks.py
Previews (after a run without them): the same with `-- people` or `-- trucks`.
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "lib"))
import me_kit as K  # noqa: E402

OUT = os.path.join(K.EXPORT_ROOT, "looks")
os.makedirs(OUT, exist_ok=True)


def save(name, rgba):
    """rgba: rows from the top, 0-255."""
    h, w = rgba.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels[:] = (np.flipud(rgba).astype(np.float32) / 255).ravel()
    img.file_format, img.filepath_raw = "PNG", os.path.join(OUT, f"{name}.png")
    img.save()


# ---- truck paints: cab, cargo box, trim of the box, panel behind the logo; those of the passes also rims and chrome --
PAINTS = {
    "PaintOcean": ((36, 104, 196), (222, 233, 244), (112, 160, 208), (226, 120, 40)),
    "PaintForest": ((44, 120, 78), (233, 222, 192), (166, 142, 92), (122, 74, 46)),
    "PaintCherry": ((196, 44, 52), (238, 236, 231), (204, 104, 98), (44, 52, 92)),
    "PaintBubblegum": ((232, 104, 164), (249, 214, 230), (224, 146, 188), (122, 86, 202)),
    "PaintMidnight": ((38, 43, 64), (56, 63, 90), (222, 172, 60), (222, 172, 60)),
    "PaintVip": ((92, 44, 168), (62, 34, 118), (232, 182, 62), (232, 182, 62), (232, 182, 62), (250, 214, 110)),
    "PaintGold": ((222, 164, 40), (248, 214, 118), (176, 116, 22), (112, 66, 18), (248, 206, 84), (255, 232, 150)),
    "PaintSilver": ((130, 142, 160), (222, 228, 238), (92, 102, 122), (44, 52, 74), (236, 240, 248), (250, 252, 255)),
    "PaintRuby": ((150, 20, 44), (44, 34, 46), (206, 48, 72), (222, 172, 60), (222, 172, 60), (246, 206, 100)),
    "PaintEmerald": ((10, 104, 82), (238, 234, 216), (214, 166, 62), (8, 72, 60), (222, 172, 60), (246, 206, 100)),
}


def paint(name):
    colours = dict(zip(("brand_orange", "yellow", "mustard", "brand_blue", "gray_light", "chrome"), PAINTS[name]))
    sheet = np.full((K.GRID * K.SWATCH, K.GRID * K.SWATCH, 4), 255.0)
    for i, (swatch, rgb) in enumerate(K.PALETTE):
        r, c = divmod(i, K.GRID)
        sheet[r * K.SWATCH : (r + 1) * K.SWATCH, c * K.SWATCH : (c + 1) * K.SWATCH, :3] = colours.get(swatch, rgb)
    save(name, sheet)


# ---- uniforms -------------------------------------------------------------------------------------------------------
W, H, FINE = 585, 559, 3
TORSO = {"F": (231, 74, 128, 128), "B": (427, 74, 128, 128), "R": (165, 74, 64, 128), "L": (361, 74, 64, 128), "U": (231, 8, 128, 64), "D": (231, 204, 128, 64)}
RIGHT = {"L": (19, 355, 64, 128), "B": (85, 355, 64, 128), "R": (151, 355, 64, 128), "F": (217, 355, 64, 128), "U": (217, 289, 64, 64), "D": (217, 485, 64, 64)}
LEFT = {"F": (308, 355, 64, 128), "L": (374, 355, 64, 128), "B": (440, 355, 64, 128), "R": (506, 355, 64, 128), "U": (308, 289, 64, 64), "D": (308, 485, 64, 64)}
SIDES = ("F", "B", "R", "L")


class Cloth:
    """A clothing picture. Shapes are given in a panel's own pixels, from its top left corner."""

    def __init__(self):
        self.a = np.zeros((H * FINE, W * FINE, 4), dtype=np.float32)
        y, x = np.mgrid[0 : H * FINE, 0 : W * FINE]
        self.x, self.y = (x + 0.5) / FINE, (y + 0.5) / FINE

    def _fill(self, panel, mask, rgb):
        x, y, w, h = panel
        inside = (self.x >= x) & (self.x < x + w) & (self.y >= y) & (self.y < y + h)
        self.a[mask & inside] = (*rgb, 255)

    def rect(self, panel, x0, y0, x1, y1, rgb):
        px, py = self.x - panel[0], self.y - panel[1]
        self._fill(panel, (px >= x0) & (px < x1) & (py >= y0) & (py < y1), rgb)

    def disc(self, panel, cx, cy, r, rgb):
        self._fill(panel, (self.x - panel[0] - cx) ** 2 + (self.y - panel[1] - cy) ** 2 < r * r, rgb)

    def poly(self, panel, points, rgb):
        px, py, inside = self.x - panel[0], self.y - panel[1], np.zeros(self.x.shape, dtype=bool)
        for (x0, y0), (x1, y1) in zip(points, points[1:] + points[:1]):
            if y0 != y1:
                inside ^= ((y0 > py) != (y1 > py)) & (px < (x1 - x0) * (py - y0) / (y1 - y0) + x0)
        self._fill(panel, inside, rgb)

    def star(self, panel, cx, cy, r, rgb):
        a = [(cx + (r if i % 2 == 0 else r * 0.45) * math.sin(i * math.pi / 5), cy - (r if i % 2 == 0 else r * 0.45) * math.cos(i * math.pi / 5)) for i in range(10)]
        self.poly(panel, a, rgb)

    def all(self, limb, rgb):
        for p in limb.values():
            self.rect(p, 0, 0, p[2], p[3], rgb)

    def band(self, limb, y0, y1, rgb):
        for side in SIDES:
            self.rect(limb[side], 0, y0, limb[side][2], y1, rgb)

    def save(self, name):
        a = self.a.reshape(H, FINE, W, FINE, 4)
        alpha = a[..., 3:].sum((1, 3))
        rgb = (a[..., :3] * a[..., 3:]).sum((1, 3)) / np.maximum(alpha, 1)
        save(name, np.concatenate([rgb, alpha / FINE**2], -1))


def trousers(c, main, dark, shoe, sole):
    """Belt, trousers and shoes."""
    c.all(TORSO, main)
    c.band(TORSO, 108, 118, dark)
    for leg in (RIGHT, LEFT):
        c.all(leg, main)
        c.band(leg, 104, 128, shoe)
        c.band(leg, 121, 128, sole)
        c.rect(leg["D"], 0, 0, 64, 64, sole)


def sleeves(c, main, cuff, y=108):
    """Down to the wrist; the hands stay bare."""
    for arm in (RIGHT, LEFT):
        c.rect(arm["U"], 0, 0, 64, 64, main)
        c.band(arm, 0, y, main)
        c.band(arm, y - 8, y, cuff)


def safety():
    navy, dark, lime, silver, orange = (44, 58, 108), (30, 40, 78), (208, 224, 44), (222, 228, 236), (240, 118, 30)
    s, t = Cloth(), Cloth()
    s.all(TORSO, lime)
    f, b = TORSO["F"], TORSO["B"]
    s.poly(f, [(40, 0), (88, 0), (64, 44)], navy)
    for x in (18, 98):
        for p in (f, b):
            s.rect(p, x - 2, 0, x + 14, 128, orange)
            s.rect(p, x + 1, 0, x + 11, 128, silver)
    s.rect(TORSO["U"], 40, 0, 88, 64, navy)
    for y in (58, 92):
        s.band(TORSO, y - 3, y + 15, orange)
        s.band(TORSO, y, y + 12, silver)
    s.rect(f, 62, 44, 66, 128, dark)
    s.rect(f, 80, 24, 100, 42, dark)
    s.rect(f, 82, 26, 98, 40, (214, 156, 92))
    s.rect(f, 88, 26, 92, 40, (250, 222, 150))
    s.star(b, 64, 30, 20, orange)
    sleeves(s, navy, dark)
    for arm in (RIGHT, LEFT):
        s.band(arm, 40, 54, orange)
        s.band(arm, 43, 51, silver)
    trousers(t, navy, dark, (120, 78, 48), (52, 40, 36))
    for leg in (RIGHT, LEFT):
        t.band(leg, 70, 86, orange)
        t.band(leg, 73, 83, silver)
    return s, t


def stripes():
    red, white, denim, dark, gold = (206, 58, 56), (244, 240, 232), (62, 98, 172), (44, 70, 132), (238, 184, 50)
    s, t = Cloth(), Cloth()
    s.all(TORSO, white)
    for arm in (RIGHT, LEFT):
        s.rect(arm["U"], 0, 0, 64, 64, red)
        s.band(arm, 0, 108, white)
    for y in range(0, 128, 24):
        s.band(TORSO, y, y + 12, red)
        for arm in (RIGHT, LEFT):
            if y < 108:
                s.band(arm, y, min(y + 12, 108), red)
    s.rect(TORSO["U"], 0, 0, 128, 64, white)
    f, b, u = TORSO["F"], TORSO["B"], TORSO["U"]
    for x in (24, 90):  # straps over the shoulders
        for p in (f, b, u):
            s.rect(p, x, 0, x + 14, 128, denim)
    s.rect(f, 20, 42, 108, 128, denim)
    s.rect(b, 20, 62, 108, 128, denim)
    s.rect(f, 20, 42, 108, 46, dark)
    s.rect(b, 20, 62, 108, 66, dark)
    s.band(TORSO, 92, 128, denim)
    s.rect(TORSO["D"], 0, 0, 128, 64, denim)
    s.rect(f, 42, 60, 86, 90, dark)
    s.rect(f, 45, 63, 83, 87, denim)
    s.star(f, 64, 75, 9, gold)
    for x in (31, 97):
        s.disc(f, x, 48, 7, gold)
        s.disc(f, x, 48, 3, (196, 138, 30))
    trousers(t, denim, denim, (150, 92, 56), (66, 46, 36))
    for leg in (RIGHT, LEFT):
        t.band(leg, 92, 104, (150, 178, 226))
        t.rect(leg["F"], 14, 40, 50, 66, dark)  # knee patch
        t.rect(leg["F"], 17, 43, 47, 63, (84, 122, 196))
    return s, t


def royal():
    wine, dark, gold, black = (124, 40, 72), (90, 26, 52), (232, 182, 62), (40, 40, 54)
    s, t = Cloth(), Cloth()
    s.all(TORSO, wine)
    f, b, u = TORSO["F"], TORSO["B"], TORSO["U"]
    s.poly(f, [(44, 0), (84, 0), (64, 30)], (246, 242, 234))
    s.poly(f, [(58, 4), (70, 4), (66, 26), (62, 26)], black)
    s.poly(f, [(36, 0), (46, 0), (66, 32), (60, 40)], gold)
    s.poly(f, [(92, 0), (82, 0), (62, 32), (68, 40)], gold)
    s.rect(f, 62, 38, 66, 128, dark)
    for y in (50, 70, 90, 110):
        for x in (42, 86):
            s.disc(f, x, y, 6, gold)
            s.disc(f, x, y, 2.5, (190, 136, 34))
    s.star(b, 64, 44, 24, gold)
    s.star(b, 64, 44, 13, wine)
    for x in (0, 96):  # shoulder pieces
        s.rect(u, x, 14, x + 32, 50, gold)
        s.rect(u, x + (0 if x else 4), 18, x + (28 if x else 32), 46, dark)
    s.band(TORSO, 122, 128, gold)
    sleeves(s, wine, wine)
    for arm in (RIGHT, LEFT):
        s.band(arm, 88, 93, gold)
        s.band(arm, 98, 108, gold)
        s.band(arm, 0, 6, gold)
    trousers(t, black, (24, 24, 34), (28, 28, 36), (16, 16, 22))
    t.rect(RIGHT["R"], 26, 0, 38, 104, gold)
    t.rect(LEFT["L"], 26, 0, 38, 104, gold)
    for leg in (RIGHT, LEFT):
        t.band(leg, 104, 107, gold)
    return s, t


def vip():
    purple, dark, gold, white = (92, 44, 168), (62, 28, 118), (240, 192, 70), (246, 243, 238)
    s, t = Cloth(), Cloth()
    s.all(TORSO, purple)
    f, b, u = TORSO["F"], TORSO["B"], TORSO["U"]
    s.poly(f, [(38, 0), (90, 0), (64, 62)], white)
    s.poly(f, [(26, 0), (42, 0), (66, 60), (62, 70), (30, 30)], dark)
    s.poly(f, [(102, 0), (86, 0), (62, 60), (66, 70), (98, 30)], dark)
    for x in (52, 76):  # bow tie
        s.poly(f, [(64, 12), (x, 4), (x, 20)], gold)
    s.disc(f, 64, 12, 4, (196, 138, 30))
    s.rect(f, 63, 70, 65, 128, dark)
    for y in (80, 98):
        s.disc(f, 72, y, 4, gold)
    s.poly(f, [(88, 38), (108, 38), (106, 50), (90, 50)], gold)  # handkerchief
    # Crown on the back.
    s.poly(b, [(34, 34), (47, 50), (64, 26), (81, 50), (94, 34), (88, 74), (40, 74)], gold)
    s.rect(b, 40, 66, 88, 74, (196, 138, 30))
    for x, y in ((34, 32), (64, 24), (94, 32)):
        s.disc(b, x, y, 5, gold)
    s.disc(b, 64, 58, 6, (214, 60, 90))
    s.band(TORSO, 122, 128, gold)
    sleeves(s, purple, white)
    for arm in (RIGHT, LEFT):
        s.band(arm, 94, 100, gold)
    trousers(t, dark, (40, 18, 82), (34, 26, 46), (240, 192, 70))
    t.rect(RIGHT["R"], 28, 0, 36, 104, gold)
    t.rect(LEFT["L"], 28, 0, 36, 104, gold)
    return s, t


def pro():
    teal, dark, white, brown, amber = (28, 120, 130), (30, 42, 58), (240, 243, 245), (142, 92, 52), (244, 160, 40)
    s, t = Cloth(), Cloth()
    s.all(TORSO, white)
    f, b, u = TORSO["F"], TORSO["B"], TORSO["U"]
    s.rect(u, 0, 0, 128, 64, teal)
    for p in (f, b):
        s.poly(p, [(0, 0), (128, 0), (128, 34), (64, 48), (0, 34)], teal)
        s.poly(p, [(0, 34), (64, 48), (128, 34), (128, 40), (64, 54), (0, 40)], amber)
    for p in (TORSO["R"], TORSO["L"]):
        s.rect(p, 0, 0, 64, 34, teal)
        s.rect(p, 0, 34, 64, 40, amber)
    s.poly(f, [(48, 0), (80, 0), (64, 24)], dark)
    s.rect(f, 84, 60, 108, 76, teal)  # badge
    s.rect(f, 87, 63, 105, 73, white)
    # A box with an arrow on the back.
    s.rect(b, 42, 62, 86, 100, (214, 156, 92))
    s.rect(b, 60, 62, 68, 100, (250, 222, 150))
    s.poly(b, [(46, 84), (66, 84), (66, 76), (84, 88), (66, 100), (66, 92), (46, 92)], teal)
    s.band(TORSO, 118, 128, dark)
    s.band(TORSO, 108, 122, brown)  # tool belt
    s.rect(f, 54, 105, 74, 125, amber)
    s.rect(f, 58, 109, 70, 121, brown)
    sleeves(s, white, teal, 64)
    for arm in (RIGHT, LEFT):
        s.band(arm, 0, 16, teal)
        s.band(arm, 96, 128, dark)  # gloves
        s.band(arm, 96, 101, amber)
        s.rect(arm["D"], 0, 0, 64, 64, dark)
    trousers(t, dark, dark, (150, 92, 56), (60, 42, 34))
    for leg in (RIGHT, LEFT):
        t.rect(leg["F"], 12, 42, 52, 70, teal)
        t.rect(leg["F"], 16, 46, 48, 66, (44, 150, 160))
    t.rect(RIGHT["R"], 14, 12, 50, 36, (44, 58, 78))
    t.rect(LEFT["L"], 14, 12, 50, 36, (44, 58, 78))
    return s, t


def harness():
    gray, dark, orange, black, silver = (74, 80, 94), (46, 50, 62), (240, 118, 30), (30, 32, 40), (206, 212, 222)
    s, t = Cloth(), Cloth()
    s.all(TORSO, gray)
    f, b, u = TORSO["F"], TORSO["B"], TORSO["U"]
    s.poly(f, [(46, 0), (82, 0), (64, 18)], dark)
    for p in (f, b):  # lifting straps, crossed on the back
        if p is f:
            for x in (22, 90):
                s.rect(p, x, 0, x + 16, 128, orange)
                s.rect(p, x + 6, 0, x + 10, 128, (255, 196, 120))
        else:
            s.poly(p, [(22, 0), (40, 0), (106, 96), (106, 128), (88, 96)], orange)
            s.poly(p, [(106, 0), (88, 0), (22, 96), (22, 128), (40, 96)], orange)
            s.disc(p, 64, 50, 13, silver)
            s.disc(p, 64, 50, 7, dark)
    for x in (22, 90):
        s.rect(u, x, 0, x + 16, 64, orange)
    s.rect(f, 22, 44, 106, 58, orange)
    s.rect(f, 54, 40, 74, 62, silver)
    s.rect(f, 59, 45, 69, 57, dark)
    s.band(TORSO, 98, 120, black)
    s.rect(f, 50, 96, 78, 122, silver)
    s.rect(f, 56, 102, 72, 116, black)
    sleeves(s, gray, dark, 72)
    for arm in (RIGHT, LEFT):
        s.band(arm, 88, 128, black)  # gloves
        s.band(arm, 88, 94, orange)
        s.rect(arm["D"], 0, 0, 64, 64, black)
    trousers(t, dark, black, (196, 140, 70), (52, 42, 40))
    for leg in (RIGHT, LEFT):
        t.rect(leg["F"], 10, 40, 54, 72, black)
        t.disc(leg["F"], 32, 56, 12, orange)
        t.disc(leg["F"], 32, 56, 7, black)
        t.band(leg, 88, 92, orange)
    return s, t


UNIFORMS = {"UniformSafety": safety, "UniformStripes": stripes, "UniformRoyal": royal, "UniformVip": vip, "UniformPro": pro, "UniformHarness": harness}


# ---- hats -----------------------------------------------------------------------------------------------------------
def lathe(b, profile, color, segments=28, deep=1.06, bend=None):
    """Turns (radius, height) points round the Z axis; `deep` stretches it front to back, `bend` moves each point."""
    rings = []
    for r, z in profile:
        ring = []
        for i in range(segments if r > 1e-6 else 1):
            a = 2 * math.pi * i / segments
            p = Vector((r * math.sin(a), r * math.cos(a) * deep, z))
            ring.append(b.bm.verts.new(bend(p) if bend else p))
        rings.append(ring)
    faces = []
    for lo, hi in zip(rings, rings[1:]):
        for i in range(segments):
            j = (i + 1) % segments
            # This order faces outwards: Roblox does not draw the back of a face.
            quad = [hi[i % len(hi)], hi[j % len(hi)], lo[j % len(lo)], lo[i % len(lo)]]
            quad = [v for k, v in enumerate(quad) if v not in quad[:k]]
            if len(quad) > 2:
                faces.append(b.bm.faces.new(quad))
    for f in faces:
        f.normal_update()
    # Outside out: the profile runs from the inner lower edge outwards and up.
    b._paint(faces, color)
    return faces


def dome(r, z0, z1, n=7, start=0.0):
    return [(r * math.cos(a), z0 + (z1 - z0) * math.sin(a)) for a in (start + (math.pi / 2 - start) * i / n for i in range(n + 1))]


def hard_hat():
    b = K.Builder("HardHat")
    lathe(b, [(0.6, 0.2), (0.72, 0.2)] + dome(0.72, 0.26, 0.98), "yellow")

    def peak(p):
        front = max(0.0, p.y / 0.85)
        return Vector((p.x, p.y + 0.24 * front**2, p.z - 0.05 * front))

    lathe(b, [(0.62, 0.19), (0.84, 0.17), (0.86, 0.2), (0.84, 0.23), (0.7, 0.27)], "yellow", bend=peak)
    for x, w in ((0.0, 0.16), (-0.27, 0.09), (0.27, 0.09)):  # ribs from front to back
        pts = []
        for i in range(13):
            a = math.pi * (0.1 + 0.8 * i / 12)
            k = math.sqrt(max(0.0, 1 - (x / 0.72) ** 2))
            pts.append((math.cos(a) * 0.76 * k, 0.26 + math.sin(a) * 0.735 * k + 0.02))
        for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
            b.box((x, (y0 + y1) / 2, (z0 + z1) / 2), (w, math.hypot(y1 - y0, z1 - z0) + 0.05, 0.07), "yellow", (0, math.degrees(math.atan2(z1 - z0, y1 - y0)), 0), bevel=0.02)
    b.box((0, 0.76, 0.44), (0.34, 0.1, 0.26), "white", (0, 14, 0), bevel=0.03)
    b.box((0, 0.815, 0.44), (0.18, 0.05, 0.15), "cardboard", (0, 14, 0), bevel=0.01)
    return b.finish()


def beanie():
    b = K.Builder("Beanie")
    lathe(b, [(0.6, 0.3)] + dome(0.69, 0.32, 1.04), "fabric_teal", bend=lambda p: Vector((p.x, p.y - 0.12 * max(0.0, p.z - 0.5), p.z)))
    n = 24
    for i in range(n):  # knitted cuff
        a = 2 * math.pi * i / n
        b.box((0.7 * math.sin(a), 0.7 * math.cos(a) * 1.06, 0.31), (0.2, 0.13, 0.3), "offwhite", (-math.degrees(a), 0, 0), bevel=0.045)
    b.sphere((0, -0.07, 1.12), 0.2, "offwhite", segments=14, rings=10)
    return b.finish()


def cowboy_hat():
    b = K.Builder("CowboyHat")

    def brim(p):
        return Vector((p.x * 0.96, p.y, p.z + 0.34 * abs(p.x) ** 2.2 - 0.1 * max(0.0, abs(p.y) - 0.6)))

    lathe(b, [(0.58, 0.26), (1.16, 0.24), (1.2, 0.28), (1.16, 0.32), (0.6, 0.34)], "leather", 36, bend=brim)

    def crease(p):
        top = max(0.0, (p.z - 0.6) / 0.6)
        dent = 0.2 * top * math.exp(-((p.x / 0.17) ** 2))
        return Vector((p.x * (1 - 0.12 * top), p.y, p.z - dent + 0.1 * top * abs(p.y)))

    lathe(b, [(0.7, 0.28), (0.67, 0.55), (0.63, 0.85), (0.58, 1.06), (0.45, 1.17), (0.28, 1.2), (0.14, 1.2), (0, 1.2)], "leather", 36, bend=crease)
    lathe(b, [(0.7, 0.33), (0.735, 0.34), (0.72, 0.5), (0.68, 0.51)], "wood_dark", 36)
    b.extrude_x([(0.76, 0.34), (0.8, 0.34), (0.8, 0.5), (0.76, 0.5)], 0.2, "yellow", bevel=0.015)
    return b.finish()


def box_hat():
    b = K.Builder("BoxHat")
    tilt = (8, 0, -7)
    b.box((0.03, 0, 0.98), (1.34, 1.16, 0.86), "cardboard", tilt, bevel=0.03)
    b.box((0.03, 0, 0.98), (0.3, 1.18, 0.88), "tape", tilt, bevel=0.03)
    b.box((-0.36, 0.55, 0.9), (0.3, 0.06, 0.24), "red", tilt, bevel=0.01)
    for x in (-1, 1):
        b.box((0.03 + x * 0.66, 0.06 * x, 1.1 - 0.08 * x), (0.06, 0.4, 0.14), "wood_dark", tilt, bevel=0.02)
    return b.finish()


def vip_crown():
    b = K.Builder("VipCrown")
    lathe(b, [(0.62, 0.3), (0.74, 0.3), (0.76, 0.34), (0.74, 0.38), (0.72, 0.5), (0.72, 0.54), (0.64, 0.54), (0.62, 0.3)], "yellow", 32)
    n = 8
    for i in range(n):
        a = 2 * math.pi * i / n
        high = 0.98 if i % 2 == 0 else 0.84
        # A point: a slab that gets narrow towards the top and leans out a little.
        out, along = Vector((math.sin(a), math.cos(a) * 1.06, 0)), Vector((math.cos(a), -math.sin(a) * 1.06, 0))
        verts = []
        for r in (0.66, 0.74):
            low = r - 0.01
            verts += [b.bm.verts.new(out * low + along * w + Vector((0, 0, 0.5))) for w in (-0.29, 0.29)]
            verts.append(b.bm.verts.new(out * (r + 0.07) + Vector((0, 0, high))))
        i0, i1, i2, o0, o1, o2 = verts
        faces = [b.bm.faces.new(q) for q in ((o0, o1, o2), (i1, i0, i2), (o1, i1, i2, o2), (i0, o0, o2, i2), (i0, i1, o1, o0))]
        centre = out * 0.72 + Vector((0, 0, 0.65))
        for face in faces:
            face.normal_update()
            if face.normal.dot(face.calc_center_median() - centre) < 0:
                face.normal_flip()
        b._paint(faces, "yellow")
        b.sphere(out * 0.79 + Vector((0, 0, high + 0.03)), 0.075, "red" if i % 2 == 0 else "yellow", segments=10, rings=6)
        b.sphere(out * 0.735 + Vector((0, 0, 0.43)), 0.055, "white" if i % 2 else "brand_blue", segments=8, rings=6)
    lathe(b, [(0.55, 0.42)] + dome(0.62, 0.44, 0.86), "maroon", 24)
    return b.finish()


HATS = [hard_hat, beanie, cowboy_hat, box_hat]
CROWN = [vip_crown]


# ---- previews -------------------------------------------------------------------------------------------------------
def picture_material(name):
    img = bpy.data.images.load(os.path.join(OUT, f"{name}.png"))
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n = m.node_tree.nodes.new("ShaderNodeTexImage")
    n.image = img
    m.node_tree.nodes.active = n
    return m


def block(size, at, panels, material, grow=0.0):
    """A body part with a clothing picture on it. Front is +Y, the person's right hand is on -X here."""
    x, y, z = (s / 2 + grow for s in size)
    corners = {
        "F": [(-x, y, z), (x, y, z), (x, y, -z), (-x, y, -z)],
        "B": [(x, -y, z), (-x, -y, z), (-x, -y, -z), (x, -y, -z)],
        "R": [(-x, -y, z), (-x, y, z), (-x, y, -z), (-x, -y, -z)],
        "L": [(x, y, z), (x, -y, z), (x, -y, -z), (x, y, -z)],
        "U": [(-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)],
        "D": [(-x, y, -z), (x, y, -z), (x, -y, -z), (-x, -y, -z)],
    }
    me = bpy.data.meshes.new("block")
    verts, faces = [], []
    for quad in corners.values():
        faces.append(range(len(verts), len(verts) + 4))
        verts += [Vector(p) + Vector(at) for p in quad]
    me.from_pydata(verts, [], [list(f) for f in faces])
    uv = me.uv_layers.new()
    for side, face in zip(corners, me.polygons):
        px, py, w, h = panels[side]
        for loop, (u, v) in zip(face.loop_indices, ((0, 0), (1, 0), (1, 1), (0, 1))):
            uv.data[loop].uv = ((px + u * w) / W, 1 - (py + v * h) / H)
    me.materials.append(material)
    o = bpy.data.objects.new("block", me)
    bpy.context.scene.collection.objects.link(o)
    return o


def person(uniform):
    """A block figure in a uniform, with its head at the origin."""
    skin = K.Builder("Skin")
    for x in (-1.5, 1.5):
        skin.box((x, 0, -1.6), (0.96, 0.96, 1.96), "wood_light")
    skin.cylinder((0, 0, 0), 0.6, 1.2, "wood_light", segments=32)
    for x in (-0.18, 0.18):
        skin.box((x, 0.58, 0.02), (0.09, 0.1, 0.2), "charcoal", bevel=0.03)
    parts = [skin.finish()]
    shirt, pants = picture_material(f"{uniform}_Shirt"), picture_material(f"{uniform}_Pants")
    parts.append(block((2, 1, 2), (0, 0, -1.6), TORSO, shirt, 0.02))
    for side, limb in ((-1, RIGHT), (1, LEFT)):
        arm = {k: (x, y, w, h if k in "UD" else 108) for k, (x, y, w, h) in limb.items()}
        parts.append(block((1, 1, 2 * 108 / 128), (side * 1.5, 0, -1.6 + 20 / 128), arm, shirt, 0.01))
        parts.append(block((1, 1, 2), (side * 0.5, 0, -3.6), limb, pants))
    return parts


def make():
    for name in PAINTS:
        paint(name)
    for name, sew in UNIFORMS.items():
        shirt, pants = sew()
        shirt.save(f"{name}_Shirt")
        pants.save(f"{name}_Pants")
    for file, designs in (("Hats", HATS), ("Crown", CROWN)):
        K.reset_scene()
        hats = [hat() for hat in designs]
        K.export_glb(hats, os.path.join(OUT, f"{file}.glb"))
        K.write_manifest(hats, os.path.join(OUT, f"{file}.json"), extra={"origin": "the middle of a 1.2 stud head"})
        for h in hats:
            print("HAT", K.stats(h))


def preview_people():
    hats = [*HATS, *CROWN]
    for i, uniform in enumerate(UNIFORMS):
        hat = CROWN[0] if uniform == "UniformVip" else hats[i % len(HATS)]
        K.reset_scene()
        shown = person(uniform) + [hat()]
        for name, side in (("", 1.0), ("_back", -1.0)):
            K.render_preview(shown, os.path.join(OUT, f"preview_{uniform}{name}.png"), (560, 760), (-0.5 * side, side, 0.25))


def preview_trucks():
    for name in PAINTS:
        K.reset_scene()
        bpy.ops.import_scene.gltf(filepath=os.path.join(K.EXPORT_ROOT, "vehicles", "Fleet.glb"))
        truck = next(o for o in bpy.context.scene.objects if o.name == "ME_MediumTruck")
        for o in [o for o in bpy.context.scene.objects if o is not truck]:
            bpy.data.objects.remove(o)
        truck.data.materials.clear()
        truck.data.materials.append(picture_material(name))
        K.render_preview([truck], os.path.join(OUT, f"preview_{name}.png"), (640, 460), (-0.9, 1.0, 0.5))


if __name__ == "__main__":  # ui/products.py uses the functions above
    part = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else ""
    {"": make, "people": preview_people, "trucks": preview_trucks}[part]()
