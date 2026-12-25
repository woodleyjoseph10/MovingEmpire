"""City buildings for the M8 map: work sites, depot and street fillers. **No two buildings may look alike.**

Shop-type buildings are rows for the kit in ../looktest/buildings.py; everything else has its own function and shape.
The kit's uniqueness check runs over both tables together.

Run: ME_STYLE=m7 blender -b --factory-startup --python city.py [-- --export] [-- Name Name]
Exports CityA.glb and CityB.glb, and tools/city/CityBuildings.luau (size, paint and signs, which Studio draws as text).
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "looktest"), os.path.join(HERE, "..", "lib")]
import buildings as S  # noqa: E402
import me_kit as K  # noqa: E402

OUT = os.path.join(K.EXPORT_ROOT, "city")
LUAU = os.path.join(HERE, "..", "..", "..", "tools", "city", "CityBuildings.luau")
PAINT, TRIM, bx, D = S.PAINT, S.TRIM, S.bx, S.D


class Block(S.Facade):
    """A facade whose block may stand off the building's centre."""

    def __init__(self, b, w, d, x=0.0, y=0.0):
        super().__init__(b, w, d)
        self.x, self.y = x, y

    def box(self, side, u0, u1, d0, d1, z0, z1, c, bevel=None, seg=1):
        hw, hd = self.w / 2, self.d / 2
        x0, x1, y0, y1 = {"F": (u0, u1, hd + d0, hd + d1), "B": (u0, u1, -hd - d1, -hd - d0), "R": (hw + d0, hw + d1, u0, u1), "L": (-hw - d1, -hw - d0, u0, u1)}[side]
        bx(self.b, x0 + self.x, x1 + self.x, y0 + self.y, y1 + self.y, z0, z1, c, bevel, seg)

    def solid(self, z0, z1, c=PAINT, bevel=0.12):
        bx(self.b, self.x - self.w / 2, self.x + self.w / 2, self.y - self.d / 2, self.y + self.d / 2, z0, z1, c, bevel)

    def cap(self, z0, z1, out, c, bevel=0.15):
        """A slab a little wider than the block: a roof edge or a floor line."""
        bx(self.b, self.x - self.w / 2 - out, self.x + self.w / 2 + out, self.y - self.d / 2 - out, self.y + self.d / 2 + out, z0, z1, c, bevel)

    def half(self, side):
        return (self.w if side in "FB" else self.d) / 2

    def ribbon(self, side, z0, z1, posts, inset=1.2, frame=TRIM, glass="glass"):
        """One long window with posts."""
        h = self.half(side) - inset
        for i in range(posts):  # each bay its own blind
            self.behind(side, -h + 2 * h * i / posts, -h + 2 * h * (i + 1) / posts, z0, z1)
        for i in range(posts + 1):
            u = -h + 2 * h * i / posts
            self.panel(side, u - 0.2, u + 0.2, 0, 0.6, z0, z1, frame)
        for z in (z0, z1):
            self.panel(side, -h - 0.3, h + 0.3, 0, 0.8, z - 0.25, z + 0.25, frame)

    def strips(self, side, z0, z1, n, floor, frame=TRIM, glass="glass", share=0.62):
        """Tall glass strips between fins, crossed by floor lines."""
        step = 2 * self.half(side) / n
        for i in range(n):
            u = -self.half(side) + (i + 0.5) * step
            self.pane(side, u - step * share / 2, u + step * share / 2, 0.06, z0, z1, "glass_dark" if (i * 2 + "FLRB".index(side)) % 5 == 1 else glass)
            for a in (u - step * share / 2, u + step * share / 2):  # fins
                self.panel(side, a - 0.12, a + 0.12, 0, 0.75, z0, z1, frame)
            self.panel(side, u - 0.08, u + 0.08, 0, 0.3, z0, z1, frame)
            z = z0 + floor
            while z < z1 - 1:
                self.panel(side, u - step * share / 2, u + step * share / 2, 0, 0.45, z - 0.35, z + 0.35, frame)
                z += floor

    def dock(self, side, u, w, h, color, z=0.0):
        self.box(side, u - w / 2 - 0.7, u + w / 2 + 0.7, 0, 0.5, z, z + h + 0.8, TRIM, 0.1)
        for k in range(5):
            self.box(side, u - w / 2, u + w / 2, 0.3, 0.75, z + 0.1 + k * h / 5, z + (k + 1) * h / 5 - 0.05, color, 0)
        self.box(side, u - w / 2 + 0.6, u + w / 2 - 0.6, 0.7, 0.82, z + h * 0.66, z + h * 0.76, "glass", 0)

    def ribs(self, side, z0, z1, n, c=TRIM, out=0.3):
        for i in range(n + 1):
            u = -self.half(side) + 0.4 + i * (2 * self.half(side) - 0.8) / n
            self.box(side, u - 0.25, u + 0.25, 0, out, z0, z1, c, 0)

    def door(self, u, color, h=8.6, double=True):
        w = 2.9 if double else 1.9
        self.box("F", u - w - 0.6, u + w + 0.6, 0.1, 0.6, 0.2, h + 0.7, TRIM, 0.12)
        self.box("F", u - w, u + w, 0.4, 0.75, 0.3, h, color, 0.1)
        for a, c in ((-w + 0.4, -0.25), (0.25, w - 0.4)) if double else ((-w + 0.5, w - 0.5),):
            self.box("F", u + a, u + c, 0.7, 0.82, 2.6, h - 0.8, "glass", 0)

    def sign(self, text, z, color, out=0.5, x=0.0, h=2.8, w=None, tall=2.1):
        """A square picture board (S.board); `text` names the building's picture, which Studio draws."""
        z, s = z + 0.5, S.board_size(h)
        S.board(self, x, z, out, s)
        return (text, x + self.x, z, self.y + self.d / 2 + out + 0.75, s * 0.78, s * 0.78, "front")


def start(name, w, d, h):
    b = K.Builder(name)
    f = Block(b, w, d)
    f.solid(0, h)
    f.cap(0, 0.9, 0.3, "gray", 0)
    return b, f


def gable_roof(b, w, d, z, rise, color, x=0.0, y=0.0, over=1.2, ends=PAINT):
    """Ridge along Y, so the gable faces the street."""
    b.gable((x, y, z + rise / 2), (d, w, rise), ends, rot=(90, 0, 0))
    ang, slope = math.degrees(math.atan2(rise, w / 2)), math.hypot(rise, w / 2) + over
    for s in (1, -1):
        b.box((x + s * (w / 4 + 0.25), y, z + rise / 2 + 0.3), (slope, d + 2, 0.7), color, rot=(0, 0, s * ang), bevel=0.15)


def plate(b, points, y0, y1, color):
    """A convex outline in x and z, given a thickness along y."""
    rings = [[b.bm.verts.new((x, y, z)) for x, z in points] for y in (y0, y1)]
    n = len(points)
    faces = [b.bm.faces.new(rings[0]), b.bm.faces.new(rings[1][::-1])]
    faces += [b.bm.faces.new([rings[0][(i + 1) % n], rings[0][i], rings[1][i], rings[1][(i + 1) % n]]) for i in range(n)]
    bmesh.ops.recalc_face_normals(b.bm, faces=faces)
    b._paint(faces, color)


def tank(b, x, y, z, r, h, color, band="steel"):
    b.cylinder((x, y, z + h / 2), r, h, color, segments=20)
    b.sphere((x, y, z + h), r, color, segments=20, rings=8, scale=(1, 1, 0.45))
    for k in (0.15, 0.5, 0.85):
        b.cylinder((x, y, z + h * k), r + 0.12, 0.4, band, segments=20)


def chimney(b, x, y, z, r, h, color="brick", ring=TRIM):
    b.cone((x, y, z + h / 2), r, r * 0.68, h, color, segments=16)
    for k, c in ((0.72, ring), (0.86, "red"), (0.99, ring)):
        rr = r * (1 - 0.32 * k) + 0.15
        b.cylinder((x, y, z + h * k), rr, h * 0.045, c, segments=16)


# -- Commercial -------------------------------------------------------------------------------------------------------
def market():
    """An open market hall: a wide gable on timber posts over fruit stalls."""
    b = K.Builder("Market")
    w, d = 42.0, 30.0
    f = Block(b, w, d)
    f.solid(0, 0.4, "concrete", 0.1)
    back = Block(b, w - 2, 9, 0, -10)
    back.solid(0.3, 15)
    back.ribbon("F", 9.6, 12.8, 8)
    for x in (-19, -9.5, 0, 9.5, 19):
        for y in (-4, 13.4):
            bx(b, x - 0.7, x + 0.7, y - 0.7, y + 0.7, 0.3, 15.4, "wood", 0.15)
            bx(b, x - 1.0, x + 1.0, y - 1.0, y + 1.0, 0.3, 1.5, "gray", 0.12)
    f.box("F", -21, 21, -2.4, -0.8, 14.4, 16.2, "wood_dark", 0.2)
    gable_roof(b, w, d, 16.0, 9.5, "green_dark", ends=TRIM, over=2.0)
    S.disc(f, 0, 0.1, 20.4, 2.6, 0.5, "mustard")
    S.disc(f, 0, 0.3, 20.4, 2.1, 0.5, "white")
    fruit = ("red", "brand_orange", "leaf_light", "yellow", "purple", "coral")
    for i, x in enumerate((-14.2, -4.8, 4.8, 14.2)):
        bx(b, x - 3.6, x + 3.6, 5.4, 9.4, 0.4, 3.2, "wood_light", 0.15)
        for k in range(3):
            c = fruit[(i * 2 + k) % 6]
            bx(b, x - 3.3 + k * 2.3, x - 1.3 + k * 2.3, 5.8, 9.2, 3.2, 3.8, "wood", 0.08)
            for m in range(4):
                b.sphere((x - 2.8 + k * 2.3 + (m % 2) * 1.0, 6.7 + (m // 2) * 1.5, 4.0), 0.72, c, segments=8, rings=6)
        for q in range(6):  # each stall's own little awning
            bx(b, x - 3.9 + q * 1.3, x - 2.6 + q * 1.3, 4.6, 10.4, 9.0, 9.35, ("red", "brand_orange", "fabric_teal", "sign_pink")[i] if q % 2 else TRIM, 0)
        for q in (-3.6, 3.6):
            bx(b, x + q - 0.15, x + q + 0.15, 10.0, 10.3, 0.4, 9.1, "gray_dark", 0)
    return b, f, "market", 25, [f.sign("MARKET ROW", 16.6, "green_dark", 0.2, h=3.2, tall=2.4)]


# -- Downtown ---------------------------------------------------------------------------------------------------------
def city_tower():
    """A stepped skyscraper with a crown and a spire."""
    b, f = start("CityTower", 34, 34, 16)
    for side in "FLRB":
        f.ribbon(side, 2.4, 12.4, 6, frame="mustard")
    f.cap(14.6, 16.6, 0.9, "mustard", 0.2)
    f.door(0, "navy", 9.4)
    tiers = ((30, 16.6, 58, 6), (23, 58, 84, 5), (16, 84, 102, 4))
    for size, z0, z1, n in tiers:
        t = Block(b, size, size)
        t.solid(z0, z1)
        for side in "FLRB":
            t.strips(side, z0 + 1.2, z1 - 2.2, n, 5.2)
        t.cap(z1 - 1.4, z1 + 0.8, 0.8, TRIM, 0.2)
        for x in (-1, 1):
            for y in (-1, 1):
                b.box((x * (size / 2 - 0.6), y * (size / 2 - 0.6), z1 + 2.6), (1.8, 1.8, 4.2), "mustard", bevel=0.2)
    for r, z, h in ((5.4, 102.6, 5), (3.8, 107.6, 4.4), (2.2, 112, 4)):
        b.cylinder((0, 0, z + h / 2), r, h, "glass", segments=12)
        b.cylinder((0, 0, z + h), r + 0.4, 0.7, "mustard", segments=12)
    b.cone((0, 0, 125), 1.1, 0.1, 18, "mustard", segments=10)
    return b, f, "stepped tower", 104, [f.sign("CITY TOWER", 15.6, "navy", 1.1, h=3.2, tall=2.4)]


def harbor_offices():
    """A bow-fronted glass office shaped like a ship's sail."""
    b = K.Builder("HarborOffices")
    w, d, h = 38.0, 30.0, 52.0
    f = Block(b, w, d)
    slab = Block(b, w, 14, 0, -8)
    slab.solid(0, h)
    slab.strips("B", 3, h - 3, 6, 8)
    for side in "LR":
        slab.strips(side, 3, h - 3, 2, 8)
    b.cylinder((0, -1.5, h / 2 - 1), 16.2, h - 2, "glass", segments=28)
    for k in range(7):
        b.cylinder((0, -1.5, 1.2 + k * 8.1), 16.7, 1.5, TRIM, segments=28)
    for k in range(9):
        a = math.radians(10 + k * 20)
        b.box((math.cos(a) * 16.4, -1.5 + math.sin(a) * 16.4, h / 2 - 1), (0.6, 0.6, h - 3), TRIM, rot=(math.degrees(a), 0, 0), bevel=0)
    f.box("F", -4.6, 4.6, -3, 0.2, 8.6, 9.6, "fabric_teal", 0.2, 2)
    f.box("F", -3, 3, -0.8, -0.2, 0.3, 8.0, "navy", 0.1)
    f.box("F", -2.5, 2.5, -0.3, -0.1, 1.4, 7.4, "glass", 0)
    slab.cap(h - 0.4, h + 1.0, 0.7, TRIM, 0.2)
    plate(b, [(-15, h + 1), (-1, h + 1), (-1, h + 24)], 3.6, 4.8, "white")
    plate(b, [(1, h + 1), (12, h + 1), (1, h + 16)], 3.7, 4.7, "coral")
    b.cylinder((0, 4.7, h + 11), 0.4, 23, "wood", segments=8)
    return b, f, "bow front", h, [f.sign("HARBOR OFFICES", 11.4, "navy", -0.2, w=21, h=3)]


def tech_hub():
    """Three shifted slabs with roof gardens and a glass ball on top."""
    b = K.Builder("TechHub")
    f = Block(b, 42, 32)
    levels = ((38, 28, 0, 0, 0, 13), (34, 26, 4, 2.4, 13, 25), (28, 22, -6, -1, 25, 37))
    for i, (w, d, x, y, z0, z1) in enumerate(levels):
        t = Block(b, w, d, x, y)
        t.solid(z0, z1)
        for side in "FLRB":
            t.ribbon(side, z0 + 3.0, z1 - 2.6, 7 if side in "FB" else 5, frame="charcoal")
        t.cap(z1 - 0.7, z1 + 0.6, 1.4, TRIM, 0.3)
        for k in range(6):
            b.box((x + (-1 if i % 2 else 1) * (w / 2 - 2), y - d / 2 + 3 + k * (d - 6) / 5, z1 + 1.4), (2.6, 3.4, 2.2), "green" if k % 2 else "leaf_light", bevel=0.6, segments=2)
    levels0 = Block(b, 38, 28)
    levels0.door(-6, "brand_orange", 8.6)
    b.cylinder((-6, -1, 38.4), 7.5, 1.6, "charcoal", segments=22)
    b.sphere((-6, -1, 44.6), 7.4, "glass", segments=20, rings=12)
    for a in (0, 60, 120):
        b.box((-6, -1, 44.6), (15.2, 0.5, 0.5), TRIM, rot=(a, 0, 0), bevel=0)
    b.cylinder((-6, -1, 44.6), 7.6, 0.6, TRIM, segments=20)
    b.cylinder((10, -4, 32), 0.3, 13, "steel", segments=8)
    b.sphere((10, -4, 38.8), 0.9, "red", segments=10, rings=6)
    return b, f, "shifted slabs", 37, [levels0.sign("TECH HUB", 11.4, "brand_orange", 3.4, x=5, h=3, tall=2.3)]


def round_tower():
    """A round apartment tower wrapped in balconies."""
    b = K.Builder("RoundTower")
    f = Block(b, 32, 32)
    b.cylinder((0, 0, 6), 15.6, 12, "charcoal", segments=28)
    b.cylinder((0, 0, 6), 15.75, 7, "glass", segments=28)
    b.cylinder((0, 0, 12.4), 16.2, 1.2, TRIM, segments=28)
    for k in range(7):
        z = 13 + k * 8
        b.cylinder((0, 0, z + 4), 13.2, 8, "glass" if k % 2 else PAINT, segments=24)
        turn = k * 24
        b.cylinder((0, 0, z + 0.4), 15.4, 0.9, TRIM, segments=28)
        for m in range(4):
            a = math.radians(turn + m * 90)
            b.box((math.cos(a) * 14.4, math.sin(a) * 14.4, z + 4), (2.0, 7.0, 7.4), PAINT, rot=(math.degrees(a), 0, 0), bevel=0.15)
            a += math.radians(45)
            b.box((math.cos(a) * 14.6, math.sin(a) * 14.6, z + 1.8), (1.6, 5.0, 1.6), "green" if (k + m) % 2 else "leaf_light", rot=(math.degrees(a), 0, 0), bevel=0.4, segments=2)
    b.cylinder((0, 0, 69.6), 14.2, 1.4, TRIM, segments=28)
    b.cylinder((0, 0, 72), 8, 4, "wood", segments=20)
    b.cylinder((0, 0, 74.4), 9.2, 0.8, "coral", segments=20)
    f.box("F", -4, 4, -2, 1.0, 9.6, 10.6, "coral", 0.3, 2)
    f.box("F", -2.6, 2.6, -0.8, 0.1, 0.2, 8.8, "coral", 0.12)
    f.box("F", -2.1, 2.1, 0.05, 0.16, 1.4, 8.0, "glass", 0)
    return b, f, "round tower", 70, []


def plaza_tower():
    """Two leaning glass slabs joined by sky bridges."""
    b, f = start("PlazaTower", 40, 30, 12)
    for side in "FLRB":
        f.ribbon(side, 2.6, 9.4, 7, frame="charcoal")
    f.cap(11.2, 12.6, 1.2, TRIM, 0.3)
    f.door(0, "purple", 8.6)
    for x, h, tip in ((-11, 78, 8), (11, 64, -8)):
        t = Block(b, 15, 22, x)
        t.solid(12.6, h)
        for side in "FLRB":
            t.strips(side, 14, h - 2, 3 if side in "FB" else 4, 6.5, frame=PAINT, share=0.78)
        # A slanted top, high on the outside.
        lo, hi = (x - 7.5, x + 7.5)
        plate(b, [(lo, h), (hi, h), (lo if tip > 0 else hi, h + 9)], -11, 11, "purple")
    for z in (30, 50):
        bx(b, -4, 4, -4, 4, z, z + 6, "glass", 0)
        for q in (z - 0.5, z + 5.6):
            bx(b, -4, 4, -4.4, 4.4, q, q + 0.9, TRIM, 0.1)
    return b, f, "twin slabs", 72, [f.sign("THE PLAZA", 11.6, "purple", 1.4, h=3, tall=2.3)]


def museum():
    """A museum with a great copper dome behind a column porch."""
    b, f = start("Museum", 44, 34, 20)
    for u in (-15.5, 15.5):
        S.window(f, "arch", "F", u, 5.5, None, 0)
    for side in "LRB":
        f.strips(side, 4, 16, 4, 20, share=0.34)
    f.cap(18.4, 20.8, 0.8, TRIM, 0.2)
    bx(b, -11, 11, 17, 20.8, 0, 1.2, "concrete", 0.15)
    for x in (-9.4, -5.8, 5.8, 9.4):
        b.cylinder((x, 19.2, 9), 0.95, 15.6, TRIM, segments=14)
        for z in (1.6, 16.6):
            b.box((x, 19.2, z), (2.5, 2.5, 0.8), TRIM, bevel=0.15)
    bx(b, -11.4, 11.4, 16.8, 21.0, 17, 19.6, TRIM, 0.2)
    b.gable((0, 18.8, 22), (4.4, 23, 5), TRIM, rot=(90, 0, 0))
    f.door(0, "maroon", 10.5)
    b.cylinder((0, -2, 23.5), 12.4, 6, PAINT, segments=24)
    for k in range(12):
        a = math.radians(k * 30 + 15)
        b.box((math.cos(a) * 12.35, -2 + math.sin(a) * 12.35, 23.6), (0.4, 2.2, 4.0), "glass", rot=(math.degrees(a), 0, 0), bevel=0)
    b.cylinder((0, -2, 26.8), 13.0, 1.0, TRIM, segments=24)
    b.sphere((0, -2, 27), 12.2, "mint", segments=24, rings=12, scale=(1, 1, 0.8))
    b.cylinder((0, -2, 37.6), 2.0, 3.0, TRIM, segments=12)
    b.cone((0, -2, 40.8), 2.4, 0.1, 3.6, "mint", segments=12)
    return b, f, "dome", 20, [f.sign("CITY MUSEUM", 18.2, "maroon", 4.2, w=17, h=2.4, tall=2.0)]


# -- Industrial -------------------------------------------------------------------------------------------------------
def north_warehouse():
    """A long ribbed shed, three docks under one canopy."""
    b, f = start("NorthWarehouse", 58, 40, 20)
    for side in "LRB":
        f.ribs(side, 1, 19.4, 9)
    for u in (-19, -3, 13):
        f.dock("F", u, 11, 11.5, "steel", 0)
        for s in (-1, 1):
            f.box("F", u + s * 5.2 - 0.5, u + s * 5.2 + 0.5, 0.7, 1.5, 0.2, 3.2, "yellow", 0.15)
    f.box("F", -26.5, 20.5, 0, 6.0, 13.6, 14.4, "brand_orange", 0.2, 2)
    f.door(24.4, "brand_orange", 8, double=False)
    f.box("F", 21.8, 27, 0.05, 0.4, 11, 15, "glass", 0)
    f.cap(19.2, 20.4, 0.7, TRIM, 0.2)
    b.gable((0, 0, 25), (58, 40, 9.4), PAINT)
    ang, slope = math.degrees(math.atan2(9.4, 20)), math.hypot(9.4, 20) + 1
    for s in (1, -1):
        b.box((0, s * 10.4, 25.2), (60, slope, 0.8), "roof_slate", rot=(0, -s * ang, 0), bevel=0.15)
    for x in (-20, -7, 7, 20):
        b.cylinder((x, 0, 31), 1.6, 3.2, "gray_light", segments=14)
        b.cone((x, 0, 33.2), 2.3, 0.5, 1.6, "gray_dark", segments=14)
    return b, f, "long shed", 24, [f.sign("NORTH WAREHOUSE", 17, "navy", 0.4, x=-3, w=30, h=3.4, tall=2.6)]


def freight_yard():
    """Stacked containers under a yellow gantry crane, with a small yard office."""
    b = K.Builder("FreightYard")
    f = Block(b, 60, 36)
    f.solid(0, 0.4, "concrete", 0.1)
    office = Block(b, 14, 16, -21, 8)
    office.solid(0.3, 11)
    office.ribbon("F", 5.2, 8.6, 4, frame="charcoal")
    office.cap(10.6, 11.8, 0.9, TRIM, 0.2)
    up = Block(b, 11, 11, -21, 7)
    up.solid(11.6, 19)
    for side in "FLRB":
        up.ribbon(side, 13.6, 17.4, 3, inset=0.5, frame="charcoal")
    up.cap(18.6, 19.8, 1.0, "mustard", 0.2)
    colors = ("red", "fabric_teal", "brand_orange", "purple", "green_dark", "coral", "navy", "mustard", "gray_light")
    boxes = [(-2, 12, 0), (13.5, 12, 0), (-2, 12, 1), (-2, 3, 0), (13.5, 3, 0), (13.5, 3, 1), (-2, 3, 1), (-2, 3, 2), (6, -7, 0), (6, -7, 1), (-20, -9, 0), (-20, -9, 1)]
    for i, (x, y, lv) in enumerate(boxes):
        c, z = colors[i % 9], 0.4 + lv * 7.2
        bx(b, x - 7.2, x + 7.2, y - 3.6, y + 3.6, z, z + 7.0, c, 0.15)
        for k in range(9):
            for s in (-1, 1):
                bx(b, x - 6.4 + k * 1.6 - 0.25, x - 6.4 + k * 1.6 + 0.25, y + s * 3.6 - 0.12, y + s * 3.6 + 0.12, z + 0.6, z + 6.4, c, 0)
        for q in (-6.9, 6.9):
            bx(b, x + q - 0.35, x + q + 0.35, y - 3.75, y + 3.75, z, z + 7.1, "gray_dark", 0)
    for x in (-11, 27):
        for y in (-15, 16.4):
            bx(b, x - 0.9, x + 0.9, y - 0.9, y + 0.9, 0.3, 32, "yellow", 0.2)
            bx(b, x - 1.5, x + 1.5, y - 1.8, y + 1.8, 0.3, 2.2, "charcoal", 0.2)
        bx(b, x - 1.1, x + 1.1, -17, 17.6, 31, 33.4, "yellow", 0.2)
    for y in (-3, 3):
        bx(b, -15, 29.5, y - 0.8, y + 0.8, 33.2, 35.6, "yellow", 0.2)
    bx(b, 4, 11, -4.4, 4.4, 35.4, 38.4, "charcoal", 0.3)
    for y in (-2, 2):
        bx(b, 7.3, 7.6, y - 0.12, y + 0.12, 24, 34, "gray_dark", 0)
    bx(b, 1, 14, -2.8, 2.8, 23.2, 24.2, "yellow", 0.15)
    return b, f, "container yard", 24, [office.sign("FREIGHT YARD", 2.9, "charcoal", 0.3, w=13, h=2.2, tall=1.6)]


def logistics_center():
    """A smooth white hall with a glass corner drum and a parcel on the roof."""
    b, f = start("LogisticsCenter", 60, 38, 22)
    f.band(8.6, 10.2, 0.25, "brand_orange", 0.1)
    f.band(11, 12, 0.25, "brand_orange", 0.1)
    b.cylinder((22, 11, 13), 11, 26, "glass", segments=26)
    for z in (0.8, 8.8, 17, 25.6):
        b.cylinder((22, 11, z), 11.4, 1.3, TRIM, segments=26)
    for k in range(9):
        a = math.radians(-60 + k * 22)
        b.box((22 + math.cos(a) * 11.1, 11 + math.sin(a) * 11.1, 13), (0.5, 0.5, 25), TRIM, rot=(math.degrees(a), 0, 0), bevel=0)
    for u in (-24, -14.5, -5, 4.5):
        f.dock("F", u, 6.6, 7.6, "brand_orange")
        f.box("F", u - 4, u + 4, 0.2, 2.8, 8.9, 9.7, "charcoal", 0.12)
    f.cap(21.2, 22.6, 0.6, TRIM, 0.2)
    b.box((-10, 2, 28), (14, 12, 11), "cardboard", rot=(16, 0, 0), bevel=0.4, segments=2)
    b.box((-10, 2, 28.05), (14.2, 2.4, 11.2), "tape", rot=(16, 0, 0), bevel=0.1)
    for x in (4, 9):
        S.ac_unit(b, x, -10, 22.4, 1.4)
    return b, f, "hall with drum", 22, [f.sign("LOGISTICS CENTER", 16.6, "charcoal", 0.4, x=-10, w=32, h=3.6, tall=2.7)]


def rail_depot():
    """A train shed: one great glass arch between two clock towers."""
    b = K.Builder("RailDepot")
    f = Block(b, 54, 36)
    hall = Block(b, 36, 34, 0, -1)
    hall.solid(0, 14)
    arc = [math.pi * i / 16 for i in range(17)]
    n, r = len(arc), 18.0
    curve = [(math.cos(a) * r, 13.8 + math.sin(a) * r * 0.78) for a in arc]
    plate(b, curve, -18, 15.6, "roof_slate")
    plate(b, curve, 15.6, 16.1, "glass")
    for i in range(n):
        a = arc[i]
        for y in (16.3,):
            b.box((math.cos(a) * r, y, 13.8 + math.sin(a) * r * 0.78), (3.9, 1.6, 1.4), TRIM, rot=(0, 0, 90 - math.degrees(a)), bevel=0.1)
    for x in (-12, -6, 0, 6, 12):
        top = 13.8 + math.sqrt(max(0, 1 - (x / r) ** 2)) * r * 0.78
        bx(b, x - 0.3, x + 0.3, 15.9, 16.6, 13.8, top, TRIM, 0)
    bx(b, -17, 17, 15.9, 16.7, 19.4, 20.2, TRIM, 0)
    for u in (-9.5, 0, 9.5):
        hall.dock("F", u, 6.4, 9.4, "maroon")
    for x in (-22.5, 22.5):
        t = Block(b, 9, 12, x, 10)
        t.solid(0, 34)
        for z in (5, 13, 21):
            t.box("F", -1.6, 1.6, 0, 0.3, z, z + 5, TRIM, 0)
            t.box("F", -1.2, 1.2, 0.2, 0.4, z + 0.3, z + 4.6, "glass", 0)
        t.cap(26.4, 27.6, 0.7, TRIM, 0.2)
        t.cap(33.4, 35, 1.0, TRIM, 0.2)
        b.cylinder((x, 16.2, 30.6), 2.6, 0.5, "mustard", segments=20, axis="Y")
        b.cylinder((x, 16.4, 30.6), 2.2, 0.5, "white", segments=20, axis="Y")
        b.box((x, 16.7, 31.3), (0.3, 0.15, 1.6), "charcoal", bevel=0)
        b.box((x + 0.6, 16.7, 30.6), (1.3, 0.15, 0.3), "charcoal", bevel=0)
        b.cone((x, 10, 39.6), 7.4, 0.2, 9, "roof_red", segments=4, rot=(45, 0, 0))
    return b, f, "arched train shed", 30, [hall.sign("RAIL DEPOT", 12.2, "maroon", 0.8, w=20, h=3, tall=2.3)]


def cold_storage():
    """An ice-white cube with a snowflake wall, icicles and coolant tanks."""
    b, f = start("ColdStorage", 50, 34, 26)
    for side in "LRB":
        f.ribs(side, 1, 25, 8, "pastel_blue", 0.2)
    f.cap(24.6, 26.6, 0.8, "white", 0.3)
    for i in range(16):
        u, long = -23.5 + i * 3.13, (3.2, 1.8, 4.4, 2.4)[i % 4]
        b.cone((u, 17.6, 24.8 - long / 2), 0.15, 0.85, long, "pastel_blue", segments=8)
    for a in range(0, 180, 60):
        b.box((-10, 17.4, 15.6), (15, 0.8, 1.1), "white", rot=(0, 0, a), bevel=0.15)
    for k in range(6):
        t = math.radians(k * 60)
        cx, cz = -10 + math.cos(t) * 5, 15.6 + math.sin(t) * 5
        for s in (-1, 1):
            q = t + s * math.radians(45)
            b.box((cx + math.cos(q) * 1.4, 17.4, cz + math.sin(q) * 1.4), (3, 0.75, 0.8), "white", rot=(0, 0, -math.degrees(q)), bevel=0.1)
    for u in (6, 17):
        f.dock("F", u, 7.6, 9.6, "brand_blue_light")
        f.box("F", u - 5, u + 5, 0.2, 3.6, 11.2, 12.2, "navy", 0.2)
    f.door(-20, "navy", 7.6, double=False)
    for x in (-16, -7):
        tank(b, x, -7, 26.4, 3.6, 7, "white", "brand_blue_light")
    for x in (6, 15):
        b.box((x, -4, 28.8), (7, 9, 4.6), "gray_light", bevel=0.3)
        for y in (-6.2, -1.8):
            b.cylinder((x, y, 31.2), 1.8, 0.5, "charcoal", segments=16)
    return b, f, "ice cube", 26, [f.sign("COLD STORAGE", 17, "navy", 0.4, x=11.5, w=24, h=3.4, tall=2.5)]


def lumber_yard():
    """An open A-frame timber barn over stacked planks and logs."""
    b = K.Builder("LumberYard")
    f = Block(b, 56, 34)
    f.solid(0, 0.4, "concrete", 0.1)
    for y in (-14, -4.5, 5, 14.4):
        for s in (-1, 1):
            b.box((-9 + s * 9.6, y, 13), (1.5, 1.5, 28.4), "wood_dark", rot=(0, 0, -s * 42), bevel=0.15)
        bx(b, -19, 1, y - 0.6, y + 0.6, 11.4, 12.8, "wood_dark", 0.12)
    ang = 42 - 90
    for s in (1, -1):
        b.box((-9 + s * 10.4, 0, 13.8), (30.4, 33, 0.8), PAINT, rot=(0, 0, s * -ang), bevel=0.15)
    bx(b, -10.4, -7.6, -17, 17, 23.6, 25, TRIM, 0.3)
    for i, (x, n) in enumerate(((-15.4, 4), (-9, 5), (-2.6, 4))):
        for k in range(n):
            bx(b, x - 2.8, x + 2.8, -13, 12 - i % 2, 0.5 + k * 1.5, 1.8 + k * 1.5, ("wood_light", "wood", "facade_sand")[(i + k) % 3], 0.1)
            for m in (-8, 0, 8):
                bx(b, x - 2.6, x + 2.6, m - 0.3, m + 0.3, 1.7 + k * 1.5, 2.1 + k * 1.5, "wood_dark", 0)
    for row in range(4):
        for k in range(4 - row):
            b.cylinder((11.4 + k * 3.7 + row * 1.85, 6, 2.2 + row * 3.1), 1.8, 18, "bark", segments=14, axis="Y", cap_color="wood_light")
    shop = Block(b, 14, 12, 19, -9)
    shop.solid(0.3, 12)
    shop.box("F", -5.5, 5.5, 0, 0.3, 9.0, 11.2, "glass", 0)
    gable_roof(b, 14, 12, 12, 5, "roof_red", 19, -9)
    for x in (9.4, 26.6):
        bx(b, x - 0.4, x + 0.4, -3.4, 15.4, 0.4, 6.4 if x < 20 else 5, "gray_dark", 0.1)
    b.cylinder((-9, 16.8, 18.6), 4.0, 0.5, "steel", segments=24, axis="Y")
    for k in range(16):
        a = math.radians(k * 22.5)
        b.box((-9 + math.cos(a) * 4.1, 16.8, 18.6 + math.sin(a) * 4.1), (1.0, 0.45, 1.0), "steel", rot=(0, 0, 20 - k * 22.5), bevel=0)
    b.cylinder((-9, 17.1, 18.6), 1.2, 0.5, "red", segments=14, axis="Y")
    return b, f, "timber A-frame", 16, [f.sign("LUMBER YARD", 12.2, "green_dark", -1.6, x=-9, w=18, h=2.8)]


def tool_works():
    """A brick mill: saw-tooth roof, tall arched windows, two chimneys and a giant spanner."""
    b, f = start("ToolWorks", 52, 36, 20)
    for i in range(7):
        u = -22.3 + i * 7.43
        if i in (1, 5):
            f.dock("F", u, 5.8, 10, "charcoal")
        elif i != 3:
            f.box("F", u - 2.3, u + 2.3, 0, 0.3, 4, 12, TRIM, 0)
            S.disc(f, u, 0.05, 12, 2.3, 0.5, TRIM)
            f.box("F", u - 1.8, u + 1.8, 0.2, 0.4, 4.4, 12, "glass", 0)
            S.disc(f, u, 0.2, 12, 1.8, 0.4, "glass")
            f.box("F", u - 0.15, u + 0.15, 0.3, 0.5, 4.4, 13.7, TRIM, 0)
        f.box("F", u - 3.95, u - 3.25, 0, 0.7, 0.5, 18.6, "terracotta", 0.12)
    f.box("F", 25.2, 25.9, 0, 0.7, 0.5, 18.6, "terracotta", 0.12)
    f.door(0, "yellow", 8.6)
    for side in "LRB":
        f.strips(side, 5, 14, 5, 20, share=0.4)
    f.cap(18.4, 20.4, 0.7, TRIM, 0.2)
    for i in range(5):
        x0 = -25.4 + i * 10.2
        plate(b, [(x0, 20.2), (x0 + 10, 20.2), (x0 + 10, 27.6)], -17, 17, PAINT)
        plate(b, [(x0 - 0.2, 20.3), (x0 + 10, 27.6), (x0 + 10, 27.9), (x0 - 0.2, 20.6)], -17.2, 17.2, "steel")
        bx(b, x0 + 9.9, x0 + 10.15, -16.4, 16.4, 21, 27.2, "glass", 0)
        bx(b, x0 + 9.7, x0 + 10.4, -17.3, 17.3, 27.2, 28, TRIM, 0)
    chimney(b, -19, -11, 20, 2.6, 34)
    chimney(b, -10, -11, 20, 2.2, 26)
    b.box((14, 12, 33.5), (2.4, 1.6, 15), "steel", rot=(0, 0, 24), bevel=0.3)
    for z, x, s in ((41.4, 17.5, 1), (25.6, 10.5, -1)):
        for q in (-1.8, 1.8):
            b.box((x + q, 12, z + s * 1.4), (1.7, 1.7, 4.6), "steel", rot=(0, 0, 24), bevel=0.25)
        b.box((x, 12, z - s * 0.8), (5.4, 1.7, 2.6), "steel", rot=(0, 0, 24), bevel=0.4)
    return b, f, "brick mill", 22, [f.sign("TOOL WORKS", 16.4, "charcoal", 0.6, w=20, h=3.2, tall=2.4)]


def glass_works():
    """Bottle-shaped kilns rising from a hall of coloured glass."""
    b, f = start("GlassWorks", 48, 34, 15)
    tints = ("coral", "yellow", "mint", "brand_blue_light", "lavender", "sign_pink")
    for side in "FLR":
        n = 10 if side == "F" else 7
        step = 2 * f.half(side) / n
        for i in range(n):
            if side == "F" and i in (4, 5):
                continue
            u = -f.half(side) + (i + 0.5) * step
            for k in range(3):
                f.box(side, u - step / 2 + 0.35, u + step / 2 - 0.35, 0.02, 0.35, 1.6 + k * 3.9, 5.0 + k * 3.9, tints[(i * 2 + k * 3) % 6] if (i + k) % 2 else "glass", 0)
    f.door(0, "purple", 9)
    f.cap(14, 15.6, 0.8, TRIM, 0.2)
    for x, y, s in ((-12, -3, 1.0), (10, -6, 0.8)):
        prof = ((0, 9.6), (7, 9.2), (13, 7.6), (18, 5.0), (23, 3.2), (29, 2.8))
        for (z0, r0), (z1, r1) in zip(prof, prof[1:]):
            b.cone((x, y, 15.4 + (z0 + z1) / 2 * s), r0 * s, r1 * s, (z1 - z0) * s, "brick", segments=20)
        for z, r in ((0.6, 9.8), (13, 7.9), (28.6, 3.3)):
            b.cylinder((x, y, 15.4 + z * s), r * s, 1.1 * s, TRIM, segments=20)
        for k in range(5):
            a = math.radians(18 + k * 36)
            b.box((x + math.cos(a) * 9.3 * s, y + math.sin(a) * 9.3 * s, 15.4 + 3.4 * s), (0.8, 2.6 * s, 3.6 * s), "charcoal", rot=(math.degrees(a), 0, 0), bevel=0)
            b.box((x + math.cos(a) * 9.4 * s, y + math.sin(a) * 9.4 * s, 15.4 + 3.0 * s), (0.9, 1.7 * s, 2.3 * s), "brand_orange", rot=(math.degrees(a), 0, 0), bevel=0)
    b.cone((19, 9, 18.6), 2.4, 3.0, 6, "mint", segments=16)
    b.cone((19, 9, 23.4), 3.0, 0.9, 3.6, "mint", segments=16)
    b.cylinder((19, 9, 26.6), 0.9, 3, "mint", segments=16)
    b.cylinder((19, 9, 28.4), 1.2, 0.9, "wood", segments=16)
    return b, f, "bottle kilns", 16, [f.sign("GLASS WORKS", 12, "purple", 0.6, w=17.5, h=2.8)]


def power_plant():
    """Two cooling towers over a turbine hall."""
    b, f = start("PowerPlant", 46, 36, 14)
    f.ribbon("F", 6, 10.6, 9, frame="charcoal")
    for side in "LR":
        f.ribbon(side, 6, 10.6, 6, frame="charcoal")
    f.cap(13, 14.6, 0.7, "yellow", 0.2)
    for x, y, s in ((-11, -5, 1.0), (11, -5, 0.86)):
        prof = ((0, 10.4), (8, 8.6), (16, 7.2), (22, 6.8), (30, 7.6))
        for (z0, r0), (z1, r1) in zip(prof, prof[1:]):
            b.cone((x, y, 14.4 + (z0 + z1) / 2 * s), r0 * s, r1 * s, (z1 - z0) * s, "offwhite", segments=24)
        for z, r, c in ((29.4, 7.8, "red"), (26, 7.4, "red"), (0.5, 10.7, "gray")):
            b.cylinder((x, y, 14.4 + z * s), r * s, 1.7 * s, c, segments=24)
        for i, (dx, dz, r) in enumerate(((0, 1, 4.2), (2.6, 4, 3.6), (-1.6, 6.4, 3.0))):
            b.sphere((x + dx, y, 14.4 + 30 * s + dz), r * s, "white", segments=14, rings=8)
    b.cylinder((0, 10, 16.4), 1.2, 30, "steel", segments=12, axis="X")
    for x in (-12, 0, 12):
        bx(b, x - 0.5, x + 0.5, 9.5, 10.5, 14, 16.4, "gray_dark", 0)
    return b, f, "cooling towers", 15, [f.sign("CITY POWER", 3.4, "charcoal", 0.4, w=18, h=2.8)]


def brewery():
    """Copper kettles behind glass and a row of tall silos."""
    b, f = start("SodaFactory", 46, 34, 18)
    f.box("F", -21, 5, 0, 0.3, 2, 13.4, TRIM, 0.12)
    f.box("F", -20.4, 4.4, 0.2, 0.36, 2.6, 12.8, "glass", 0)
    for x in (-15.6, -8, -0.4):
        b.sphere((x, 17.3, 6), 3.1, "terracotta", segments=16, rings=10, scale=(1, 0.35, 1.1))
        b.cone((x, 17.4, 10.2), 0.9, 0.5, 3.4, "terracotta", segments=10)
    f.dock("F", 14, 8.6, 10, "red")
    for side in "LB":
        f.strips(side, 5, 13, 4, 20, share=0.4)
    f.cap(16.6, 18.6, 0.8, "red", 0.2)
    for x, h in ((-16, 22), (-7.4, 26), (1.2, 22)):
        tank(b, x, -8, 18, 3.9, h, "white", "red")
    # A giant bottle of soda.
    b.cylinder((14, 6, 25), 4.2, 13, "coral", segments=20)
    b.cylinder((14, 6, 25), 4.35, 5, "white", segments=20)
    b.cone((14, 6, 34), 4.2, 1.5, 5, "coral", segments=20)
    b.cylinder((14, 6, 38), 1.5, 3.4, "coral", segments=16)
    b.cylinder((14, 6, 40), 1.9, 1.4, "yellow", segments=16)
    return b, f, "silos and bottle", 20, [f.sign("FIZZ FACTORY", 15, "red", 0.5, x=-8, w=21, h=3, tall=2.3)]


# -- Depot ------------------------------------------------------------------------------------------------------------
def hq():
    """Moving Empire headquarters: white decks, an orange fin and a giant moving box."""
    b = K.Builder("HQ")
    w, d = 60.0, 38.0
    f = Block(b, w, d)
    base = Block(b, w - 4, d - 6, 0, -1)
    base.solid(0, 13, "offwhite")
    base.ribbon("F", 2, 10.4, 10, frame="navy")
    for side in "LR":
        base.ribbon(side, 2, 10.4, 5, frame="navy")
    base.door(0, "navy", 9)
    for k, (tw, z0, z1) in enumerate(((w - 2, 13.4, 24), (w - 14, 24.6, 35))):
        t = Block(b, tw, d - 5, -k * 6.0, -1.5)
        t.solid(z0, z1)
        for side in "FLRB":
            t.ribbon(side, z0 + 3.0, z1 - 2.6, 9 if side in "FB" else 5)
        t.cap(z0 - 0.7, z0 + 0.7, 1.0, TRIM, 0.2)
        t.cap(z1 - 0.7, z1 + 0.7, 1.0, TRIM, 0.2)
    bx(b, 20.5, 23.5, 12, 19, 0, 46, "navy", 0.3, 2)
    f.box("F", -9, 9, -4, 2.6, 10.6, 11.8, "navy", 0.3, 2)
    for u in (-8, 8):
        f.box("F", u - 0.4, u + 0.4, 1.4, 2.2, 0.2, 10.8, TRIM, 0.12)
    b.box((-12, -4, 43), (16, 14, 14), "cardboard", rot=(-14, 0, 0), bevel=0.4, segments=2)
    b.box((-12, -4, 43.05), (16.2, 2.8, 14.2), "tape", rot=(-14, 0, 0), bevel=0.1)
    for s in (-1, 1):
        b.box((-12 + s * 10.2, -4 - s * 2.4, 49.2), (6.4, 13.6, 0.6), "cardboard", rot=(-14, 0, s * 28), bevel=0.1)
    b.cylinder((23, -10, 31), 0.3, 14, "steel", segments=8)
    bx(b, 23.2, 29, -10.1, -9.9, 34, 37.6, "brand_orange", 0)
    top = Block(b, w - 14, d - 5, -6, -1.5)
    return b, f, "headquarters", 35, [top.sign("MOVING EMPIRE HQ", 24.3, "navy", 1.4, w=40, h=6, tall=3.4)]


def fleet_garage():
    """The truck hall: three tall doors under a wavy roof."""
    b, f = start("FleetGarage", 80, 52, 22)
    for u in (-25, 0, 25):
        f.dock("F", u, 19, 16.4, "yellow")
        for s in (-1, 1):
            f.box("F", u + s * 11 - 0.7, u + s * 11 + 0.7, 0.4, 1.8, 0.2, 4.4, "yellow", 0.2)
    for side in "LR":
        f.ribbon(side, 11, 17, 7)
    f.cap(20.6, 22.6, 0.9, TRIM, 0.2)
    for i in range(3):
        x0 = -40 + i * 26.67
        arc = [(x0 + 13.33 - math.cos(a) * 13.33, 22.4 + math.sin(a) * 6.4) for a in [math.pi * k / 10 for k in range(11)]]
        plate(b, arc, -26, 26.2, "brand_orange" if i % 2 else "navy")
        plate(b, arc, 26.2, 26.7, TRIM)
        S.disc(f, x0 + 13.33, 0.7, 25.2, 1.9, 0.5, "glass")
    return b, f, "truck hall", 26, [f.sign("FLEET STORAGE & UPGRADES", 19.6, "navy", 1.2, w=50, h=3.4, tall=2.7)]


def depot_garage():
    """The low depot office behind the truck bays."""
    b, f = start("DepotGarage", 60, 12, 14)
    for u in (-22, -11, 11, 22):
        f.dock("F", u, 8.4, 8.8, "yellow")
    f.box("F", -4.8, 4.8, 0, 0.3, 1.6, 9.2, "navy", 0.12)
    f.box("F", -4.4, 4.4, 0.2, 0.4, 2, 8.8, "glass", 0)
    f.cap(13, 14.6, 0.9, "brand_blue", 0.25)
    for i in range(20):
        u = -28.5 + i * 3
    f.box("F", -29, 29, 0, 2.6, 10.2, 10.9, "brand_blue", 0.2, 2)
    return b, f, "depot office", 14, [f.sign("MOVING EMPIRE DEPOT", 14.6, "brand_orange", 0.6, w=36, h=4.6, tall=3.4)]


# -- Rooftop features for the kit rows --------------------------------------------------------------------------------
def t_anchor(b, x, y, z):
    b.cylinder((x, y, z + 6), 0.6, 9, "navy", segments=10)
    b.cylinder((x, y, z + 11.4), 1.5, 0.7, "navy", segments=16, axis="Y")
    b.cylinder((x, y, z + 11.4), 0.8, 0.8, "white", segments=12, axis="Y")
    b.box((x, y, z + 9), (5.4, 0.9, 0.9), "navy", bevel=0.2)
    for k in range(9):
        a = math.radians(200 + k * 17.5)
        b.box((x + math.cos(a) * 4.4, y, z + 5.6 + math.sin(a) * 4.4), (1.8, 1.0, 1.0), "navy", rot=(0, 0, -math.degrees(a) - 90), bevel=0.15)


def t_bike(b, x, y, z):
    for dx in (-3.6, 3.6):
        b.cylinder((x + dx, y, z + 3), 3.0, 0.5, "charcoal", segments=22, axis="Y")
        b.cylinder((x + dx, y, z + 3), 2.4, 0.6, "offwhite", segments=22, axis="Y")
        b.cylinder((x + dx, y, z + 3), 0.5, 0.9, "steel", segments=10, axis="Y")
    for x0, z0, x1, z1 in ((-3.6, 3, -1.6, 7), (-1.6, 7, 2.4, 7), (0, 2.6, -1.8, 7.6), (0, 2.6, 2.4, 7), (-3.6, 3, 0, 2.6), (3.6, 3, 2, 8.6)):
        b.box((x + (x0 + x1) / 2, y, z + (z0 + z1) / 2), (math.hypot(x1 - x0, z1 - z0), 0.55, 0.55), "red", rot=(0, 0, -math.degrees(math.atan2(z1 - z0, x1 - x0))), bevel=0.1)
    b.box((x - 1.9, y, z + 7.9), (2.2, 1.2, 0.6), "charcoal", bevel=0.2)
    b.box((x + 1.8, y, z + 8.7), (0.6, 3.4, 0.5), "charcoal", bevel=0.1)


def t_scales(b, x, y, z):
    b.cylinder((x, y, z + 0.5), 2.2, 1.0, "mustard", segments=16)
    b.cylinder((x, y, z + 5), 0.45, 9, "mustard", segments=10)
    b.box((x, y, z + 9), (10, 0.6, 0.6), "mustard", rot=(0, 0, 8), bevel=0.15)
    for s, dz in ((-1, 5.2), (1, 6.6)):
        b.cone((x + s * 4.8, y, z + dz - 0.4), 0.5, 2.1, 1.0, "mustard", segments=16)
        for q in (-1.4, 1.4):
            b.box((x + s * 4.8 + q / 2, y, z + dz + 1.4), (0.15, 0.15, 3.2), "mustard", rot=(0, 0, q * 14), bevel=0)


def t_dish(b, x, y, z):
    b.cylinder((x, y, z + 1.6), 1.2, 3.2, "gray_dark", segments=12)
    b.sphere((x, y + 0.6, z + 6), 4.4, "white", segments=20, rings=10, scale=(1, 0.32, 1))
    b.cylinder((x, y + 1.6, z + 6), 3.7, 0.5, "gray_light", segments=20, axis="Y")
    b.cylinder((x, y + 3.2, z + 6), 0.25, 3.4, "steel", segments=8, axis="Y")
    b.sphere((x, y + 5, z + 6), 0.8, "red", segments=10, rings=6)
    for i in range(4):  # the mast behind it
        b.box((x + 10, y - 6, z + 3 + i * 5.4), (2.4 - i * 0.5, 2.4 - i * 0.5, 5.2), "red" if i % 2 else "white", bevel=0.1)


def t_cross(b, x, y, z):
    b.cylinder((x, y, z + 1.4), 0.5, 2.8, "steel", segments=8)
    b.box((x, y, z + 6.4), (8, 1.4, 2.8), "green", bevel=0.25)
    b.box((x, y, z + 6.4), (2.8, 1.45, 8), "green", bevel=0.25)
    b.box((x, y + 0.1, z + 6.4), (6.6, 1.5, 1.3), "white", bevel=0)
    b.box((x, y + 0.1, z + 6.4), (1.3, 1.55, 6.6), "white", bevel=0)


def t_pad(b, x, y, z):
    b.box((x, y, z + 5), (12, 3, 6), "charcoal", bevel=0.9, segments=2)
    for s in (-1, 1):
        b.box((x + s * 5.2, y, z + 3), (3.6, 2.8, 5), "charcoal", rot=(0, 0, s * 22), bevel=0.8, segments=2)
    b.box((x - 3.2, y + 1.6, z + 5.6), (3, 0.6, 1), "white", bevel=0)
    b.box((x - 3.2, y + 1.6, z + 5.6), (1, 0.62, 3), "white", bevel=0)
    for dx, dz, c in ((2.4, 0, "red"), (4.4, 0, "brand_blue_light"), (3.4, 1.1, "yellow"), (3.4, -1.1, "green")):
        b.cylinder((x + dx, y + 1.6, z + 5.6 + dz), 0.6, 0.6, c, segments=12, axis="Y")


def t_paw(b, x, y, z):
    b.cylinder((x, y, z + 1.6), 0.5, 3.2, "steel", segments=8)
    b.sphere((x, y, z + 5), 2.9, "wood_dark", segments=16, rings=10, scale=(1.15, 0.45, 0.9))
    for dx, dz in ((-3.4, 7.4), (-1.3, 9), (1.3, 9), (3.4, 7.4)):
        b.sphere((x + dx, y, z + dz), 1.25, "wood_dark", segments=12, rings=8, scale=(0.85, 0.55, 1.15))


def t_cart(b, x, y, z):
    b.box((x, y, z + 5), (8, 5, 3.6), "red", rot=(0, 0, 4), bevel=0.4, segments=2)
    for i, c in enumerate(("leaf_light", "brand_orange", "yellow", "purple")):
        b.sphere((x - 2.7 + i * 1.8, y, z + 7.4), 1.4, c, segments=12, rings=8)
    for dx in (-2.8, 2.8):
        for dy in (-1.8, 1.8):
            b.cylinder((x + dx, y + dy, z + 1.1), 1.0, 0.6, "charcoal", segments=14, axis="Y")
        b.box((x + dx, y, z + 2.5), (0.5, 4, 1.8), "steel", bevel=0)
    b.box((x - 5, y, z + 7.6), (3, 4.6, 0.6), "steel", rot=(0, 0, -35), bevel=0.15)


def t_scissors(b, x, y, z):
    for s in (-1, 1):
        b.box((x - s * 1.0, y, z + 7.6), (0.9, 0.7, 8), "steel", rot=(0, 0, -s * 18), bevel=0.15)
        b.cylinder((x + s * 2.1, y, z + 2.2), 1.9, 0.8, "purple", segments=16, axis="Y")
        b.cylinder((x + s * 2.1, y, z + 2.2), 1.1, 0.9, "white", segments=14, axis="Y")
    b.cylinder((x, y, z + 4.6), 0.5, 1.0, "charcoal", segments=10, axis="Y")


def t_teapot(b, x, y, z):
    b.sphere((x, y, z + 3.6), 3.7, "mint", segments=18, rings=12, scale=(1.1, 1, 0.9))
    b.cylinder((x, y, z + 6.9), 1.9, 0.6, "white", segments=16)
    b.sphere((x, y, z + 7.8), 0.8, "coral", segments=10, rings=8)
    b.cone((x + 4.9, y, z + 5), 1.1, 0.6, 4.4, "mint", segments=12, rot=(0, 0, 44))
    for k in range(8):
        a = math.radians(100 + k * 23)
        b.box((x - 4.2 + math.cos(a) * 2.0, y, z + 3.9 + math.sin(a) * 2.4), (1.1, 0.8, 0.8), "mint", rot=(0, 0, -math.degrees(a) - 90), bevel=0.12)


ROWS = [
    D("HarborStore", (70, 130, 190), 36, 30, 13, 10.5, 1, "gable", "round", 4, "panes", "stripe", t_anchor, "HARBOR STOREFRONT", accent="red", frame="offwhite", door="navy", tile="roof_red", board="navy"),
    D("BikeShop", (255, 176, 84), 31, 28, 13, 10, 1, "barrel", "head", 2, "diner", "solid", t_bike, "BIKE SHOP", accent="fabric_teal", frame="fabric_teal", door="charcoal", door_at="right", tile="fabric_teal", board="fabric_teal"),
    D("LawOffices", (226, 206, 176), 37, 32, 16, 11, 3, "pediment", "arch", 4, "columns", None, t_scales, "LAW OFFICES", accent="maroon", frame="maroon", door="maroon", quoins=True, bands=True, board="maroon"),
    D("NewsStudio", (108, 92, 200), 41, 32, 14, 12, 3, "parapet", "factory", 5, "diner", "flat", t_dish, "NEWS STUDIO", accent="red", frame="charcoal", door="red", board="red", blade="LIVE", topper_at=-8),
    D("Pharmacy", (150, 214, 160), 26, 28, 12, 10, 1, "deck", "rect", 2, "arches", None, t_cross, "PHARMACY", accent="green", frame="green_dark", door="green_dark", board="green_dark", topper_at=5),
    D("Arcade", (84, 70, 170), 32, 30, 13, 11, 1, "sawtooth", "bay", 3, "diner", "marquee", t_pad, "PIXEL ARCADE", accent="magenta", frame="charcoal", door="yellow", tile="magenta", board="magenta", blade="PLAY"),
    D("PetShop", (244, 200, 150), 25, 26, 12, 10, 2, "gable", "arch", 3, "panes", "flat", t_paw, "HAPPY PAWS", accent="fabric_teal", frame="wood", door="fabric_teal", tile="terracotta", boxes="yellow", board="wood_dark"),
    D("Supermarket", (232, 96, 72), 48, 34, 16, 10, 0, "sawtooth", "rect", 1, "diner", "solid", t_cart, "FRESH MART", accent="green_dark", frame="offwhite", door="green_dark", tile="offwhite", board="green_dark"),
    D("Library", (170, 120, 96), 40, 32, 15, 11, 2, "mansard", "arch", 5, "columns", None, S.t_books, "LIBRARY", accent="green_dark", frame="wood_dark", door="green_dark", tile="green_dark", quoins=True, board="green_dark"),
    D("Clinic", (214, 236, 244), 34, 30, 13, 10, 4, "deck", "shutter", 3, "diner", "flat", S.t_solar, "CITY CLINIC", accent="red", frame="steel", door="red", shutter="red", bands=True, board="red"),
    D("Tailor", (196, 110, 150), 21, 26, 12, 10, 3, "stepgable", "shutter", 2, "panes", "solid", t_scissors, "STITCH & SEW", accent="purple", frame="purple", door="purple", tile="purple", shutter="purple", board="purple"),
    D("TeaHouse", (120, 168, 120), 26, 28, 12, 10.5, 2, "deck", "round", 2, "panes", "stripe", t_teapot, "TEA HOUSE", accent="leaf_light", frame="wood_dark", door="coral", tile="coral", board="wood_dark"),
]
# Each has its own shape; the paint colour is what the walls are tinted with.
OWN = {
    market: (250, 238, 214), city_tower: (232, 240, 250), harbor_offices: (244, 250, 250), tech_hub: (236, 240, 244), round_tower: (255, 226, 190),
    plaza_tower: (206, 196, 240), museum: (244, 228, 196), north_warehouse: (92, 160, 132), freight_yard: (236, 240, 236), logistics_center: (246, 246, 250),
    rail_depot: (206, 104, 82), cold_storage: (206, 232, 250), lumber_yard: (206, 92, 62), tool_works: (190, 90, 70), glass_works: (250, 244, 236),
    power_plant: (150, 166, 190), brewery: (255, 214, 120), hq: (38, 110, 225), fleet_garage: (60, 128, 232), depot_garage: (52, 118, 228),
}


def picture(path, width, height):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    shading = scene.display.shading
    shading.light, shading.color_type, shading.show_shadows, shading.show_cavity = "STUDIO", "TEXTURE", True, True
    shading.show_backface_culling = True  # Roblox hides back faces
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.exposure = 0.9
    scene.world = scene.world or bpy.data.worlds.new("World")
    scene.world.color = (0.35, 0.6, 0.8)
    cam = bpy.data.objects.get("Shot") or bpy.data.objects.new("Shot", bpy.data.cameras.new("Shot"))
    if cam.name not in scene.collection.objects:
        scene.collection.objects.link(cam)
    centre = Vector((-width / 2, 0, height / 2))
    cam.location = centre + Vector((60, 300, 85))
    cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.type, cam.data.clip_end = "ORTHO", 1000
    cam.data.ortho_scale = width + 14
    scene.camera = cam
    scene.render.resolution_x, scene.render.resolution_y = 1900, int(1900 * (height * 1.05 + 30) / (width + 14))
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    args = [a for a in sys.argv[sys.argv.index("--") + 1:]] if "--" in sys.argv else []
    only = [a for a in args if not a.startswith("--")]
    S.check_unique(S.DESIGNS + ROWS)
    K.reset_scene()
    os.makedirs(OUT, exist_ok=True)
    built, shapes = [], set()
    for make, paint in OWN.items():
        b, f, shape, h, signs = make()
        assert shape not in shapes, shape
        shapes.add(shape)
        name = b.name
        built.append((b.finish_parts({"Paint": [PAINT]}), dict(name=name, paint=paint, w=f.w, d=f.d, h=h, signs=signs)))
    built += [S.build(s) for s in ROWS]
    names = [i["name"] for _, i in built] + [s["name"] for s in S.DESIGNS] + ["Bakery", "Walkup"]
    assert len(set(names)) == len(names), "two buildings share a name"
    for objs, i in built:
        tris = [K.stats(o)["triangles"] for o in objs]
        assert max(tris) <= 15000, f"{i['name']} is over the 15,000 triangle limit"
        print("STAT", i["name"], sum(tris), "in", len(tris), "parts", [round(v, 1) for v in K.stats(objs[0])["size_studs_roblox"]])
    print("TOTAL", len(built), sum(K.stats(o)["triangles"] for objs, _ in built for o in objs))
    if "--export" in args:
        half = len(OWN)
        for name, group in (("CityA", built[:half]), ("CityB", built[half:])):
            flat = [o for objs, _ in group for o in objs]
            K.export_glb(flat, os.path.join(OUT, name + ".glb"))
            K.write_manifest(flat, os.path.join(OUT, name + ".json"))
        rows = []
        for _, i in built:
            signs = ", ".join(
                f'{{ text = "{t}", x = {round(x, 2)}, y = {round(z, 2)}, out = {round(o, 2)}, w = {round(sw, 2)}, h = {round(sh, 2)}, blade = {str(k == "blade").lower()} }}'
                for t, x, z, o, sw, sh, k in i["signs"]
            )
            rows.append(f'\t{i["name"]} = {{ paint = Color3.fromRGB{i["paint"]}, w = {i["w"]}, d = {i["d"]}, h = {i["h"]}, signs = {{ {signs} }} }},')
        with open(LUAU, "w", encoding="utf-8", newline="\n") as file:
            file.write(
                "--!strict\n-- Generated by assets/blender/city/city.py: size, paint and signs of the city buildings made for M8.\n"
                "-- Same shape as tools/looktest/Buildings.luau.\n\n-- stylua: ignore\nreturn {\n" + "\n".join(rows) + "\n}\n"
            )
    if "--no-render" not in args:
        show = [g for g in built if not only or g[1]["name"] in only]
        rows = [show[k:k + 7] for k in range(0, len(show), 7)]
        for n, group in enumerate(rows):
            x = 0.0
            for objs, info in group:
                for o in objs:
                    o.location.x = -(x + info["w"] / 2)
                    # Show the paint that Studio applies.
                    if o.name.endswith("_Paint"):
                        o.color = tuple(K.srgb_to_linear(c / 255) for c in info["paint"]) + (1,)
                        m = bpy.data.materials.new(info["name"])
                        m.diffuse_color = o.color
                        o.data.materials.clear()
                        o.data.materials.append(m)
                x += info["w"] + 6
            bpy.context.view_layer.update()
            for objs, _ in built:
                for o in objs:
                    o.hide_render = not any(objs is g[0] for g in group)
            picture(os.path.join(OUT, f"{only[0] if only else 'City'}_{n + 1}.png"), x, max(K.stats(o)["size_studs_roblox"][1] for g in group for o in g[0]))
    print("DONE")


if __name__ == "__main__":
    main()
