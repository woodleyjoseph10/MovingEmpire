"""Shop, apartment and civic building shells. **No two buildings may look alike.**

DESIGNS is one row per building. Each row picks its size, floors, roof, windows, shopfront, awning, trim and rooftop
feature; `check_unique` stops the export when two rows are too alike. Facade paint is a separate tinted mesh.

Run: ME_STYLE=m7 blender -b --factory-startup --python buildings.py [-- --export]
Buildings face +Y with the origin at ground level under their centre. Exports Buildings.glb and
tools/looktest/Buildings.luau (size, paint and signs, which Studio draws as text).
"""

import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "lib")]
import me_kit as K  # noqa: E402

OUT = os.path.join(K.EXPORT_ROOT, "looktest")
LUAU = os.path.join(HERE, "..", "..", "..", "tools", "looktest", "Buildings.luau")
PAINT, TRIM = "brand_blue", "white"


def bx(b, x0, x1, y0, y1, z0, z1, c, bevel=None, seg=1):
    b.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), c, bevel=bevel, segments=seg)


class Facade:
    """Places detail on the four walls of a W x D block. u runs along the wall, `d` is outwards."""

    def __init__(self, b, w, d):
        self.b, self.w, self.d = b, w, d
        self.x = self.y = 0.0

    def box(self, side, u0, u1, d0, d1, z0, z1, c, bevel=None, seg=1):
        hw, hd = self.w / 2, self.d / 2
        spans = {
            "F": (u0, u1, hd + d0, hd + d1),
            "B": (u0, u1, -hd - d1, -hd - d0),
            "R": (hw + d0, hw + d1, u0, u1),
            "L": (-hw - d1, -hw - d0, u0, u1),
        }
        bx(self.b, *spans[side], z0, z1, c, bevel, seg)

    def panel(self, side, u0, u1, d0, d1, z0, z1, c):
        """A box without its back face, which nobody can see."""
        hw, hd = self.w / 2, self.d / 2
        x0, x1, y0, y1 = {"F": (u0, u1, hd + d0, hd + d1), "B": (u0, u1, -hd - d1, -hd - d0), "R": (hw + d0, hw + d1, u0, u1), "L": (-hw - d1, -hw - d0, u0, u1)}[side]
        x0, x1, y0, y1 = x0 + self.x, x1 + self.x, y0 + self.y, y1 + self.y
        v = [self.b.bm.verts.new(p) for p in ((x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1))]
        faces = {"down": (0, 3, 2, 1), "up": (4, 5, 6, 7), "B": (0, 1, 5, 4), "F": (2, 3, 7, 6), "R": (1, 2, 6, 5), "L": (3, 0, 4, 7)}
        hidden = {"F": "B", "B": "F", "R": "L", "L": "R"}[side]
        self.b._paint([self.b.bm.faces.new([v[i] for i in ring]) for name, ring in faces.items() if name != hidden], c)

    def pane(self, side, u0, u1, d, z0, z1, c):
        hw, hd = self.w / 2 + d, self.d / 2 + d
        p = {"F": ((u1, hd), (u0, hd)), "B": ((u0, -hd), (u1, -hd)), "R": ((hw, u0), (hw, u1)), "L": ((-hw, u1), (-hw, u0))}[side]
        ring = [(p[0], z0), (p[1], z0), (p[1], z1), (p[0], z1)]
        self.b._paint([self.b.bm.faces.new([self.b.bm.verts.new((x + self.x, y + self.y, z)) for (x, y), z in ring])], c)

    def behind(self, side, u0, u1, z0, z1):
        """Glass deep in its frame, with a blind or curtains behind it: no two windows in a row are the same."""
        k = int(abs(u0 * 7.3 + z0 * 3.1 + self.w * 1.7 + "FBRL".index(side) * 5)) % 9
        w, h = u1 - u0, z1 - z0
        self.pane(side, u0, u1, 0.06, z0, z1, "glass_dark" if k in (2, 7) else "glass")
        if k in (1, 4, 6):
            self.pane(side, u0, u1, 0.09, z0 + h * {1: 0.72, 4: 0.5, 6: 0.84}[k], z1, "offwhite")
        elif k in (3, 8):
            for a, b in ((u0, u0 + w * 0.2), (u1 - w * 0.2, u1)):
                self.pane(side, a, b, 0.09, z0, z1, "fabric_beige" if k == 3 else "gray_light")

    def window(self, side, u, z, w, h, arched=False, box_color=None):
        lo, hi, front = u - w / 2, u + w / 2, side == "F"
        self.behind(side, lo, hi, z, z + h)
        for a, b in ((lo - 0.45, lo), (hi, hi + 0.45)):
            self.panel(side, a, b, 0, 0.55, z, z + h, TRIM)
        self.panel(side, lo - 0.45, hi + 0.45, 0, 0.55, z + h, z + h + 0.5, TRIM)
        self.panel(side, lo, hi, 0, 0.3, z + h * 0.54, z + h * 0.54 + 0.22, TRIM)
        if front:
            self.panel(side, u - 0.11, u + 0.11, 0, 0.26, z, z + h, TRIM)
            self.panel(side, lo - 0.6, hi + 0.6, 0, 0.6, z - 0.75, z - 0.45, TRIM)
        self.panel(side, lo - 0.8, hi + 0.8, 0, 0.9, z - 0.45, z, TRIM)
        if arched:
            self.panel(side, lo - 0.6, hi + 0.6, 0, 0.65, z + h + 0.5, z + h + 0.85, TRIM)
            self.panel(side, lo - 1.0, hi + 1.0, 0, 1.0, z + h + 0.85, z + h + 1.2, TRIM)
            if front:
                self.panel(side, u - 0.45, u + 0.45, 0, 0.85, z + h, z + h + 1.0, TRIM)
        if box_color:
            self.panel(side, lo, hi, 0.55, 1.6, z - 0.2, z + 0.7, "wood_dark")
            for k in range(6):
                p = lo + (k + 0.5) * w / 6
                self.b.sphere((p, self.d / 2 + 1.15, z + 0.95), 0.5, ("green", "leaf_dark", "leaf_light")[k % 3], segments=6, rings=4)
                self.b.sphere((p + 0.15, self.d / 2 + 1.45, z + 1.2), 0.2, box_color if k % 2 else "white", segments=5, rings=3)

    def ring(self, u, z, r0, r1, d, c, a0=0, a1=360, seg=20):
        """A round frame on the front."""
        n = max(4, round(seg * (a1 - a0) / 360))
        y = self.d / 2 + self.y
        at = lambda r, k, o: (u + self.x + r * math.cos(math.radians(a0 + (a1 - a0) * k / n)), y + o, z + r * math.sin(math.radians(a0 + (a1 - a0) * k / n)))  # noqa: E731
        faces = []
        for k in range(n):
            for pts in ((at(r1, k, d), at(r0, k, d), at(r0, k + 1, d), at(r1, k + 1, d)), (at(r0, k, d), at(r0, k, 0), at(r0, k + 1, 0), at(r0, k + 1, d)), (at(r1, k, 0), at(r1, k, d), at(r1, k + 1, d), at(r1, k + 1, 0))):
                faces.append(self.b.bm.faces.new([self.b.bm.verts.new(p) for p in pts]))
        self.b._paint(faces, c)

    def band(self, z0, z1, out, c, bevel=0.15):
        if c == TRIM and z1 - z0 > 0.8:  # a second, smaller step under a thick one
            self.band(z0 - 0.4, z0, out * 0.55, c, 0)
        hw, hd = self.w / 2 + out, self.d / 2 + out
        for y in (hd, -hd):
            s = 1 if y > 0 else -1
            bx(self.b, -hw, hw, y - s * (out + 0.2), y, z0, z1, c, bevel)
        for x in (hw, -hw):
            s = 1 if x > 0 else -1
            bx(self.b, x - s * (out + 0.2), x, -hd, hd, z0, z1, c, bevel)

    def quoins(self, z0, z1, c):
        k, z = 0, z0
        while z + 1.3 < z1:
            long = 1.9 if k % 2 else 1.2
            for x in (-1, 1):
                for y in (1,):  # street corners only
                    cx, cy = x * (self.w / 2 + 0.2), y * (self.d / 2 + 0.2)
                    bx(self.b, *sorted((cx, cx - x * long)), *sorted((cy, cy - y * (3.1 - long))), z, z + 1.2, c, 0.14)
            k, z = k + 1, z + 1.35


def awning(f, side, u0, u1, z, depth, color):
    """Striped awning built from rounded slats with a scalloped edge."""
    n = max(4, round((u1 - u0) / 1.3))
    w = (u1 - u0) / n
    for i in range(n):
        c = color if i % 2 == 0 else TRIM
        a, b0 = u0 + i * w, u0 + (i + 1) * w
        for k in range(4):
            f.box(side, a, b0, depth * k / 4, depth * (k + 1) / 4 + 0.05, z - 0.45 * k - 0.25, z - 0.45 * k + 0.2, c, 0)
        f.box(side, a + 0.03, b0 - 0.03, depth - 0.15, depth + 0.1, z - 2.4, z - 1.3, c, 0.12)


def ac_unit(b, x, y, z, s=1.0):
    """A rooftop unit: louvres, a fan under a guard, a duct into the roof."""
    w, d, h = 2.1 * s, 1.35 * s, 2.3 * s
    bx(b, x - w, x + w, y - d * 0.8, y + d * 0.8, z, z + 0.35, "gray_dark", 0)
    bx(b, x - w, x + w, y - d, y + d, z + 0.3, z + h, "gray_light", 0.06)
    for side in (-1, 1):
        for k in range(4):
            zz = z + 0.6 + k * (h - 1.0) / 4
            bx(b, x - w * 0.85, x + w * 0.2, *sorted((y + side * d, y + side * (d + 0.08))), zz, zz + 0.16, "gray_dark", 0)
    b.cylinder((x - w * 0.35, y, z + h + 0.12), d * 0.72, 0.26, "gray", segments=14)
    b.cylinder((x - w * 0.35, y, z + h + 0.2), d * 0.6, 0.14, "charcoal", segments=14)
    bx(b, x + w * 0.35, x + w * 0.85, y - d * 0.5, y + d * 0.5, z + h, z + h + 0.7 * s, "steel", 0)
    bx(b, x + w * 0.35, x + w * 1.7, y - d * 0.5, y + d * 0.5, z + h + 0.2 * s, z + h + 0.9 * s, "steel", 0)
    bx(b, x + w * 1.35, x + w * 1.7, y - d * 0.5, y + d * 0.5, z, z + h + 0.3 * s, "steel", 0)


def services(b, w, d, z, seed):
    """What stands on a real flat roof, in the back half: stair house, air handling, vents, a skylight, an aerial."""
    rnd = random.Random(seed)
    s = -1 if rnd.random() < 0.5 else 1
    x, y = s * (w / 2 - 5.2), -d / 2 + 5.0
    bx(b, x - 2.7, x + 2.7, y - 2.4, y + 2.4, z, z + 6.6, PAINT, 0)
    bx(b, x - 3.0, x + 3.0, y - 2.7, y + 2.7, z + 6.6, z + 7.1, "gray_light", 0)
    bx(b, x - 1.1, x + 1.1, y + 2.4, y + 2.55, z + 0.1, z + 5.6, "metal_green", 0)
    ac_unit(b, -s * (w / 2 - 6), -d / 2 + 4.6, z, 1.15)
    if w > 26:
        ac_unit(b, -s * 1.0, -d / 2 + 4.2, z, 0.9)
    for k in range(3):
        px, py, h = s * (1.5 + k * 1.5), -0.6 - rnd.random() * 1.6, rnd.uniform(1.2, 2.3)
        b.cylinder((px, py, z + h / 2), 0.2, h, "steel", segments=7)
        b.cone((px, py, z + h + 0.15), 0.42, 0.12, 0.34, "steel", segments=7)
    px = -s * (w / 2 - 6.5)
    bx(b, px - 2.6, px + 2.6, 0.2, 3.8, z, z + 0.7, "gray", 0)
    b.gable((px, 2.0, z + 1.25), (5.0, 3.4, 1.1), "glass")
    b.cylinder((x, y, z + 10), 0.1, 6, "steel", segments=5)
    for k in range(3):
        bx(b, x - 1.1 + k * 0.25, x + 1.1 - k * 0.25, y - 0.05, y + 0.05, z + 10.4 + k * 0.9, z + 10.5 + k * 0.9, "steel", 0)


def hang(f, draw, u, z, size=3.2):
    """A shop's own emblem on an iron bracket, turned to the people on the sidewalk."""
    b, before = f.b, set(f.b.bm.verts)
    draw(b, 0, 0, 0)
    new = [v for v in b.bm.verts if v not in before]
    lo = [min(v.co[i] for v in new) for i in range(3)]
    hi = [max(v.co[i] for v in new) for i in range(3)]
    k = size / max(hi[0] - lo[0], hi[2] - lo[2])
    y = f.d / 2 + 0.5 + size / 2
    for v in new:
        p = [(v.co[i] - (lo[i] + hi[i]) / 2) * k for i in range(3)]
        v.co = (u - p[1] * 0.7, y + p[0], z + p[2])
    top = z + (hi[2] - lo[2]) * k / 2 + 0.35
    bx(b, u - 0.09, u + 0.09, f.d / 2, y + size / 2, top, top + 0.18, "charcoal", 0)
    bx(b, u - 0.2, u + 0.2, f.d / 2, f.d / 2 + 0.15, top - 1.1, top + 0.5, "charcoal", 0)
    bx(b, u - 0.04, u + 0.04, y - 0.05, y + 0.05, top - 0.6, top, "charcoal", 0)


def water_tower(b, x, y, z):
    for dx in (-1.6, 1.6):
        for dy in (-1.6, 1.6):
            bx(b, x + dx - 0.18, x + dx + 0.18, y + dy - 0.18, y + dy + 0.18, z, z + 3.6, "gray_dark", 0.05)
    b.cylinder((x, y, z + 6.0), 2.7, 5.0, "wood", segments=16)
    for dz in (4.3, 7.6):
        b.cylinder((x, y, z + dz), 2.8, 0.35, "gray_dark", segments=16)
    b.cone((x, y, z + 9.5), 3.1, 0.3, 2.2, "roof_red", segments=16)


def bakery():
    """Three-storey corner bakery."""
    b = K.Builder("Bakery")
    w, d, g, fh, floors = 34.0, 30.0, 13.0, 11.0, 2
    top = g + fh * floors
    bx(b, -w / 2, w / 2, -d / 2, d / 2, 0, top, PAINT, 0.12)
    f = Facade(b, w, d)
    f.band(0, 1.2, 0.35, "gray", 0.12)
    f.band(g - 1.4, g, 0.6, TRIM)
    f.band(top - 1.0, top + 0.3, 0.7, TRIM)
    f.band(top + 0.3, top + 2.0, 0.35, PAINT)
    f.band(top + 1.9, top + 2.6, 0.75, TRIM)
    f.quoins(g + 0.2, top - 1.0, TRIM)
    for side, half in (("F", w / 2), ("R", d / 2)):
        # Shop front: wood frame, big panes, counter with treats behind the glass.
        f.box(side, -half + 1.6, half - 1.6, 0, 0.35, 1.0, 10.2, "wood_dark", 0.12)
        spans = [(-half + 2.2, -3.4), (3.4, half - 2.2)] if side == "F" else [(-half + 2.2, half - 2.2)]
        for u0, u1 in spans:
            f.box(side, u0, u1, 0.3, 0.4, 2.8, 9.6, "glass", 0)
            f.box(side, u0, u1, 0.35, 1.2, 1.2, 2.6, "wood", 0.18)
            m = u0 + 3.6
            while m < u1 - 1.5:
                f.box(side, m - 0.16, m + 0.16, 0.3, 0.55, 2.6, 9.7, "wood_dark", 0.05)
                m += 3.6
            for k in range(int((u1 - u0) / 1.7)):
                p = u0 + 0.9 + k * 1.7
                f.box(side, p - 0.5, p + 0.5, 0.42, 0.75, 2.6, 3.3, ("mustard", "sign_pink", "wood_light")[k % 3], 0)
        awning(f, side, -half + 1.2, half - 1.2, 11.5, 4.2, "sign_pink")
    f.box("F", -2.9, 2.9, 0.25, 0.55, 0.3, 9.9, TRIM, 0.12)
    f.box("F", -2.3, 2.3, 0.45, 0.75, 0.4, 9.2, "sign_pink", 0.12)
    f.box("F", -1.6, 1.6, 0.7, 0.8, 3.6, 8.4, "glass", 0)
    f.box("F", 1.5, 1.85, 0.75, 1.1, 3.2, 5.2, "yellow", 0.1)
    for fl in range(floors):
        z = g + fl * fh + 2.6
        for u in (-11.2, -3.75, 3.75, 11.2):
            f.window("F", u, z, 4.2, 5.6, arched=True, box_color="yellow" if fl == 0 else None)
        for side in "RLB":
            for u in (-9.5, 0, 9.5):
                f.window(side, u, z, 4.2, 5.6, arched=side == "R")
    for u in (-7.5, 7.5):
        panes(f, "L", u - 2.7, u + 2.7, 3.0, 9.6, "wood_dark")
    board(f, 0, g + 1.6, 0.9, board_size(2.8))
    bx(b, -w / 2 + 0.5, w / 2 - 0.5, -d / 2 + 0.5, d / 2 - 0.5, top - 0.2, top + 0.4, "gray", 0)
    services(b, w, d, top + 0.4, "Bakery")
    return b.finish_parts({"Paint": [PAINT]})


def walkup():
    """Four-storey walk-up over a shop, with a fire escape and a water tower."""
    b = K.Builder("Walkup")
    w, d, g, fh, floors = 26.0, 30.0, 12.0, 10.5, 3
    top = g + fh * floors
    bx(b, -w / 2, w / 2, -d / 2, d / 2, 0, top, PAINT, 0.12)
    f = Facade(b, w, d)
    f.band(0, 1.2, 0.35, "gray", 0.12)
    f.band(g - 1.2, g, 0.6, TRIM)
    for k in range(1, floors):
        f.band(g + k * fh - 0.3, g + k * fh + 0.3, 0.3, TRIM, 0.12)
    f.band(top - 1.6, top, 0.5, "terracotta")
    f.band(top, top + 1.2, 1.1, TRIM, 0.25)
    for k in range(8):  # cornice brackets
        u = -w / 2 + 1.6 + k * (w - 3.2) / 7
        f.box("F", u - 0.4, u + 0.4, 0.2, 1.0, top - 1.7, top + 0.2, TRIM, 0.12)
    f.box("F", -w / 2 + 1.5, w / 2 - 1.5, 0, 0.35, 0.8, 9.6, "navy", 0.12)
    for u0, u1 in ((-11, -2.2), (5.4, 11)):
        f.box("F", u0, u1, 0.3, 0.4, 2.4, 8.9, "glass", 0)
        f.box("F", u0 - 0.1, u1 + 0.1, 0.35, 0.9, 1.0, 2.4, "brand_blue_light", 0.15)
    f.box("F", -0.9, 4.1, 0.25, 0.6, 0.3, 9.2, TRIM, 0.12)
    f.box("F", -0.4, 3.6, 0.5, 0.75, 0.4, 8.6, "mustard", 0.12)
    f.box("F", 0.2, 3.0, 0.7, 0.8, 3.4, 7.9, "glass", 0)
    awning(f, "F", -w / 2 + 1.0, w / 2 - 1.0, 10.9, 3.6, "brand_orange")
    for fl in range(floors):
        z = g + fl * fh + 2.4
        for u in (-8.2, 0, 8.2):
            f.window("F", u, z, 3.8, 5.4, arched=fl == floors - 1, box_color="coral" if (fl, u) in ((0, -8.2), (1, 8.2)) else None)
        for side in "LRB":
            for u in (-9, 0, 9):
                f.window(side, u, z, 3.8, 5.4)
    for side in "RL":
        for u in (-7.5, 7.5):
            panes(f, side, u - 2.7, u + 2.7, 3.0, 8.6, "navy")
    # Fire escape on the street front: landings, rails and zigzag ladders.
    for fl in range(floors):
        z = g + fl * fh + 1.6
        f.box("F", -2.9, 11.2, 0.5, 3.4, z - 0.25, z, "gray_dark", 0.08)
        f.box("F", -2.9, 11.2, 3.2, 3.4, z + 2.6, z + 2.85, "gray_dark", 0.06)
        for k in range(15):
            u = -2.8 + k * 1.0
            f.box("F", u - 0.07, u + 0.07, 3.24, 3.38, z, z + 2.6, "gray_dark", 0)
        if fl < floors - 1:
            for k in range(11):
                u = 2.0 + k * 0.52
                f.box("F", u - 0.3, u + 0.3, 1.2, 2.6, z + 0.5 + k * 0.94, z + 0.68 + k * 0.94, "gray_dark", 0)
    bx(b, -w / 2 + 0.5, w / 2 - 0.5, -d / 2 + 0.5, d / 2 - 0.5, top - 0.2, top + 0.3, "gray", 0)
    water_tower(b, -5, -5, top + 0.3)
    ac_unit(b, 6.5, -4, top + 0.3)
    bx(b, 3, 9, 5, 11, top, top + 5, "terracotta", 0.2)
    bx(b, 2.6, 9.4, 4.6, 11.4, top + 5, top + 5.7, TRIM, 0.2)
    return b.finish_parts({"Paint": [PAINT]})


# ---------------------------------------------------------------------------------------------
# Signs: a square picture in a thick white frame
def board_size(h):
    """How large the board is, from the height of the building's sign band."""
    return min(max(h * 1.65, 3.8), 7)


def board(f, x, z, out, s):
    f.box("F", x - s / 2, x + s / 2, out - 0.4, out + 0.45, z - s / 2, z + s / 2, TRIM, 0.3, 2)
    s -= 0.9
    f.box("F", x - s / 2, x + s / 2, out + 0.2, out + 0.7, z - s / 2, z + s / 2, "brand_blue", 0.12)


# Parts the designs choose from
# ---------------------------------------------------------------------------------------------
def panes(f, side, u0, u1, z0, z1, frame, step=3.6):
    """Shop glass set back between posts, with a row of small panes on top."""
    for a, b0, c0, c1 in ((u0 - 0.4, u0, z0 - 0.4, z1 + 0.4), (u1, u1 + 0.4, z0 - 0.4, z1 + 0.4), (u0, u1, z0 - 0.4, z0), (u0, u1, z1, z1 + 0.4)):
        f.panel(side, a, b0, 0, 0.6, c0, c1, frame)
    f.pane(side, u0, u1, 0.06, z0, z1, "glass")
    n = max(1, round((u1 - u0) / step))
    for i in range(1, n):
        m = u0 + (u1 - u0) * i / n
        f.panel(side, m - 0.14, m + 0.14, 0, 0.5, z0, z1, frame)
    if z1 - z0 > 4.5:
        f.panel(side, u0, u1, 0, 0.45, z1 - 1.7, z1 - 1.45, frame)


def shop_door(f, u, color, h=9.0, double=False):
    w = 2.9 if double else 2.1
    f.box("F", u - w - 0.6, u + w + 0.6, 0.2, 0.6, 0.3, h + 0.7, TRIM, 0.12)
    f.box("F", u - w, u + w, 0.45, 0.75, 0.4, h, color, 0.1)
    for a, b0 in ((-w + 0.5, -0.3), (0.3, w - 0.5)) if double else ((-w + 0.6, w - 0.6),):
        f.box("F", u + a, u + b0, 0.7, 0.8, 3.4, h - 0.8, "glass", 0)
    f.box("F", u + 0.1, u + 0.4, 0.75, 1.1, 3.0, 5.0, "yellow", 0.1)


def disc(f, u, d, z, r, depth, color, seg=20):
    f.b.cylinder((u, f.d / 2 + d, z), r, depth, color, segments=seg, axis="Y")


def ground_floor(f, spec, g):
    b, w = f.b, f.w
    kind, frame, dcol = spec["shop"], spec["frame"], spec["door"]
    du = {"left": -w * 0.3, "mid": 0.0, "right": w * 0.3}[spec["door_at"]]
    lo, hi = -w / 2 + 1.8, w / 2 - 1.8
    if kind == "panes":
        for u0, u1 in ((lo, du - 3.2), (du + 3.2, hi)):
            if u1 - u0 > 2:
                panes(f, "F", u0, u1, 2.6, g - 3.4, frame)
                f.box("F", u0, u1, 0.35, 0.95, 0.9, 2.2, frame, 0.15)
        shop_door(f, du, dcol)
    elif kind == "arches":
        n = max(2, round(w / 8.5))
        for i in range(n):
            u = -w / 2 + (i + 0.5) * w / n
            r = w / n / 2 - 1.3
            z = g - 2.4 - r
            disc(f, u, 0.05, z, r + 0.6, 0.5, TRIM)
            f.box("F", u - r - 0.6, u + r + 0.6, -0.1, 0.3, 0.4, z, TRIM, 0)
            disc(f, u, 0.2, z, r, 0.4, "glass")
            f.box("F", u - r, u + r, 0.2, 0.4, 2.2, z, "glass", 0)
            f.box("F", u - r, u + r, 0.2, 0.7, 0.8, 2.2, frame, 0.12)
            f.box("F", u - 0.15, u + 0.15, 0.35, 0.5, 2.2, z + r - 0.1, TRIM, 0)
            if i == n // 2:
                f.box("F", u - 2.0, u + 2.0, 0.4, 0.75, 0.4, 8.0, dcol, 0.12)
                f.box("F", u - 1.4, u + 1.4, 0.7, 0.8, 3.2, 7.4, "glass", 0)
    elif kind == "columns":
        for u0, u1 in ((lo + 0.8, -3.8), (3.8, hi - 0.8)):
            panes(f, "F", u0, u1, 2.4, g - 3.6, frame, 4.5)
        shop_door(f, 0, dcol, 9.4, double=True)
        bx(b, -w / 2, w / 2, f.d / 2, f.d / 2 + 3.6, 0, 0.6, "concrete", 0.12)
        n = 6
        for i in range(n):
            u = -w / 2 + 1.4 + i * (w - 2.8) / (n - 1)
            if abs(u) > 2.6:
                b.cylinder((u, f.d / 2 + 2.6, g / 2 - 0.4), 0.72, g - 3.0, TRIM, segments=14)
                for z in (1.0, g - 2.0):
                    b.box((u, f.d / 2 + 2.6, z), (1.9, 1.9, 0.7), TRIM, bevel=0.14)
        f.box("F", -w / 2, w / 2, 0, 3.7, g - 1.7, g, TRIM, 0.16)
    elif kind == "bays":
        n = 2
        for i in range(n):
            u = (-0.5 + i) * w * 0.44 - 1.2
            half = w * 0.18
            f.box("F", u - half - 0.6, u + half + 0.6, -0.05, 0.4, 0, g - 1.9, TRIM, 0.12)
            for k in range(5):
                z = 0.2 + k * (g - 2.7) / 5
                f.box("F", u - half, u + half, 0.3, 0.6, z, z + (g - 2.7) / 5 - 0.1, dcol, 0.08)
                if k == 3:
                    for m in (-0.6, 0, 0.6):
                        f.box("F", u + half * m - half * 0.22, u + half * m + half * 0.22, 0.55, 0.68, z + 0.4, z + 1.6, "glass", 0)
        shop_door(f, w * 0.41, dcol, 8.0)
    elif kind == "diner":
        panes(f, "F", lo, hi, 4.0, g - 2.6, "steel", 4.2)
        for k, c in enumerate(("steel", dcol, "steel")):
            f.box("F", -w / 2, w / 2, -0.05, 0.4, 0.6 + k * 1.0, 1.5 + k * 1.0, c, 0.1)
        shop_door(f, du, dcol, 9.0)
    if "R" in spec["sides"] or "L" in spec["sides"]:
        for s in spec["sides"]:
            if s in "RL" and kind != "bays":
                panes(f, s, -f.d / 2 + 3, f.d / 2 - 3, 2.8, g - 3.6, frame)


def canopy(f, spec, g):
    kind, color, w = spec["awning"], spec["accent"], f.w
    if kind == "stripe":
        awning(f, "F", -w / 2 + 1.2, w / 2 - 1.2, g - 1.5, 4.0, color)
    elif kind == "solid":
        f.b.extrude_x([(f.d / 2, g - 3.4), (f.d / 2 + 3.6, g - 4.4), (f.d / 2 + 3.6, g - 3.9), (f.d / 2, g - 1.4)], w - 2.6, color, bevel=0.1)
        f.box("F", -w / 2 + 1.3, w / 2 - 1.3, 3.4, 3.7, g - 5.0, g - 4.1, TRIM, 0.1)
    elif kind == "domes":  # one rounded hood over each shop window
        n = max(2, round(w / 9))
        for i in range(n):
            u = -w / 2 + (i + 0.5) * w / n
            f.b.cylinder((u, f.d / 2, g - 4.6), 3.0, w / n - 1.4, color if i % 2 == 0 else TRIM, segments=20, axis="X")
    elif kind == "flat":
        f.box("F", -w / 2 + 1, w / 2 - 1, 0, 4.4, g - 3.0, g - 2.3, color, 0.14)
        for u in (-w / 2 + 2, w / 2 - 2):
            f.b.box((u, f.d / 2 + 2.0, g - 0.9), (0.2, 4.4, 0.2), "gray_dark", rot=(0, -36, 0), bevel=0)
    elif kind == "marquee":
        f.box("F", -w / 2 + 3, w / 2 - 3, 0, 6.0, g - 3.4, g + 0.6, color, 0.3, 2)
        n = 12
        for i in range(n):
            u = -w / 2 + 3.6 + i * (w - 7.2) / (n - 1)
            for z in (g - 3.0, g + 0.2):
                f.b.sphere((u, f.d / 2 + 6.05, z), 0.24, "lamp_glow", segments=6, rings=4)


def window(f, kind, side, u, z, box_color, k):
    """One upper-floor window in the design's own style."""
    if kind == "rect":
        f.window(side, u, z, 3.8, 5.4, box_color=box_color)
    elif kind == "head":
        f.window(side, u, z, 4.0, 5.4, arched=True, box_color=box_color)
    elif kind == "tall":
        f.window(side, u, z - 1.6, 3.0, 7.4)
        if side == "F":  # little iron balcony
            f.box(side, u - 2.4, u + 2.4, 0.3, 2.0, z - 2.3, z - 2.05, "gray_dark", 0)
            f.box(side, u - 2.4, u + 2.4, 1.85, 2.0, z + 0.4, z + 0.6, "gray_dark", 0)
            for i in range(9):
                p = u - 2.3 + i * 0.575
                f.box(side, p - 0.06, p + 0.06, 1.87, 1.98, z - 2.1, z + 0.5, "gray_dark", 0)
    elif kind == "arch" and side == "F":
        r, top = 2.1, z + 3.6
        f.ring(u, top, r, r + 0.55, 0.6, TRIM, 0, 180)
        for a, c in ((u - r - 0.55, u - r), (u + r, u + r + 0.55)):
            f.panel(side, a, c, 0, 0.6, z, top, TRIM)
        disc(f, u, 0, top, r + 0.1, 0.12, "glass")
        f.behind(side, u - r, u + r, z, top)
        f.panel(side, u - 0.35, u + 0.35, 0, 0.85, top + r - 0.1, top + r + 1.0, TRIM)
        f.box(side, u - 0.13, u + 0.13, 0.3, 0.46, z, top + r, TRIM, 0)
        f.box(side, u - r, u + r, 0.3, 0.46, top - 0.13, top + 0.13, TRIM, 0)
        f.box(side, u - r - 0.9, u + r + 0.9, -0.05, 0.75, z - 0.5, z, TRIM, 0.14)
    elif kind == "bay" and side == "F":
        f.box(side, u - 2.9, u + 2.9, -0.1, 2.0, z - 1.6, z, TRIM, 0.25, 2)
        f.box(side, u - 2.5, u + 2.5, 0, 1.7, z, z + 5.4, "glass", 0)
        for p in (-2.55, -0.9, 0.9, 2.55):
            f.box(side, u + p - 0.17, u + p + 0.17, 1.5, 1.9, z, z + 5.4, TRIM, 0)
        f.box(side, u - 2.9, u + 2.9, -0.1, 2.1, z + 5.4, z + 6.3, TRIM, 0.25, 2)
    elif kind == "factory":
        w, h = 6.2, 6.0
        f.behind(side, u - w / 2, u + w / 2, z - 0.3, z + h - 0.3)
        for a, c in ((u - w / 2 - 0.3, u - w / 2), (u + w / 2, u + w / 2 + 0.3)):
            f.panel(side, a, c, 0, 0.45, z - 0.6, z + h, "charcoal")
        f.panel(side, u - w / 2, u + w / 2, 0, 0.45, z + h - 0.3, z + h, "charcoal")
        f.panel(side, u - w / 2 - 0.7, u + w / 2 + 0.7, 0, 0.9, z - 0.8, z - 0.3, "concrete")
        f.panel(side, u - w / 2 - 0.7, u + w / 2 + 0.7, 0, 0.6, z + h, z + h + 0.8, "concrete")
        for i in range(1, 4):
            f.box(side, u - w / 2 + i * w / 4 - 0.1, u - w / 2 + i * w / 4 + 0.1, 0.3, 0.44, z - 0.3, z + h - 0.3, "charcoal", 0)
        for i in range(1, 3):
            f.box(side, u - w / 2, u + w / 2, 0.3, 0.44, z - 0.4 + i * h / 3, z - 0.2 + i * h / 3, "charcoal", 0)
    elif kind == "round" and side == "F":
        f.ring(u, z + 2.8, 1.95, 2.55, 0.65, TRIM)
        disc(f, u, 0, z + 2.8, 2.05, 0.12, "glass")
        f.box(side, u - 0.13, u + 0.13, 0.3, 0.52, z + 0.9, z + 4.7, TRIM, 0)
        f.box(side, u - 1.9, u + 1.9, 0.3, 0.52, z + 2.67, z + 2.93, TRIM, 0)
    elif kind == "shutter":
        f.window(side, u, z, 3.4, 5.4, box_color=box_color)
        if side == "F":
            for s in (-1, 1):
                f.box(side, u + s * 2.9 - 0.6, u + s * 2.9 + 0.6, 0, 0.3, z, z + 5.4, f.shutter, 0.08)
    else:  # the plain sides of arch, bay and round fronts
        f.window(side, u, z, 3.6, 5.2)


def frustum(b, hw, hd, z0, z1, inset, color):
    p = [(x * hw, y * hd, z0) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    q = [(x * (hw - inset), y * (hd - inset), z1) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    faces = [[p[i], p[(i + 1) % 4], q[(i + 1) % 4], q[i]] for i in range(4)] + [q]
    b._paint([b.bm.faces.new([b.bm.verts.new(v) for v in pts]) for pts in faces], color)


def roof(f, spec, top):
    """Returns the height of the surface rooftop features stand on."""
    b, w, d, kind = f.b, f.w, f.d, spec["roof"]
    hw, hd, tile = w / 2, d / 2, spec["tile"]
    flat = lambda z: bx(b, -hw + 0.5, hw - 0.5, -hd + 0.5, hd - 0.5, z - 0.3, z + 0.3, "gray", 0)  # noqa: E731
    if kind == "parapet":
        f.band(top, top + 1.7, 0.3, PAINT)
        f.band(top + 1.6, top + 2.3, 0.7, TRIM)
    elif kind == "cornice":
        f.band(top - 1.6, top, 0.5, spec["accent"])
        f.band(top, top + 1.2, 1.1, TRIM, 0.25)
        n = max(5, round(w / 3))
        for k in range(n):
            u = -hw + 1.4 + k * (w - 2.8) / (n - 1)
            f.box("F", u - 0.35, u + 0.35, 0.2, 1.0, top - 1.7, top + 0.2, TRIM, 0)
    elif kind == "mansard":
        f.band(top - 0.6, top + 0.5, 0.8, TRIM, 0.2)
        frustum(b, hw + 0.3, hd + 0.3, top + 0.4, top + 7.4, 3.2, tile)
        f.b.box((0, 0, top + 7.5), (w - 5.4, d - 5.4, 0.7), TRIM, bevel=0.15)
        n = max(2, round(w / 9))
        for i in range(n):
            u = -hw + (i + 0.5) * w / n
            b.box((u, hd - 1.6, top + 3.6), (3.6, 4.0, 5.0), TRIM, bevel=0.15)
            b.box((u, hd + 0.42, top + 3.7), (2.4, 0.15, 3.6), "glass", bevel=0)
            b.box((u, hd - 1.2, top + 6.4), (4.4, 4.6, 0.7), tile, bevel=0.2)
        return top + 7.9
    elif kind == "stepgable":
        steps = 4
        for i in range(steps):
            sw = w * (1 - i / steps) / 1.0
            z = top + i * 2.3
            bx(b, -sw / 2, sw / 2, hd - 1.4, hd, z - 0.1, z + 2.3, PAINT, 0)
            for s in (1, -1):
                bx(b, s * sw / 2, s * (sw / 2 - w / steps / 2 - 0.2), hd - 1.7, hd + 0.35, z + 2.2, z + 2.75, TRIM, 0.12)
        disc(f, 0, 0.1, top + 3.4, 1.7, 0.4, TRIM)
        disc(f, 0, 0.2, top + 3.4, 1.25, 0.4, "glass")
        b.gable((0, -0.7, top + 4.2), (d - 1.4, w - 0.4, 8.4), tile, rot=(90, 0, 0))
        return top + 6.0
    elif kind == "gable":
        f.band(top - 0.5, top + 0.4, 0.6, TRIM)
        b.gable((0, 0, top + 3.9), (d, w, 7.0), PAINT, rot=(90, 0, 0))
        ang = math.degrees(math.atan2(7.0, hw))
        slope = math.hypot(7.0, hw) + 1.4
        for s in (1, -1):
            b.box((s * (hw / 2 + 0.35), 0, top + 4.1), (slope, d + 2.2, 0.8), tile, rot=(0, 0, s * ang), bevel=0.2)
        disc(f, 0, 0.1, top + 3.0, 1.8, 0.4, TRIM)
        disc(f, 0, 0.2, top + 3.0, 1.3, 0.4, "glass")
        return top + 7.6
    elif kind == "pediment":  # flat roof behind a temple front
        f.band(top - 0.4, top + 1.2, 0.8, TRIM, 0.2)
        b.gable((0, hd - 1.2, top + 3.4), (3.0, w * 0.86, 4.8), TRIM, rot=(90, 0, 0))
    elif kind == "deck":
        f.band(top - 0.2, top + 0.8, 0.6, TRIM)
        for side, half in (("F", hw), ("R", hd), ("L", hd)):
            f.box(side, -half, half, -0.3, -0.05, top + 3.0, top + 3.3, "wood", 0)
            n = round(half * 2 / 1.6)
            for k in range(n + 1):
                u = -half + 0.2 + k * (half * 2 - 0.4) / n
                f.box(side, u - 0.1, u + 0.1, -0.28, -0.08, top + 0.6, top + 3.0, TRIM, 0)
        flat(top + 0.3)
        for x in (-hw + 3, hw - 3):  # pergola
            for y in (-hd + 4, 2):
                bx(b, x - 0.25, x + 0.25, y - 0.25, y + 0.25, top, top + 8, "wood", 0)
            bx(b, x - 0.3, x + 0.3, -hd + 3, 3, top + 8, top + 8.5, "wood", 0)
        for k in range(8):
            y = -hd + 3.6 + k * (hd - 1.4) / 7
            bx(b, -hw + 2, hw - 2, y - 0.15, y + 0.15, top + 8.5, top + 8.9, "wood_light", 0)
        for k in range(5):
            b.box((-hw + 3.5 + k * (w - 7) / 4, hd - 1.8, top + 1.9), (2.6, 1.8, 2.0), "green" if k % 2 else "leaf_light", bevel=0.5, segments=2)
        return top + 0.6
    elif kind == "barrel":
        prof = [(hd * math.cos(a), top - 0.2 + 5.2 * math.sin(a)) for a in [math.pi * i / 12 for i in range(13)]]
        b.extrude_x(prof, w + 1.0, tile)
        f.band(top - 0.8, top + 0.3, 0.5, TRIM)
        return top + 4.6
    elif kind == "sawtooth":
        f.band(top - 0.3, top + 0.8, 0.4, TRIM)
        n = 4
        for i in range(n):
            y0 = -hd + 0.6 + i * (d - 1.2) / n
            step = (d - 1.2) / n
            b.extrude_x([(y0, top), (y0 + step, top), (y0 + step, top + 4.6)], w - 1.4, tile)
            bx(b, -hw + 1.4, hw - 1.4, y0 + step - 0.02, y0 + step + 0.1, top + 0.8, top + 3.9, "glass", 0)
        return top + 4.6
    elif kind == "tower":  # parapet plus a round corner turret
        f.band(top, top + 1.7, 0.3, PAINT)
        f.band(top + 1.6, top + 2.3, 0.7, TRIM)
        x, y = hw - 2.4, hd - 2.4
        b.cylinder((x, y, top - 2.5), 4.4, 21, PAINT, segments=20)
        for z in (top - 13, top + 7.8):
            b.cylinder((x, y, z), 4.8, 0.9, TRIM, segments=20)
        for a in (90, 45, 135, 0):
            r = math.radians(a)
            for z in (top - 8, top + 3.4):
                b.box((x + math.cos(r) * 4.35, y + math.sin(r) * 4.35, z), (0.4, 2.4, 5.0), TRIM, rot=(a, 0, 0), bevel=0)
                b.box((x + math.cos(r) * 4.5, y + math.sin(r) * 4.5, z), (0.3, 1.8, 4.2), "glass", rot=(a, 0, 0), bevel=0)
        b.cone((x, y, top + 12.6), 5.5, 0.2, 9.0, tile, segments=20)
        b.sphere((x, y, top + 17.4), 0.6, "yellow", segments=10, rings=6)
    flat(top + 0.2)
    return top + 0.5


# Rooftop features: b, x, y, z of the surface they stand on. Bold enough to read from the street.
def t_pizza(b, x, y, z):
    b.cylinder((x, y, z + 2.2), 0.4, 4.4, "gray_dark", segments=8)
    b.cylinder((x, y, z + 7.2), 4.6, 0.9, "wood", segments=26, axis="Y")
    b.cylinder((x, y + 0.3, z + 7.2), 4.0, 0.8, "yellow", segments=26, axis="Y")
    for a, r in ((0.3, 2.6), (1.5, 2.4), (2.6, 2.8), (3.8, 2.3), (5.1, 2.7), (0, 0)):
        b.cylinder((x + math.cos(a) * r, y + 0.65, z + 7.2 + math.sin(a) * r), 0.75, 0.3, "red", segments=12, axis="Y")


def t_books(b, x, y, z):
    for i, (c, a, w) in enumerate((("red", 6, 7.4), ("brand_blue_light", -8, 6.8), ("mustard", 4, 7.0))):
        b.box((x, y, z + 0.9 + i * 1.7), (w, 5.0, 1.6), c, rot=(a, 0, 0), bevel=0.2)
        b.box((x + 0.2, y + 0.1, z + 0.9 + i * 1.7), (w - 0.1, 5.05, 1.0), "offwhite", rot=(a, 0, 0), bevel=0)
    for s in (1, -1):  # an open book on top
        b.box((x + s * 1.9, y, z + 6.7), (4.0, 5.0, 0.7), "purple", rot=(0, 0, -s * 22), bevel=0.12)
        b.box((x + s * 1.85, y, z + 7.15), (3.6, 4.6, 0.5), "white", rot=(0, 0, -s * 22), bevel=0.12)


def t_cup(b, x, y, z):
    b.cylinder((x, y, z + 0.3), 3.6, 0.5, TRIM, segments=20)
    b.cone((x, y, z + 3.0), 1.9, 2.9, 4.8, TRIM, segments=20)
    b.cylinder((x, y, z + 5.3), 2.6, 0.3, "wood_dark", segments=20)
    for a in range(7):
        t = math.radians(-90 + a * 30)
        b.sphere((x + 2.7 + math.cos(t) * 1.3, y, z + 3.4 + math.sin(t) * 1.4), 0.42, TRIM, segments=8, rings=6)
    for i in range(3):
        b.sphere((x - 1 + i * 0.9, y, z + 7 + i * 1.2), 0.9 - i * 0.15, "white", segments=10, rings=8)


def t_clock(b, x, y, z):
    b.box((x, y, z + 4), (7, 7, 8), TRIM, bevel=0.25)
    b.box((x, y, z + 8.3), (8, 8, 0.9), "roof_slate", bevel=0.2)
    b.cone((x, y, z + 11), 5.0, 0.3, 4.6, "roof_slate", segments=4, rot=(45, 0, 0))
    for ax, dx, dy in (("Y", 0, 3.6), ("X", 3.6, 0), ("X", -3.6, 0)):
        b.cylinder((x + dx, y + dy, z + 4.4), 2.7, 0.4, "mustard", segments=24, axis=ax)
        b.cylinder((x + dx * 1.04, y + dy * 1.04, z + 4.4), 2.3, 0.4, "white", segments=24, axis=ax)
    b.box((x, y + 4.0, z + 5.2), (0.3, 0.15, 1.8), "charcoal", bevel=0)
    b.box((x + 0.6, y + 4.0, z + 4.4), (1.4, 0.15, 0.3), "charcoal", bevel=0)


def t_flower(b, x, y, z):
    b.cone((x, y, z + 1.6), 1.7, 2.5, 3.2, "terracotta", segments=14)
    b.cylinder((x, y, z + 5.2), 0.35, 5.0, "green_dark", segments=8)
    for s in (1, -1):
        b.sphere((x + s * 1.4, y, z + 5.0), 1.2, "green", segments=10, rings=6, scale=(1.2, 0.4, 0.6))
    for i in range(8):
        a = 2 * math.pi * i / 8
        b.sphere((x + math.cos(a) * 2.3, y + 0.2, z + 9.4 + math.sin(a) * 2.3), 1.25, "coral", segments=10, rings=8, scale=(1, 0.5, 1))
    b.sphere((x, y + 0.5, z + 9.4), 1.5, "yellow", segments=14, rings=8, scale=(1, 0.6, 1))


def t_hammer(b, x, y, z):
    b.box((x, y, z + 0.5), (6, 3, 1), "gray_dark", bevel=0.2)
    b.box((x, y, z + 5), (1.0, 1.0, 9.0), "wood", rot=(0, 0, 14), bevel=0.25)
    b.box((x + 1.0, y, z + 9.6), (5.4, 2.2, 2.2), "steel", rot=(0, 0, 14), bevel=0.35)
    b.box((x + 4.0, y, z + 8.9), (1.6, 2.7, 2.7), "steel", rot=(0, 0, 14), bevel=0.3)
    b.box((x - 2.4, y, z + 10.5), (2.4, 1.6, 0.9), "steel", rot=(0, 0, 30), bevel=0.2)


def t_cone(b, x, y, z):
    b.cylinder((x, y, z + 0.5), 1.6, 1.0, "gray_dark", segments=14)
    b.cone((x, y, z + 4.0), 0.5, 2.9, 7.0, "wood_light", segments=16)
    for c, r, dz in (("mint", 3.1, 8.2), ("sign_pink", 2.6, 11.0), ("wall_cream", 2.0, 13.2)):
        b.sphere((x, y, z + dz), r, c, segments=16, rings=10)
    b.sphere((x, y, z + 15.4), 0.8, "red", segments=10, rings=8)


def t_blocks(b, x, y, z):
    for dx, dz, c, a in ((-2.2, 2, "red", 8), (2.3, 2, "brand_blue_light", -10), (0.1, 6, "yellow", 18)):
        b.box((x + dx, y, z + dz), (4, 4, 4), c, rot=(a, 0, 0), bevel=0.35, segments=2)
        b.box((x + dx, y, z + dz), (2.4, 4.15, 2.4), "white", rot=(a, 0, 0), bevel=0)
    b.sphere((x + 5.6, y + 1.5, z + 1.9), 1.9, "coral", segments=16, rings=10)


def t_note(b, x, y, z):
    for dx in (-2, 2):
        b.sphere((x + dx, y, z + 1.8), 1.7, "charcoal", segments=14, rings=10, scale=(1.15, 0.6, 0.85))
        b.box((x + dx + 1.5, y, z + 5.6), (0.55, 0.7, 7.6), "charcoal", bevel=0.12)
    b.box((x + 1.5, y, z + 9.2), (4.5, 0.8, 1.6), "charcoal", rot=(0, 0, 0), bevel=0.2)


def t_dumbbell(b, x, y, z):
    for dx in (-3, 3):
        b.box((x + dx, y, z + 1.2), (0.9, 2.4, 2.4), "gray_dark", bevel=0.1)
    b.cylinder((x, y, z + 3.4), 0.5, 11, "steel", segments=12, axis="X")
    for s in (1, -1):
        for dx, r in ((3.9, 2.9), (4.9, 2.3), (5.7, 1.7)):
            b.cylinder((x + s * dx, y, z + 3.4), r, 0.85, "red" if dx < 4 else "charcoal", segments=18, axis="X")


def t_bell(b, x, y, z):
    for dx in (-2, 2):
        for dy in (-2, 2):
            b.box((x + dx, y + dy, z + 3.6), (0.8, 0.8, 7.2), TRIM, bevel=0.1)
    b.cone((x, y, z + 4.2), 1.5, 0.7, 2.4, "mustard", segments=14)
    b.sphere((x, y, z + 2.8), 0.5, "charcoal", segments=8, rings=6)
    b.box((x, y, z + 7.4), (5.6, 5.6, 0.7), TRIM, bevel=0.15)
    b.cone((x, y, z + 9.6), 3.9, 0.2, 3.8, "roof_red", segments=4, rot=(45, 0, 0))


def t_flags(b, x, y, z):
    for i, c in enumerate(("red", "yellow", "brand_blue_light")):
        px = x - 6 + i * 6
        b.cylinder((px, y, z + 4), 0.18, 8, "steel", segments=8)
        b.box((px + 1.7, y, z + 6.8), (3.2, 0.2, 2.0), c, bevel=0.05)


def t_chimneys(b, x, y, z):
    for dx in (-7, 7):
        b.box((x + dx, y, z + 2), (2.6, 2.6, 8), "brick", bevel=0.15)
        b.box((x + dx, y, z + 6.2), (3.2, 3.2, 0.7), TRIM, bevel=0.15)
        for q in (-0.6, 0.6):
            b.cylinder((x + dx + q, y, z + 7.2), 0.4, 1.4, "terracotta", segments=10)


def t_washer(b, x, y, z):  # a soap bubble pile
    rnd = random.Random(8)
    for i in range(12):
        r = rnd.uniform(0.8, 2.0)
        b.sphere((x + rnd.uniform(-4, 4), y + rnd.uniform(-1.5, 1.5), z + r * 0.8 + rnd.uniform(0, 3.4)), r, ("pastel_blue", "white", "sheet_blue")[i % 3], segments=12, rings=8)


def t_solar(b, x, y, z):
    for i in range(3):
        b.box((x - 6 + i * 6, y, z + 1.9), (5.2, 4.0, 0.3), "navy", rot=(0, -28, 0), bevel=0.06)
        b.box((x - 6 + i * 6, y - 1, z + 0.9), (0.3, 0.3, 1.8), "steel", bevel=0)
    ac_unit(b, x + 2, y - 9, z)


def t_none(b, x, y, z):
    pass


# Rooftop features that belong on a real roof; every other one hangs beside the shop door, small.
ON_ROOF = {"t_clock", "t_flags", "t_chimneys", "t_solar", "t_dish", "t_none"}
FLAT_ROOFS = {"parapet", "cornice", "pediment", "tower"}


# ---------------------------------------------------------------------------------------------
# The designs. Add a row for a new building; never reuse one twice in the city.
# ---------------------------------------------------------------------------------------------
def D(name, paint, w, d, g, fh, floors, roof, win, cols, shop, awning, top, sign=None, **more):
    spec = dict(
        name=name, paint=paint, w=w, d=d, g=g, fh=fh, floors=floors, roof=roof, win=win, cols=cols, shop=shop, awning=awning, top=top, sign=sign,
        accent="brand_orange", frame="wood_dark", door="coral", door_at="mid", tile="roof_slate", shutter="purple", boxes=None,
        bands=False, quoins=False, pilasters=None, sides="", blade=None, topper_at=0.0, board="purple",
    )
    assert not set(more) - set(spec), set(more) - set(spec)
    return {**spec, **more}


DESIGNS = [
    # name, paint, width, depth, ground, storey, floors, roof, windows, per floor, shopfront, awning, rooftop, sign
    D("Bookshop", (96, 178, 120), 28, 28, 13, 10.5, 2, "gable", "bay", 2, "panes", "solid", t_none, "CHAPTER ONE BOOKS", accent="brick", frame="green_dark", door="mustard", tile="roof_slate", board="green_dark"),
    D("Deli", (74, 190, 180), 24, 26, 12, 10, 1, "deck", "head", 3, "panes", "stripe", t_none, "CORNER DELI", accent="mint", frame="navy", door_at="right", door="red", boxes="yellow", board="red"),
    D("Cinema", (238, 84, 92), 38, 34, 15, 11, 2, "parapet", "tall", 5, "panes", "marquee", t_flags, "STARLIGHT CINEMA", accent="navy", frame="mustard", door="navy", pilasters="mustard", board="navy", blade="CINEMA"),
    D("Hotel", (124, 116, 232), 32, 30, 13, 10, 5, "tower", "shutter", 4, "arches", "flat", t_none, "GRAND HOTEL", accent="mustard", frame="wood", door="mustard", tile="roof_red", shutter="navy", bands=True, board="mustard", topper_at=-6),
    D("Pizzeria", (255, 206, 96), 27, 28, 12.5, 10.5, 2, "cornice", "shutter", 3, "panes", "stripe", t_pizza, "PIZZA ROW", accent="red", frame="green_dark", door="green_dark", shutter="green_dark", sides="L", boxes="red", board="red"),
    D("Florist", (246, 150, 190), 22, 26, 12, 10, 2, "stepgable", "head", 2, "panes", "domes", t_flower, "BLOOM & CO", accent="coral", frame="green", door="green_dark", tile="roof_red", boxes="coral", board="green_dark"),
    D("Bank", (240, 226, 200), 34, 32, 16, 11, 1, "pediment", "rect", 5, "columns", None, t_clock, "CITY BANK", frame="gray_dark", door="navy", quoins=True, board="navy", topper_at=0),
    D("Townhouse", (206, 92, 84), 23, 28, 12, 10.5, 3, "mansard", "bay", 2, "panes", None, t_chimneys, None, frame="offwhite", door="navy", door_at="left", tile="roof_slate", bands=True),
    D("ToyShop", (92, 164, 244), 30, 30, 13, 11, 2, "sawtooth", "round", 3, "panes", "domes", t_none, "TOY BOX", accent="yellow", frame="red", door="yellow", tile="coral", board="red"),
    D("Hardware", (110, 194, 146), 34, 30, 13, 10, 1, "cornice", "factory", 4, "panes", "solid", t_hammer, "HARDWARE & HOME", accent="mustard", frame="charcoal", door="brand_orange", door_at="left", sides="R", bands=True, board="brand_orange"),
    D("Barber", (250, 244, 232), 20, 26, 12, 10, 2, "cornice", "arch", 2, "arches", None, t_none, "SHARP CUTS", accent="brand_blue_light", frame="red", door="red", door_at="right", board="navy"),
    D("Apartments", (250, 162, 100), 32, 30, 12, 10, 4, "deck", "tall", 4, "arches", None, t_none, None, frame="wood_dark", door="green_dark", bands=True, quoins=True),
    D("Gym", (232, 116, 172), 30, 30, 14, 12, 1, "barrel", "factory", 3, "diner", None, t_dumbbell, "IRON GYM", frame="charcoal", door="charcoal", tile="purple", board="charcoal", blade="GYM"),
    D("IceCream", (188, 232, 214), 20, 24, 12, 10, 1, "mansard", "round", 2, "panes", "domes", t_cone, "SCOOPS", accent="sign_pink", frame="sign_pink", door="sign_pink", tile="coral", sides="L", board="sign_pink"),
    D("FireStation", (222, 74, 66), 34, 32, 16, 11, 1, "parapet", "head", 4, "bays", None, t_bell, "FIRE STATION 7", accent="red", frame="charcoal", door="offwhite", quoins=True, board="charcoal", topper_at=-9),
    D("Diner", (126, 214, 232), 32, 26, 13, 10, 0, "barrel", "rect", 0, "diner", "flat", t_cup, "SUNNY DINER", accent="coral", door="coral", tile="red", board="coral"),
    D("MusicStore", (150, 104, 214), 24, 28, 12, 10.5, 2, "stepgable", "round", 2, "arches", "solid", t_none, "HIGH NOTES", accent="yellow", frame="charcoal", door="yellow", tile="roof_slate", board="charcoal", blade="MUSIC"),
    D("Laundry", (255, 226, 120), 24, 26, 12, 10, 2, "parapet", "rect", 3, "diner", "flat", t_washer, "BUBBLES", accent="brand_blue_light", frame="brand_blue_light", door="navy", bands=True, board="brand_blue_light"),
    D("Loft", (188, 98, 74), 36, 32, 14, 12, 3, "sawtooth", "factory", 4, "bays", None, t_none, "THE LOFTS", frame="charcoal", door="gray_dark", tile="steel", pilasters="brick", board="charcoal"),
]
FEATURES = ("floors", "roof", "win", "cols", "shop", "awning", "accent", "w")


def check_unique(designs):
    names = [s["name"] for s in designs]
    assert len(set(names)) == len(names), "two buildings share a name"
    assert len({s["paint"] for s in designs}) == len(designs), "two buildings share a colour"
    toppers = [s["top"] for s in designs if s["top"] is not t_none]
    assert len(set(toppers)) == len(toppers), "two buildings share a rooftop feature"
    clashes = []
    for i, a in enumerate(designs):
        for c in designs[i + 1:]:
            same = [k for k in FEATURES if a[k] == c[k]]
            if len(same) > 3 or (a["roof"], a["win"]) == (c["roof"], c["win"]):
                clashes.append(f"{a['name']} and {c['name']}: {', '.join(same)}")
    assert not clashes, "too alike:\n" + "\n".join(clashes)


def build(spec):
    b = K.Builder(spec["name"])
    w, d, g, fh, floors = (spec[k] for k in ("w", "d", "g", "fh", "floors"))
    top = g + fh * floors
    bx(b, -w / 2, w / 2, -d / 2, d / 2, 0, top, PAINT, 0.12)
    f = Facade(b, w, d)
    f.shutter = spec["shutter"]
    f.band(0, 0.9, 0.3, "gray", 0)
    if floors:
        f.band(g - 1.1, g, 0.55, TRIM)
    ground_floor(f, spec, g)
    canopy(f, spec, g)
    if spec["bands"]:
        for k in range(1, floors):
            f.band(g + k * fh - 0.3, g + k * fh + 0.3, 0.3, TRIM, 0.1)
    if spec["quoins"] and floors:
        f.quoins(g + 0.2, top - 1.0, TRIM)
    n = spec["cols"]
    if spec["pilasters"] and floors:
        for i in range(n + 1):
            u = -w / 2 + 0.7 + i * (w - 1.4) / n
            f.box("F", u - 0.6, u + 0.6, 0, 0.6, g, top - 0.4, spec["pilasters"], 0.12)
    for fl in range(floors):
        z = g + fl * fh + (fh - 5.4) / 2
        for i in range(n):
            u = -w / 2 + (i + 0.5) * w / n
            window(f, spec["win"], "F", u, z, spec["boxes"] if fl == 0 else None, i)
        for side in "BRL":
            m = max(2, round((w if side == "B" else d) / 10))
            half = (w if side == "B" else d) / 2
            for i in range(m):
                window(f, spec["win"], side, -half + (i + 0.5) * 2 * half / m, z, None, i)
    z = roof(f, spec, top)
    y = {"barrel": 0.0, "mansard": 0.0}.get(spec["roof"], d / 2 - 6)
    if spec["top"] is t_chimneys:
        y = -4
    if spec["top"].__name__ in ON_ROOF:
        spec["top"](b, spec["topper_at"], y, z)
    else:
        hang(f, spec["top"], -w / 2 + 2.4, g + 3.6)
    if spec["roof"] in FLAT_ROOFS:
        services(b, w, d, z, spec["name"])
    # Rain pipes on the back corners, a service door and a vent: walls that nobody dressed look like cardboard.
    for u in (-w / 2 + 0.8, w / 2 - 0.8):
        f.panel("B", u - 0.2, u + 0.2, 0, 0.4, 0.3, top, "gray")
    f.panel("B", 1.0, 4.2, 0, 0.3, 0.2, 7.8, "gray_light")
    f.panel("B", 1.4, 3.8, 0.3, 0.4, 0.2, 7.4, "metal_green")
    f.panel("B", -6.0, -3.0, 0, 0.35, 4.6, 6.6, "gray")
    for side in "RL":  # display windows, so a side street does not end at a blank wall
        for u in (-d * 0.24, d * 0.24):
            panes(f, side, u - 2.7, u + 2.7, 3.0, g - 4.0, spec["frame"] or TRIM)
    for u in (-w * 0.28, w * 0.28):  # lamps over the shop sign
        f.panel("F", u - 0.08, u + 0.08, 0, 1.5, g + 2.75, g + 2.9, "charcoal")
        b.cone((u, d / 2 + 1.5, g + 2.55), 0.42, 0.14, 0.45, "charcoal", segments=8)
    if spec["name"] == "Barber":  # the pole
        for k in range(8):
            b.cylinder((-w / 2 + 1.0, d / 2 + 1.2, 4.0 + k * 0.6), 0.5, 0.6, ("red", TRIM, "brand_blue_light", TRIM)[k % 4], segments=12)
        for k in (3.6, 8.7):
            b.sphere((-w / 2 + 1.0, d / 2 + 1.2, k), 0.65, "steel", segments=12, rings=8)
    signs = []
    if spec["sign"]:
        sw, sz = min(w - 5, 1.35 * len(spec["sign"]) + 2), g + 0.2
        out = {"marquee": 6.0, "columns": 3.7}.get(spec["awning"] if spec["awning"] == "marquee" else spec["shop"], 0.5)
        if spec["awning"] == "marquee":
            sz, out = g - 1.4, 5.7
            f.box("F", -sw / 2, sw / 2, out, out + 0.5, sz - 1.2, sz + 1.2, "offwhite", 0.12)
        else:
            sz = g - 0.7 if spec["shop"] == "columns" else sz + 0.6
            board(f, 0, sz + 0.5, out, board_size(2.8))
        lit = spec["awning"] == "marquee"
        signs.append((spec["sign"], 0.0, sz if lit else sz + 0.5, d / 2 + out + (0.55 if lit else 0.75), 2.1 if lit else 3.6, 2.1 if lit else 3.6, "front"))
    if spec["blade"]:
        zb = g + 5.4
        f.box("F", w / 2 - 2.35, w / 2 - 2.05, 0, 5.2, zb + 2.4, zb + 2.7, "charcoal", 0.05)
        f.box("F", w / 2 - 2.6, w / 2 - 1.8, 0.7, 5.1, zb - 2.2, zb + 2.2, TRIM, 0.25, 3)
        f.box("F", w / 2 - 2.7, w / 2 - 1.7, 1.1, 4.7, zb - 1.8, zb + 1.8, "brand_blue", 0.1, 2)
        signs.append((spec["blade"], w / 2 - 2.2, zb, d / 2 + 2.9, 3.3, 3.3, "blade"))
    return b.finish_parts({"Paint": [PAINT]}), dict(name=spec["name"], paint=spec["paint"], w=w, d=d, h=top, signs=signs)


def classic(objs, name, paint, w, d, h, signs):
    return objs, dict(name=name, paint=paint, w=w, d=d, h=h, signs=signs)


def main():
    check_unique(DESIGNS)
    K.reset_scene()
    os.makedirs(OUT, exist_ok=True)
    built = [
        classic(bakery(), "Bakery", (255, 128, 172), 34, 30, 35, [("SWEET STREET BAKERY", 0.0, 14.6, 16.65, 3.6, 3.6, "front")]),
        classic(walkup(), "Walkup", (255, 188, 72), 26, 30, 43.5, []),
    ] + [build(s) for s in DESIGNS]
    total = 0
    for objs, info in built:
        tris = [K.stats(o)["triangles"] for o in objs]
        total += sum(tris)
        assert max(tris) <= 15000, f"{info['name']} is over the 15,000 triangle limit"
        print("STAT", info["name"], sum(tris))
    print("TOTAL", len(built), total)
    if "--export" in sys.argv:
        flat = [o for objs, _ in built for o in objs]
        K.export_glb(flat, os.path.join(OUT, "Buildings.glb"))
        K.write_manifest(flat, os.path.join(OUT, "Buildings.json"))
        rows = []
        for _, i in built:
            signs = ", ".join(
                f'{{ text = "{t}", x = {x}, y = {round(z, 2)}, out = {round(o, 2)}, w = {round(sw, 2)}, h = {round(sh, 2)}, blade = {str(k == "blade").lower()} }}'
                for t, x, z, o, sw, sh, k in i["signs"]
            )
            rows.append(
                f'\t{i["name"]} = {{ paint = Color3.fromRGB{i["paint"]}, w = {i["w"]}, d = {i["d"]}, h = {i["h"]}, signs = {{ {signs} }} }},'
            )
        with open(LUAU, "w", encoding="utf-8", newline="\n") as file:
            file.write(
                "--!strict\n-- Generated by assets/blender/looktest/buildings.py: size, paint and signs of every building design.\n"
                "-- x and y place a sign on the front, out is its distance from the building's centre line.\n"
                "export type Sign = { text: string, x: number, y: number, out: number, w: number, h: number, blade: boolean }\n"
                "export type Building = { paint: Color3, w: number, d: number, h: number, signs: { Sign } }\n\n"
                "-- stylua: ignore\nlocal Buildings: { [string]: Building } = {\n" + "\n".join(rows) + "\n}\n\nreturn Buildings\n"
            )
    else:
        import bpy  # noqa: E402

        half = (len(built) + 1) // 2
        for row, group in enumerate((built[:half], built[half:])):
            x = 0.0
            for objs, info in group:
                for o in objs:
                    o.location.x = -(x + info["w"] / 2)
                x += info["w"] + 3
            bpy.context.view_layer.update()
            for objs, _ in built:
                for o in objs:
                    o.hide_render = not any(objs is g[0] for g in group)
            K.render_preview([o for g in group for o in g[0]], os.path.join(OUT, f"Buildings_{row + 1}.png"), resolution=(1900, 620), view=(0.25, 1.0, 0.22))
    print("DONE")


if __name__ == "__main__":
    main()
